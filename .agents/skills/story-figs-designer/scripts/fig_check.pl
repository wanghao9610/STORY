#!/usr/bin/env perl
# Print-quality and numeric-provenance checker for STORY figure PDFs.
#
# Uses core Perl 5 + Poppler CLI (pdfinfo, pdffonts, pdftotext). Strictly
# read-only. Zero Python, zero jq, zero CPAN.
#
# Usage:
#   fig_check.pl FIGURE.pdf [--width PT] [--floor PT] [--tol-warn PT]
#                [--sources FILE ...] [--strays | --no-strays]
#                [--allow-numbers N1,N2,...] [--quiet]
#
# Checks (graded severity):
#   Hard (ERROR, exit 2):
#     [pdf-page-count]       Pages != 1
#     [pdf-width-severe]     |W - width| / width > 25% (when --width given)
#     [pdf-font-unembedded]  any font with emb = no
#     [pdf-font-type3]       any font with type = Type 3
#     [pdf-type-tiny]        effective word height < floor - 1.5 pt
#     [pdf-text-clipped]     word bbox outside [-0.5, W+0.5] x [-0.5, H+0.5] pt
#     [pdf-text-overlap]     non-adjacent non-halo shrunk ink-box overlap > 0.8 pt^2
#     [stray-number]         printed number (decimal or >= 20) absent from --sources
#   Warnings (WARN, exit 0):
#     [pdf-width-drift]      |W - width| > tol-warn (default 2.0 pt)
#     [pdf-type-small]       effective word height in [floor - 1.5, floor - 0.1) pt
#     [pdf-text-crowded]     shrunk ink-box overlap in [0.3, 0.8] pt^2
#   Degraded (DEGRADED, exit 0):
#     missing Poppler tool (pdfinfo / pdffonts / pdftotext) or 0 extracted words
#
# Exit codes: 0 = clean (may include warnings/degraded), 2 = hard findings, 1 = error.

use strict;
use warnings;
use utf8;

use Cwd qw(realpath);
use Encode qw(decode encode FB_DEFAULT);
use Fcntl qw(S_ISREG O_RDONLY O_NONBLOCK);
use File::Spec ();
use Getopt::Long qw(GetOptionsFromArray :config no_ignore_case permute);
use IPC::Open3 qw(open3);
use Symbol qw(gensym);

binmode(STDOUT, ':encoding(UTF-8)');
binmode(STDERR, ':encoding(UTF-8)');

# ==============================================================================
# Repo-specific configuration constants (STORY)
# ==============================================================================
my %CFG = (
    prog_name        => 'fig_check.pl',
    default_floor_pt => 9.0,    # STORY thesis default (overridable e.g. --floor 14 for defense slides)
    default_tol_warn => 2.0,    # slot width warning tolerance in pt
    severe_width_rel => 0.25,   # >25% width mismatch is a hard error
    tiny_margin_pt   => 1.5,    # < floor - 1.5 pt is hard error
    small_margin_pt  => 0.1,    # < floor - 0.1 pt is warning
    clip_tol_pt      => 0.5,    # page edge clipping tolerance in pt
    overlap_hard_pt2 => 0.8,    # > 0.8 pt^2 shrunk ink-box intersection is hard error
    overlap_warn_pt2 => 0.3,    # [0.3, 0.8] pt^2 is crowded warning
    cmd_timeout_s    => 30,
);

# ==============================================================================
# Low-level helpers
# ==============================================================================
sub fs_path {
    my ($p) = @_;
    return utf8::is_utf8($p) ? encode('UTF-8', $p) : $p;
}

sub dec_utf8 {
    my ($b) = @_;
    return defined($b) ? decode('UTF-8', $b, FB_DEFAULT) : undef;
}

sub trim {
    my ($s) = @_;
    return '' unless defined $s;
    $s =~ s/\A\s+//;
    $s =~ s/\s+\z//;
    return $s;
}

sub is_finite_float {
    my ($s) = @_;
    return defined($s) && $s =~ /\A[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?\z/;
}

sub ensure_regular_file {
    my ($path) = @_;
    my $fs  = fs_path($path);
    my @lst = lstat($fs);
    die "missing file: $path\n" unless @lst;
    my @st = stat($fs);
    die "cannot stat file: $path ($!)\n" unless @st;
    die "not a regular file: $path\n" unless S_ISREG($st[2]);
    my $rp = realpath($fs);
    die "cannot resolve file: $path ($!)\n" unless defined $rp;
    return dec_utf8($rp);
}

sub safe_read_text {
    my ($path) = @_;
    ensure_regular_file($path);
    my $fs = fs_path($path);
    sysopen(my $fh, $fs, O_RDONLY | O_NONBLOCK)
        or die "cannot open $path: $!\n";
    my @fst = stat($fh);
    if (!@fst || !S_ISREG($fst[2])) {
        close($fh);
        die "not a regular file: $path\n";
    }
    my $buf = '';
    while (1) {
        my $chunk = '';
        my $n     = sysread($fh, $chunk, 1024 * 1024);
        if (!defined $n) {
            next if $!{EINTR};
            my $err = $!;
            close($fh);
            die "cannot read $path: $err\n";
        }
        last if $n == 0;
        $buf .= $chunk;
    }
    close($fh);
    return decode('UTF-8', $buf, FB_DEFAULT);
}

sub find_in_path {
    my ($cmd) = @_;
    my $path_env = defined $ENV{PATH} ? $ENV{PATH} : '';
    return undef if $path_env eq '';
    for my $dir (split /:/, $path_env, -1) {
        $dir = '.' if $dir eq '';
        my $cand = File::Spec->catfile($dir, $cmd);
        my $fs   = fs_path($cand);
        return $cand if -f $fs && -x $fs;
    }
    return undef;
}

sub run_cmd {
    my ($cmd, %opts) = @_;
    my $timeout = $opts{timeout} // $CFG{cmd_timeout_s};
    local %ENV = %ENV;
    if (defined $opts{env}) {
        for my $k (keys %{ $opts{env} }) {
            $ENV{$k} = $opts{env}{$k};
        }
    }
    my ($in, $out);
    my $err    = gensym();
    my @fs_cmd = map { fs_path($_) } @$cmd;
    my $pid    = open3($in, $out, $err, @fs_cmd);
    close($in);
    binmode($out);
    binmode($err);

    my $stdout_bytes = '';
    my $stderr_bytes = '';
    my $out_open     = 1;
    my $err_open     = 1;
    my $deadline     = time() + $timeout;
    my $timed_out    = 0;

    while ($out_open || $err_open) {
        my $rem = $deadline - time();
        if ($rem <= 0) {
            $timed_out = 1;
            last;
        }
        my $rin = '';
        vec($rin, fileno($out), 1) = 1 if $out_open;
        vec($rin, fileno($err), 1) = 1 if $err_open;
        my $nfound = select(my $rout = $rin, undef, undef, $rem);
        if ($nfound < 0) {
            next if $!{EINTR};
            last;
        }
        if ($nfound == 0) {
            $timed_out = 1;
            last;
        }
        if ($out_open && vec($rout, fileno($out), 1)) {
            my $buf = '';
            my $n   = sysread($out, $buf, 65536);
            if (!defined $n) {
                next if $!{EINTR};
                $out_open = 0;
            } elsif ($n == 0) {
                $out_open = 0;
            } else {
                $stdout_bytes .= $buf;
            }
        }
        if ($err_open && vec($rout, fileno($err), 1)) {
            my $buf = '';
            my $n   = sysread($err, $buf, 65536);
            if (!defined $n) {
                next if $!{EINTR};
                $err_open = 0;
            } elsif ($n == 0) {
                $err_open = 0;
            } else {
                $stderr_bytes .= $buf;
            }
        }
    }
    close($out);
    close($err);
    if ($timed_out) {
        kill('KILL', $pid);
        waitpid($pid, 0);
        die "command timed out after ${timeout}s: $cmd->[0]\n";
    }
    waitpid($pid, 0);
    my $status = $?;
    my $rc = ($status == -1) ? 1 : (($status & 127) ? (128 + ($status & 127)) : ($status >> 8));
    return (
        $rc,
        decode('UTF-8', $stdout_bytes, FB_DEFAULT),
        decode('UTF-8', $stderr_bytes, FB_DEFAULT),
    );
}

sub short_text {
    my ($s, $max) = @_;
    $max //= 36;
    $s = trim($s // '');
    $s =~ s/\s+/ /g;
    return length($s) > $max ? substr($s, 0, $max - 3) . '...' : $s;
}

# ==============================================================================
# Parsers for pdfinfo, pdffonts, and pdftotext -bbox[-layout]
# ==============================================================================
sub parse_pdfinfo {
    my ($out) = @_;
    my %info;
    if ($out =~ /^Pages:\s*(\d+)\s*$/m) {
        $info{pages} = int($1);
    }
    my $rot = 0;
    if ($out =~ /^Page rot:\s*(-?\d+)\s*$/m) {
        $rot = ((int($1) % 360) + 360) % 360;
    }
    $info{rot} = $rot;
    if ($out =~ /^Page size:\s*([0-9.]+)\s*x\s*([0-9.]+)\s*pts/m) {
        my ($w, $h) = ($1 + 0.0, $2 + 0.0);
        if ($rot == 90 || $rot == 270) {
            ($w, $h) = ($h, $w);
        }
        $info{width_pt}  = $w;
        $info{height_pt} = $h;
    }
    return \%info;
}

sub parse_pdffonts {
    my ($out) = @_;
    my @fonts;
    my @lines = split /\r?\n/, $out;
    my $row_idx = 0;
    for my $raw (@lines) {
        $row_idx++;
        next if $row_idx <= 2;
        my $line = trim($raw);
        next if $line eq '';
        my @tok = split /\s+/, $line;
        next if @tok < 5;

        # Locate emb/sub/uni triplet (yes|no) from the right to tolerate long or spaced font names.
        my $emb_idx;
        if (@tok >= 5
            && ($tok[-5] eq 'yes' || $tok[-5] eq 'no')
            && ($tok[-4] eq 'yes' || $tok[-4] eq 'no')
            && ($tok[-3] eq 'yes' || $tok[-3] eq 'no'))
        {
            $emb_idx = scalar(@tok) - 5;
        } elsif (@tok >= 4
            && ($tok[-4] eq 'yes' || $tok[-4] eq 'no')
            && ($tok[-3] eq 'yes' || $tok[-3] eq 'no')
            && ($tok[-2] eq 'yes' || $tok[-2] eq 'no'))
        {
            $emb_idx = scalar(@tok) - 4;
        } else {
            next;
        }

        my $emb = $tok[$emb_idx];
        my $sub = $tok[$emb_idx + 1];
        my $uni = $tok[$emb_idx + 2];

        my $prefix = $emb_idx >= 1 ? join(' ', @tok[0 .. $emb_idx - 1]) : '';
        my ($name, $type, $encoding) = ('', '', '');
        if ($emb_idx >= 2) {
            $encoding = $tok[$emb_idx - 1];
            my $before_enc = join(' ', @tok[0 .. $emb_idx - 2]);
            # Match known Poppler font type strings right before encoding.
            if ($before_enc =~ /\A(.*?)\s+(CID\s+Type\s+0C(?:\s+\(OT\))?|CID\s+Type\s+0(?:\s+\(OT\))?|CID\s+Type\s+2|CID\s+TrueType(?:\s+\(OT\))?|Type\s+1C(?:\s+\(OT\))?|Type\s+1|Type\s+3|Type3|TrueType(?:\s+\(OT\))?)\z/i) {
                $name = trim($1);
                $type = trim($2);
            } else {
                $name = $tok[0];
                $type = ($emb_idx >= 3) ? join(' ', @tok[1 .. $emb_idx - 2]) : '';
            }
        } else {
            $name = $prefix;
        }
        $name = '[none]' if $name eq '';
        push @fonts, {
            name     => $name,
            type     => $type,
            encoding => $encoding,
            emb      => $emb,
            sub      => $sub,
            uni      => $uni,
        };
    }
    return \@fonts;
}

sub decode_xml_entities {
    my ($s) = @_;
    $s =~ s{&(amp|lt|gt|quot|apos|#x[0-9a-fA-F]+|#[0-9]+);}{
        my $e = $1;
        if    ($e eq 'amp')  { '&' }
        elsif ($e eq 'lt')   { '<' }
        elsif ($e eq 'gt')   { '>' }
        elsif ($e eq 'quot') { '"' }
        elsif ($e eq 'apos') { "'" }
        elsif ($e =~ /\A#x([0-9a-fA-F]+)\z/) { chr(hex($1)) }
        elsif ($e =~ /\A#([0-9]+)\z/)        { chr(int($1)) }
        else { "&$e;" }
    }ge;
    return $s;
}

sub parse_attrs {
    my ($attr_str) = @_;
    my %attrs;
    while ($attr_str =~ /([A-Za-z_][\w.:-]*)\s*=\s*(?:"([^"]*)"|'([^']*)')/g) {
        $attrs{ lc($1) } = defined($2) ? $2 : $3;
    }
    return \%attrs;
}

sub parse_bbox_xml {
    my ($xml) = @_;
    my $cleaned = $xml // '';
    $cleaned =~ s/<!DOCTYPE[^>]*>//gi;
    $cleaned =~ s/<!--.*?-->//gs;

    my @pages;
    my @words;
    my $page_idx = 0;
    my $line_idx = 0;
    my $in_line  = 0;
    my $cur_page;

    my $token_re = qr{
        <(?:[A-Za-z_][\w.-]*:)?(page|line|word)\b((?:"[^"]*"|'[^']*'|[^>"'])*)(/?)>
      | </(?:[A-Za-z_][\w.-]*:)?(page|line|word)\s*>
    }xis;

    my $pos = 0;
    while ($cleaned =~ /$token_re/g) {
        my ($open_tag, $attr_str, $self_close, $close_tag) = ($1, $2, $3, $4);
        if (defined $close_tag) {
            my $lc = lc($close_tag);
            $in_line = 0 if $lc eq 'line';
            next;
        }
        my $lc = lc($open_tag);
        if ($lc eq 'page') {
            $page_idx++;
            my $a = parse_attrs($attr_str);
            $cur_page = {
                page   => $page_idx,
                width  => is_finite_float($a->{width})  ? ($a->{width}  + 0.0) : undef,
                height => is_finite_float($a->{height}) ? ($a->{height} + 0.0) : undef,
            };
            push @pages, $cur_page;
        } elsif ($lc eq 'line') {
            if (!$self_close) {
                $line_idx++;
                $in_line = 1;
            }
        } elsif ($lc eq 'word') {
            next if $self_close;
            my $body_start = pos($cleaned);
            if ($cleaned =~ m{\G(.*?)</(?:[A-Za-z_][\w.-]*:)?word\s*>}gis) {
                my $body = $1;
                my $text = trim(decode_xml_entities($body));
                next if $text eq '';
                my $a = parse_attrs($attr_str);
                next unless is_finite_float($a->{xmin}) && is_finite_float($a->{ymin})
                         && is_finite_float($a->{xmax}) && is_finite_float($a->{ymax});
                my ($x0, $y0, $x1, $y1) = (
                    $a->{xmin} + 0.0,
                    $a->{ymin} + 0.0,
                    $a->{xmax} + 0.0,
                    $a->{ymax} + 0.0,
                );
                my $w = $x1 - $x0;
                my $h = $y1 - $y0;
                my $is_vert = (length($text) >= 2 && $w > 0 && $h > 2.2 * $w) ? 1 : 0;
                my $eff_size = $is_vert ? $w : $h;
                my ($ix0, $iy0, $ix1, $iy1);
                if ($is_vert) {
                    ($ix0, $iy0, $ix1, $iy1) = ($x0 + 0.20 * $w, $y0 + 0.3, $x1 - 0.20 * $w, $y1 - 0.3);
                } else {
                    ($ix0, $iy0, $ix1, $iy1) = ($x0 + 0.3, $y0 + 0.20 * $h, $x1 - 0.3, $y1 - 0.20 * $h);
                }
                push @words, {
                    page     => ($page_idx || 1),
                    line_id  => ($in_line ? $line_idx : undef),
                    text     => $text,
                    x0       => $x0,
                    y0       => $y0,
                    x1       => $x1,
                    y1       => $y1,
                    w        => $w,
                    h        => $h,
                    is_vert  => $is_vert,
                    eff_size => $eff_size,
                    ix0      => $ix0,
                    iy0      => $iy0,
                    ix1      => $ix1,
                    iy1      => $iy1,
                };
            }
        }
    }
    return (\@pages, \@words);
}

# ==============================================================================
# Stray-number provenance check
# ==============================================================================
# Use ASCII boundaries so CJK text adjacent to digits (e.g. 准确率94.2%) is scanned,
# while identifiers like ResNet50 or v1.2 are skipped.
my $PRINTED_NUM_RE = qr/(?<![A-Za-z0-9_.])(?:\d+(?:,\d{3})*(?:\.\d+)?|\.\d+)/;
my $SOURCE_NUM_RE  = qr/(?<![A-Za-z0-9_.])(?:\d+(?:,\d{3})*(?:\.\d+)?(?:[eE][+-]?\d+)?|\.\d+(?:[eE][+-]?\d+)?)/;

sub extract_source_numbers {
    my ($source_files, $allow_list) = @_;
    my @vals;
    my %seen;

    my $add_val = sub {
        my ($raw) = @_;
        my $clean = $raw;
        $clean =~ s/,//g;
        return unless is_finite_float($clean);
        my $v = $clean + 0.0;
        my $k = sprintf('%.12g', $v);
        if (!$seen{$k}++) {
            push @vals, $v;
        }
    };

    for my $item (@$allow_list) {
        for my $tok (split /,/, $item) {
            $tok = trim($tok);
            next if $tok eq '';
            $tok =~ s/\A[+-]//;
            $add_val->($tok);
        }
    }

    for my $path (@$source_files) {
        my $text = safe_read_text($path);
        while ($text =~ /$SOURCE_NUM_RE/g) {
            $add_val->($&);
        }
    }
    return \@vals;
}

sub find_stray_numbers {
    my ($printed_text, $held_vals) = @_;
    my %seen;
    my @printed;
    while ($printed_text =~ /$PRINTED_NUM_RE/g) {
        my $n = $&;
        $n =~ s/,+\z//;
        next if $n eq '' || $n eq '.';
        push @printed, $n unless $seen{$n}++;
    }
    @printed = sort @printed;

    my @odd;
    for my $n (@printed) {
        (my $clean = $n) =~ s/,//g;
        next unless is_finite_float($clean);
        my $v = $clean + 0.0;
        my $d = ($clean =~ /\.(\d+)\z/) ? length($1) : 0;
        next unless ($d > 0 || $v >= 20.0);

        my $tol = 0.5001 * (10.0 ** (-$d));
        my $matched = 0;
        for my $x (@$held_vals) {
            if (abs($x - $v) <= $tol || abs(100.0 * $x - $v) <= $tol) {
                $matched = 1;
                last;
            }
        }
        push @odd, $n unless $matched;
    }
    return \@odd;
}

# ==============================================================================
# Main audit workflow
# ==============================================================================
sub run_check {
    my (%opts) = @_;
    my $pdf_arg    = $opts{pdf};
    my $width_opt  = $opts{width};
    my $floor_pt   = $opts{floor};
    my $tol_warn   = $opts{tol_warn};
    my $sources    = $opts{sources};
    my $strays_opt = $opts{strays};
    my $allow_nums = $opts{allow_numbers};
    my $quiet      = $opts{quiet};

    my $pdf_path = ensure_regular_file($pdf_arg);

    # Validate source files up-front (fail fast exit 1 on missing/FIFO).
    my $do_strays = defined($strays_opt) ? $strays_opt : (scalar(@$sources) > 0 ? 1 : 0);
    my $held_vals;
    if ($do_strays) {
        $held_vals = extract_source_numbers($sources, $allow_nums);
    }

    my (@facts, @errors, @warnings, @degraded);
    my ($page_w, $page_h, $page_count);

    # 1. pdfinfo: page count & slot width
    my $pdfinfo_bin = find_in_path('pdfinfo');
    if (!defined $pdfinfo_bin) {
        push @degraded, 'pdfinfo not installed — page count and slot width not checked';
    } else {
        my ($rc, $out, $err) = run_cmd([ $pdfinfo_bin, $pdf_path ], env => { LC_ALL => 'C' });
        if ($rc != 0) {
            push @errors, '[pdfinfo-error] pdfinfo failed: ' . (trim($err) || "exit $rc");
        } else {
            my $info = parse_pdfinfo($out);
            $page_count = $info->{pages};
            $page_w     = $info->{width_pt};
            $page_h     = $info->{height_pt};
            if (defined($page_w) && defined($page_h)) {
                push @facts, sprintf('page:   %.1f x %.1f pt, %s page(s)',
                    $page_w, $page_h, defined($page_count) ? $page_count : '?');
            }
            if (!defined($page_count) || $page_count != 1) {
                push @errors, sprintf('[pdf-page-count] expected 1 page, got %s',
                    defined($page_count) ? $page_count : 'unknown');
            }
            if (defined($width_opt) && defined($page_w)) {
                my $diff = abs($page_w - $width_opt);
                my $rel  = $width_opt > 0 ? ($diff / $width_opt) : 0;
                if ($rel > $CFG{severe_width_rel}) {
                    push @errors, sprintf(
                        '[pdf-width-severe] width %.1f pt differs from target slot %.1f pt by %.1f%% (> 25%%)',
                        $page_w, $width_opt, $rel * 100.0
                    );
                } elsif ($diff > $tol_warn) {
                    push @warnings, sprintf(
                        '[pdf-width-drift] width %.1f pt differs from target slot %.1f pt by %.1f pt (> %.1f pt)',
                        $page_w, $width_opt, $diff, $tol_warn
                    );
                }
            }
        }
    }

    # 2. pdffonts: embedding & Type 3
    my $pdffonts_bin = find_in_path('pdffonts');
    if (!defined $pdffonts_bin) {
        push @degraded, 'pdffonts not installed — font embedding and Type 3 checks skipped';
    } else {
        my ($rc, $out, $err) = run_cmd([ $pdffonts_bin, $pdf_path ], env => { LC_ALL => 'C' });
        if ($rc != 0) {
            push @errors, '[pdffonts-error] pdffonts failed: ' . (trim($err) || "exit $rc");
        } else {
            my $fonts = parse_pdffonts($out);
            my ($unemb_n, $t3_n) = (0, 0);
            for my $f (@$fonts) {
                if ($f->{emb} eq 'no') {
                    $unemb_n++;
                    push @errors, sprintf("[pdf-font-unembedded] font '%s' (%s) is not embedded",
                        $f->{name}, $f->{type} || 'unknown');
                }
                if (($f->{type} // '') =~ /\AType\s*3\z/i) {
                    $t3_n++;
                    push @errors, sprintf("[pdf-font-type3] font '%s' uses Type 3 glyph program",
                        $f->{name});
                }
            }
            push @facts, sprintf('fonts:  %d font(s) (%d unembedded, %d Type 3)',
                scalar(@$fonts), $unemb_n, $t3_n);
        }
    }

    # 3. pdftotext -bbox-layout (fallback -bbox): type size, edge clipping, overlap, strays
    my $pdftotext_bin = find_in_path('pdftotext');
    if (!defined $pdftotext_bin) {
        push @degraded, 'pdftotext not installed — type size, edge clipping, text overlap, and strays checks skipped';
    } else {
        my ($rc, $out, $err) = run_cmd([ $pdftotext_bin, '-bbox-layout', $pdf_path, '-' ]);
        if ($rc != 0 || $out !~ /<(?:[A-Za-z_][\w.-]*:)?(?:page|word)\b/i) {
            my ($rc2, $out2, $err2) = run_cmd([ $pdftotext_bin, '-bbox', $pdf_path, '-' ]);
            if ($rc2 == 0) {
                ($rc, $out, $err) = ($rc2, $out2, $err2);
            }
        }
        if ($rc != 0) {
            push @errors, '[pdftotext-error] pdftotext -bbox failed: ' . (trim($err) || "exit $rc");
        } else {
            my ($pages, $words) = parse_bbox_xml($out);
            my %page_dims;
            for my $pg (@$pages) {
                if (defined($pg->{width}) && defined($pg->{height})) {
                    $page_dims{ $pg->{page} } = [ $pg->{width}, $pg->{height} ];
                }
            }
            if (!defined($page_w) && @$pages && defined($pages->[0]{width})) {
                $page_w = $pages->[0]{width};
                $page_h = $pages->[0]{height};
            }

            if (!@$words) {
                push @degraded, 'pdftotext extracted 0 words (text may be outlined or rasterized — type/clip/overlap/strays degraded)';
            } else {
                # 3a. Font size check on alphanumeric/CJK words
                my @sized;
                my $tiny_limit  = $floor_pt - $CFG{tiny_margin_pt};
                my $small_limit = $floor_pt - $CFG{small_margin_pt};

                for my $w (@$words) {
                    my $txt = $w->{text};
                    if ($txt =~ /[\p{L}\p{N}]/) {
                        push @sized, $w->{eff_size};
                        if ($w->{eff_size} < $tiny_limit) {
                            push @errors, sprintf(
                                "[pdf-type-tiny] %.1f pt (< %.1f pt hard limit for %.1f pt floor): '%s'",
                                $w->{eff_size}, $tiny_limit, $floor_pt, short_text($txt)
                            );
                        } elsif ($w->{eff_size} < $small_limit) {
                            push @warnings, sprintf(
                                "[pdf-type-small] %.1f pt (under %.1f pt floor): '%s'",
                                $w->{eff_size}, $floor_pt, short_text($txt)
                            );
                        }
                    }

                    # 3b. Edge clipping
                    my $dims = $page_dims{ $w->{page} } // (defined($page_w) ? [ $page_w, $page_h ] : undef);
                    if (defined $dims) {
                        my ($pw, $ph) = @$dims;
                        my $tol = $CFG{clip_tol_pt};
                        if ($w->{x0} < -$tol || $w->{y0} < -$tol || $w->{x1} > $pw + $tol || $w->{y1} > $ph + $tol) {
                            push @errors, sprintf(
                                "[pdf-text-clipped] word '%s' bbox (%.1f,%.1f)-(%.1f,%.1f) extends outside page %.1fx%.1f pt",
                                short_text($txt), $w->{x0}, $w->{y0}, $w->{x1}, $w->{y1}, $pw, $ph
                            );
                        }
                    }
                }

                if (@sized) {
                    @sized = sort { $a <=> $b } @sized;
                    my $cnt = scalar @sized;
                    my $med = ($cnt % 2 == 1)
                        ? $sized[ int(($cnt - 1) / 2) ]
                        : ($sized[ int($cnt / 2) - 1 ] + $sized[ int($cnt / 2) ]) / 2.0;
                    push @facts, sprintf('type:   min=%.1f pt, median=%.1f pt, max=%.1f pt (%d words, floor=%.1f pt)',
                        $sized[0], $med, $sized[-1], scalar(@$words), $floor_pt);
                } else {
                    push @facts, sprintf('type:   %d symbol token(s), 0 alphanumeric words (floor=%.1f pt)',
                        scalar(@$words), $floor_pt);
                }

                # 3c. Text-on-text overlap on shrunk ink boxes
                my $nw = scalar(@$words);
                for my $i (0 .. $nw - 2) {
                    my $a = $words->[$i];
                    next if $a->{ix1} <= $a->{ix0} || $a->{iy1} <= $a->{iy0};
                    for my $j ($i + 1 .. $nw - 1) {
                        my $b = $words->[$j];
                        next if $a->{page} != $b->{page};
                        next if $b->{ix1} <= $b->{ix0} || $b->{iy1} <= $b->{iy0};
                        # Skip words belonging to the same Poppler layout line.
                        if (defined($a->{line_id}) && defined($b->{line_id}) && $a->{line_id} == $b->{line_id}) {
                            next;
                        }
                        # Fast bounding rejection
                        my $ox = ($a->{ix1} < $b->{ix1} ? $a->{ix1} : $b->{ix1})
                               - ($a->{ix0} > $b->{ix0} ? $a->{ix0} : $b->{ix0});
                        next if $ox <= 0;
                        my $oy = ($a->{iy1} < $b->{iy1} ? $a->{iy1} : $b->{iy1})
                               - ($a->{iy0} > $b->{iy0} ? $a->{iy0} : $b->{iy0});
                        next if $oy <= 0;

                        # Halo text exclusion (same text drawn twice as white stroke + dark fill)
                        my ($sa, $sb) = ($a->{text}, $b->{text});
                        next if $sa eq $sb;
                        if (length($sa) >= 3 && length($sb) >= 3
                            && (index($sa, $sb) >= 0 || index($sb, $sa) >= 0))
                        {
                            my $cy_a = ($a->{y0} + $a->{y1}) / 2.0;
                            my $cy_b = ($b->{y0} + $b->{y1}) / 2.0;
                            next if abs($cy_a - $cy_b) <= 3.0;
                        }

                        my $area = $ox * $oy;
                        if ($area > $CFG{overlap_hard_pt2}) {
                            push @errors, sprintf(
                                "[pdf-text-overlap] '%s' overlaps '%s' (%.2f pt^2)",
                                short_text($sa, 28), short_text($sb, 28), $area
                            );
                        } elsif ($area >= $CFG{overlap_warn_pt2}) {
                            push @warnings, sprintf(
                                "[pdf-text-crowded] '%s' crowds '%s' (%.2f pt^2)",
                                short_text($sa, 28), short_text($sb, 28), $area
                            );
                        }
                    }
                }

                # 3d. Stray printed numbers
                if ($do_strays) {
                    my $printed_text = join(' ', map { $_->{text} } @$words);
                    my $odd = find_stray_numbers($printed_text, $held_vals);
                    push @facts, sprintf('strays: checked against %d source(s) (%d stray)',
                        scalar(@$sources), scalar(@$odd));
                    if (@$odd) {
                        push @errors, '[stray-number] printed number(s) absent from sources: ' . join(', ', @$odd);
                    }
                } else {
                    push @facts, 'strays: skipped (' . (defined($strays_opt) ? '--no-strays' : 'no --sources') . ')';
                }
            }
        }
    }

    # Deduplicate deterministically
    my (%e_seen, %w_seen, %d_seen);
    @errors   = sort grep { !$e_seen{$_}++ } @errors;
    @warnings = sort grep { !$w_seen{$_}++ } @warnings;
    @degraded = sort grep { !$d_seen{$_}++ } @degraded;

    if (!$quiet) {
        print "fig_check $pdf_arg\n";
        for my $f (@facts) {
            print "  $f\n";
        }
    }
    for my $e (@errors) {
        print "  ERROR $e\n";
    }
    for my $w (@warnings) {
        print "  WARN  $w\n";
    }
    for my $d (@degraded) {
        print "  DEGRADED $d\n";
    }
    if (!$quiet) {
        printf "  summary: %d error(s), %d warning(s), %d degraded\n",
            scalar(@errors), scalar(@warnings), scalar(@degraded);
    }

    return @errors ? 2 : 0;
}

sub print_usage {
    my ($fh) = @_;
    print {$fh} <<"USAGE";
usage: $CFG{prog_name} FIGURE.pdf [--width PT] [--floor PT] [--tol-warn PT]
                    [--sources FILE ...] [--strays | --no-strays]
                    [--allow-numbers N1,N2,...] [--quiet]

Print-quality and numeric-provenance check for a figure PDF (core Perl 5 + Poppler).

options:
  --width PT             expected slot width in pt (optional)
  --floor PT             minimum text size floor in pt (default: $CFG{default_floor_pt})
  --tol-warn PT          slot width warning tolerance in pt (default: $CFG{default_tol_warn})
  --sources FILE ...     evidence/caption source file(s) for stray-number verification
  --strays               force stray-number check on
  --no-strays            skip stray-number check (for pure conceptual diagrams)
  --allow-numbers LIST   comma-separated allowed numbers (repeatable)
  --quiet                emit only ERROR / WARN / DEGRADED lines
  -h, --help             show this help message and exit

Exit codes: 0 = clean, 2 = hard findings, 1 = error.
USAGE
}

sub main {
    my @argv = map { dec_utf8($_) } @_;
    my $help      = 0;
    my $width_opt;
    my $floor_pt  = $CFG{default_floor_pt};
    my $tol_warn  = $CFG{default_tol_warn};
    my @sources;
    my $strays_opt;
    my @allow_nums;
    my $quiet     = 0;

    my $ok = GetOptionsFromArray(
        \@argv,
        'h|help'          => \$help,
        'width=s'         => \$width_opt,
        'floor=s'         => \$floor_pt,
        'tol-warn=s'      => \$tol_warn,
        'sources=s@'      => \@sources,
        'strays!'         => \$strays_opt,
        'allow-numbers=s@' => \@allow_nums,
        'quiet|q'         => \$quiet,
    );
    if (!$ok) {
        print_usage(\*STDERR);
        return 1;
    }
    if ($help) {
        print_usage(\*STDOUT);
        return 0;
    }
    if (!@argv) {
        print STDERR "$CFG{prog_name}: error: missing FIGURE.pdf argument\n";
        print_usage(\*STDERR);
        return 1;
    }

    my $pdf_arg = shift @argv;
    if (@argv) {
        # Support `--sources FILE1 FILE2 ...` trailing arguments when --sources was used.
        if (@sources) {
            push @sources, @argv;
        } else {
            print STDERR "$CFG{prog_name}: error: unexpected extra arguments: " . join(' ', @argv) . "\n";
            return 1;
        }
    }

    if (defined $width_opt) {
        if (!is_finite_float($width_opt) || ($width_opt + 0.0) <= 0) {
            print STDERR "$CFG{prog_name}: error: --width must be a positive number (got '$width_opt')\n";
            return 1;
        }
        $width_opt += 0.0;
    }
    if (!is_finite_float($floor_pt) || ($floor_pt + 0.0) <= 0) {
        print STDERR "$CFG{prog_name}: error: --floor must be a positive number (got '$floor_pt')\n";
        return 1;
    }
    $floor_pt += 0.0;
    if (!is_finite_float($tol_warn) || ($tol_warn + 0.0) < 0) {
        print STDERR "$CFG{prog_name}: error: --tol-warn must be a non-negative number (got '$tol_warn')\n";
        return 1;
    }
    $tol_warn += 0.0;

    my $rc;
    my $ok_run = eval {
        $rc = run_check(
            pdf           => $pdf_arg,
            width         => $width_opt,
            floor         => $floor_pt,
            tol_warn      => $tol_warn,
            sources       => \@sources,
            strays        => $strays_opt,
            allow_numbers => \@allow_nums,
            quiet         => $quiet,
        );
        1;
    };
    if (!$ok_run) {
        my $err = $@ || 'unknown error';
        $err =~ s/\s+\z//;
        print STDERR "error: $err\n";
        return 1;
    }
    return $rc;
}

exit(main(@ARGV));
