#!/usr/bin/env perl
# Read-only figure inventory, render-hash, evidence-map, and include audit for STORY.
#
# Run from the thesis root (or pass --root <dir>). Strictly read-only on repository files.
#
# Audits notes/outline.md (`## Figures` and `## Chapters`) against manus/figs/,
# manus/figs/srcs/ (editable sources, rendered graphics, <owner>_<slug>.map.md
# evidence maps, optional .render.yml), mates/MANIFEST.md (and disk SHA-256),
# manus/main*.tex, manus/fronts/*.tex, manus/chaps/*.tex, and manus/backs/*.tex:
#   - orphan rendered graphics and unplanned figure files
#   - missing figure .tex files, sources, renders, and .map.md evidence maps
#   - .render.yml source_sha256 / output_sha256 verification when present
#   - sha256 verification of % src: / # src: / <!-- src: anchors vs MANIFEST.md and disk bytes
#   - unplanned \input{figs/...} and \includegraphics across main/fronts/chaps/backs
#   - <owner>_ key mismatches (1-digit 0..9, 2-digit 00..99, back-matter a..z)
#
# Exit codes: 0 = clean, 2 = findings/drift, 1 = error.
# Core Perl 5 only (zero CPAN, zero Python).

use strict;
use warnings;
use utf8;

use Cwd qw(getcwd realpath);
use Digest::SHA ();
use Encode qw(decode encode FB_DEFAULT);
use Fcntl qw(S_ISREG O_RDONLY O_NONBLOCK);
use File::Basename qw(dirname);
use File::Spec ();
use Getopt::Long qw(GetOptionsFromArray :config no_ignore_case bundling);
use IPC::Open3 qw(open3);
use Symbol qw(gensym);

binmode(STDOUT, ':encoding(UTF-8)');
binmode(STDERR, ':encoding(UTF-8)');

# ==============================================================================
# Repo-specific configuration constants (STORY)
# ==============================================================================
my %CFG = (
    prog_name             => 'audit_figs.pl',
    root_marker_dir       => 'manus',
    root_label            => 'thesis root',
    manus_prefix          => 'manus',
    outline_path          => 'notes/outline.md',
    outline_missing_hint  => 'route to story-outl-planner',
    manifest_path         => 'mates/MANIFEST.md',
    evidence_root         => 'mates',
    figs_dir              => 'manus/figs',
    figs_rel_prefix       => 'figs/',
    srcs_dir              => 'manus/figs/srcs',
    srcs_rel_prefix       => 'figs/srcs/',
    main_tex_files        => [ 'manus/main.tex', 'manus/main-zh.tex' ],
    chaps_dir             => 'manus/chaps',
    backs_dir             => 'manus/backs',
    fronts_dir            => 'manus/fronts',
    owner_key_re          => qr/\A(\d{1,2}|[a-z])_/,
    chapter_file_key_re   => qr/(?:^|\/)(\d{1,2}|[a-z])_[^\/]+\.tex\z/,
    graphic_exts          => [ '.pdf', '.png', '.jpg', '.jpeg', '.eps', '.svg', '.mps' ],
    editable_exts         => [ '.html', '.pptx', '.py', '.r', '.jl', '.tex', '.drawio', '.svg', '.fig', '.odp', '.key' ],
    text_source_exts      => [ '.html', '.py', '.r', '.jl', '.tex', '.drawio', '.svg' ],
    slide_source_ext      => '.pptx',
    html_source_ext       => '.html',
    map_suffix            => '.map.md',
    legacy_sources_suffix => '.sources.md',
    render_meta_suffix    => '.render.yml',
    render_default_ext    => '.pdf',
    style_path            => 'notes/style.md',
    default_floor_pt      => 9.0,
    binary_evidence_exts  => [
        '.pdf', '.png', '.jpg', '.jpeg', '.eps', '.gif', '.tif', '.tiff', '.bmp', '.webp',
        '.pptx', '.key', '.odp', '.zip', '.gz', '.tar', '.bin', '.npy', '.npz', '.pt', '.pth',
        '.ckpt', '.h5', '.hdf5', '.parquet',
    ],
);

my @GRAPHIC_EXTS  = @{ $CFG{graphic_exts} };
my @EDITABLE_EXTS = @{ $CFG{editable_exts} };
my $EV_ROOT       = $CFG{evidence_root};
my $EV_PREFIX     = "$EV_ROOT/";

my %INACTIVE_STATUS = map { $_ => 1 } qw(planned blocked retired);

my $HTML_SRC_RE   = qr/<!--\s*src:\s*(.*?)-->/;
my $LINE_SRC_RE   = qr/(?:%|#)\s*src:\s*(.*)$/;
my $MATES_PATH_RE = qr/\Q$EV_PREFIX\E([^\s#>,;`'"()]+)/;
my $SHA_RE        = qr/\bsha256:\s*([0-9a-fA-F]{64}|n\/a|[^\s,;]+)/i;

# ==============================================================================
# Low-level path, I/O, and formatting helpers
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

sub strip_ws_bt {
    my ($s) = @_;
    $s = trim($s);
    $s =~ s/\A`+//;
    $s =~ s/`+\z//;
    return $s;
}

sub py_repr {
    my ($s) = @_;
    return 'None' unless defined $s;
    my $use_double = (index($s, "'") >= 0 && index($s, '"') < 0);
    my $q          = $use_double ? '"' : "'";
    my $out        = $s;
    $out =~ s/\\/\\\\/g;
    if ($use_double) {
        $out =~ s/"/\\"/g;
    } else {
        $out =~ s/'/\\'/g;
    }
    $out =~ s/\r/\\r/g;
    $out =~ s/\n/\\n/g;
    $out =~ s/\t/\\t/g;
    $out =~ s/([\x00-\x08\x0b\x0c\x0e-\x1f\x7f])/sprintf('\\x%02x', ord($1))/ge;
    return "$q$out$q";
}

sub split_lines {
    my ($text) = @_;
    return () if !defined($text) || $text eq '';
    my @lines = split /(?:\r\n|\n|\r)/, $text, -1;
    pop @lines if $text =~ /(?:\r\n|\n|\r)\z/;
    return @lines;
}

sub join_path {
    my (@parts) = @_;
    my @clean;
    for my $p (@parts) {
        next if !defined($p) || $p eq '';
        if ($p =~ m{\A/}) {
            @clean = ($p);
        } else {
            push @clean, $p;
        }
    }
    my $res = join('/', @clean);
    $res =~ s{/+}{/}g;
    $res =~ s{/\z}{} if length($res) > 1;
    return $res;
}

sub posix_name {
    my ($p) = @_;
    return '' unless defined $p;
    $p =~ s{/+\z}{};
    return '' if $p eq '';
    return $p =~ m{([^/]+)\z} ? $1 : '';
}

sub posix_parent {
    my ($p) = @_;
    return '' unless defined $p;
    $p =~ s{/+\z}{};
    return '/' if $p eq '';
    return $p =~ m{\A(.*)/[^/]+\z} ? ($1 eq '' ? '/' : $1) : '.';
}

sub posix_suffix {
    my ($p) = @_;
    my $name = posix_name($p);
    return '' if $name eq '' || $name =~ /\A\.+\z/;
    return ($name =~ /(\.[^.]+)\z/ && $-[1] > 0) ? $1 : '';
}

sub posix_stem {
    my ($p) = @_;
    my $name = posix_name($p);
    my $suf  = posix_suffix($name);
    return $suf ne '' ? substr($name, 0, length($name) - length($suf)) : $name;
}

sub has_dotdot_part {
    my ($p) = @_;
    for my $seg (split m{/}, $p) {
        return 1 if $seg eq '..';
    }
    return 0;
}

sub rel_to_root {
    my ($path, $root) = @_;
    my $p = $path;
    my $r = $root;
    $p =~ s{/+\z}{} if length($p) > 1;
    $r =~ s{/+\z}{} if length($r) > 1;
    return '.' if $p eq $r;
    if ($r eq '/') {
        $p =~ s{\A/+}{};
        return $p;
    }
    if (index($p, "$r/") == 0) {
        return substr($p, length($r) + 1);
    }
    die "$path is not in the subpath of $root\n";
}

sub path_exists_or_symlink {
    my ($path) = @_;
    my @lst = lstat(fs_path($path));
    return @lst ? 1 : 0;
}

sub path_is_dir {
    my ($path) = @_;
    return (-d fs_path($path)) ? 1 : 0;
}

sub ensure_dir_inside_root {
    my ($path, $root) = @_;
    my $fs  = fs_path($path);
    my @lst = lstat($fs);
    if (!@lst) {
        die "missing directory: $path\n";
    }
    my @st = stat($fs);
    if (!@st) {
        die "broken directory path: $path ($!)\n";
    }
    if (!-d $fs) {
        die "not a directory: $path\n";
    }
    my $resolved_raw = realpath($fs);
    if (!defined $resolved_raw) {
        die "cannot resolve directory: $path ($!)\n";
    }
    my $resolved = dec_utf8($resolved_raw);
    if (defined $root) {
        rel_to_root($resolved, $root);
    }
    return $resolved;
}

sub ensure_regular_file {
    my ($path, $root) = @_;
    my $fs  = fs_path($path);
    my @lst = lstat($fs);
    if (!@lst) {
        die "missing file: $path\n";
    }
    my @st = stat($fs);
    if (!@st) {
        die "missing file: $path ($!)\n";
    }
    my $resolved_raw = realpath($fs);
    if (!defined $resolved_raw) {
        die "cannot resolve path: $path ($!)\n";
    }
    my $resolved = dec_utf8($resolved_raw);
    if (defined $root) {
        rel_to_root($resolved, $root);
    }
    if (!S_ISREG($st[2])) {
        die "not a regular file: $path\n";
    }
    return $resolved;
}

sub safe_read_bytes {
    my ($path, $root) = @_;
    ensure_regular_file($path, $root);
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
    return $buf;
}

sub safe_read_text {
    my ($path, $root) = @_;
    my $bytes = safe_read_bytes($path, $root);
    return decode('UTF-8', $bytes, FB_DEFAULT);
}

sub sha256_file {
    my ($path, $root) = @_;
    ensure_regular_file($path, $root);
    my $fs = fs_path($path);
    sysopen(my $fh, $fs, O_RDONLY | O_NONBLOCK)
        or die "cannot open $path: $!\n";
    my @fst = stat($fh);
    if (!@fst || !S_ISREG($fst[2])) {
        close($fh);
        die "not a regular file: $path\n";
    }
    my $sha = Digest::SHA->new(256);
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
        $sha->add($chunk);
    }
    close($fh);
    return $sha->hexdigest;
}

sub list_dir_sorted {
    my ($dir) = @_;
    my $fs = fs_path($dir);
    opendir(my $dh, $fs) or die "cannot open directory $dir: $!\n";
    my @names;
    while (defined(my $e = readdir($dh))) {
        next if $e eq '.' || $e eq '..';
        push @names, dec_utf8($e);
    }
    closedir($dh);
    return sort @names;
}

sub walk_files_in_dir {
    my ($dir, $root, $out_ref) = @_;
    ensure_dir_inside_root($dir, $root);
    for my $name (list_dir_sorted($dir)) {
        next if substr($name, 0, 1) eq '.';
        my $p = join_path($dir, $name);
        if (path_is_dir($p)) {
            walk_files_in_dir($p, $root, $out_ref);
        } else {
            ensure_regular_file($p, $root);
            push @$out_ref, $p;
        }
    }
}

sub endswith_any {
    my ($str, $exts) = @_;
    my $low = lc($str);
    for my $ext (@$exts) {
        my $len = length($ext);
        return 1 if length($low) >= $len && substr($low, -$len) eq lc($ext);
    }
    return 0;
}

sub is_absent_sentinel {
    my ($val) = @_;
    my $s = lc(strip_ws_bt($val // ''));
    return ($s eq '' || $s eq "\x{2014}" || $s eq '-' || $s eq 'none' || $s eq 'n/a') ? 1 : 0;
}

sub run_cmd {
    my ($cmd, %opts) = @_;
    my $timeout = $opts{timeout} // 60;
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
        return (124, decode('UTF-8', $stdout_bytes, FB_DEFAULT),
                decode('UTF-8', $stderr_bytes, FB_DEFAULT) . "\n[timed out after ${timeout}s]");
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

sub parse_visual_style {
    my ($root) = @_;
    my %res = (
        floor_pt     => undef,
        named_widths => {},
        single_width => undef,
        id_widths    => {},
    );
    my $style_path = join_path($root, $CFG{style_path});
    return \%res unless path_exists_or_symlink($style_path);
    my $text = safe_read_text($style_path, $root);

    my $in_visual = 0;
    my $subsec    = '';
    my $headers;
    for my $raw (split_lines($text)) {
        my $line = $raw;
        $line =~ s/\r\z//;
        if ($line =~ /\A##\s+(.*)\z/) {
            my $h = lc(trim($1));
            $in_visual = ($h =~ /\Avisual\b/) ? 1 : 0;
            $subsec    = '';
            $headers   = undef;
            next;
        }
        next unless $in_visual;
        if ($line =~ /\A###\s+(.*)\z/) {
            $subsec  = lc(trim($1));
            $headers = undef;
            next;
        }
        my $cells = split_md_row($line);
        if (!defined $cells) {
            $headers = undef;
            next;
        }
        next if is_md_separator($cells);
        if (!defined $headers) {
            $headers = [ map { lc(trim($_)) } @$cells ];
            next;
        }
        my %row;
        my $lim = @$headers < @$cells ? scalar(@$headers) : scalar(@$cells);
        for my $i (0 .. $lim - 1) {
            $row{ $headers->[$i] } = $cells->[$i];
        }

        if ($subsec eq '' || $subsec =~ /visual\s+dials|dials/) {
            my $dial = lc(strip_ws_bt($row{dial} // ''));
            my $set  = strip_ws_bt($row{setting} // '');
            if ($dial =~ /min\s+(?:figure\s+)?type|font\s+floor/) {
                if ($set =~ /(\d+(?:\.\d+)?)\s*pt/i || $set =~ /\A(\d+(?:\.\d+)?)\z/) {
                    $res{floor_pt} = $1 + 0.0 if ($1 + 0.0) > 0;
                }
            } elsif ($dial =~ /target\s+slot\s+width|slot\s+width|textwidth/) {
                my %named;
                while ($set =~ /([A-Za-z0-9_-]+)\s*=\s*(\d+(?:\.\d+)?)\s*pt/gi) {
                    $named{ lc($1) } = $2 + 0.0 if ($2 + 0.0) > 0;
                }
                if (%named) {
                    $res{named_widths} = \%named;
                    my @vals = values %named;
                    $res{single_width} = $vals[0] if @vals == 1;
                } elsif ($set =~ /(\d+(?:\.\d+)?)\s*pt/i) {
                    $res{single_width} = $1 + 0.0 if ($1 + 0.0) > 0;
                }
            }
        } elsif ($subsec =~ /display\s+plan/) {
            my $id = uc(strip_ws_bt($row{id} // ''));
            my $sw = strip_ws_bt($row{'span / width'} // $row{'span/width'} // $row{width} // '');
            next if $id eq '' || $sw eq '';
            if ($sw =~ /(\d+(?:\.\d+)?)\s*pt/i) {
                $res{id_widths}{$id} = $1 + 0.0 if ($1 + 0.0) > 0;
            } elsif (exists $res{named_widths}{ lc($sw) }) {
                $res{id_widths}{$id} = $res{named_widths}{ lc($sw) };
            }
        }
    }
    return \%res;
}

# ==============================================================================
# YAML, Markdown, and TeX parsers
# ==============================================================================
sub strip_yaml_value {
    my ($raw) = @_;
    my $s = trim($raw);
    return '' if $s eq '';
    my $first = substr($s, 0, 1);
    if ($first eq "'" || $first eq '"') {
        my @ch = split //, $s;
        my $n  = scalar @ch;
        my @out;
        my $i = 1;
        while ($i < $n) {
            if ($first eq '"' && $ch[$i] eq '\\' && $i + 1 < $n) {
                push @out, $ch[$i + 1];
                $i += 2;
                next;
            }
            if ($ch[$i] eq $first) {
                return join('', @out);
            }
            push @out, $ch[$i];
            $i++;
        }
        $s =~ s/\A["']+//;
        $s =~ s/["']+\z//;
        return $s;
    }
    my @ch = split //, $s;
    for my $idx (0 .. $#ch) {
        if ($ch[$idx] eq '#' && ($idx == 0 || $ch[$idx - 1] =~ /\s/)) {
            $s = join('', @ch[0 .. $idx - 1]);
            last;
        }
    }
    return trim($s);
}

sub parse_flat_yml {
    my ($text) = @_;
    my %data;
    for my $raw (split_lines($text)) {
        my $line = $raw;
        $line =~ s/\r\z//;
        $line = trim($line);
        next if $line eq '' || substr($line, 0, 1) eq '#' || $line eq '---';
        if ($line =~ /\A([A-Za-z0-9_-]+):\s*(.*)\z/) {
            $data{ lc($1) } = strip_yaml_value($2);
        }
    }
    return \%data;
}

sub split_md_row {
    my ($line) = @_;
    my $stripped = trim($line);
    return undef unless substr($stripped, 0, 1) eq '|';
    my @parts = split /(?<!\\)\|/, $stripped, -1;
    shift @parts if @parts && trim($parts[0]) eq '';
    pop @parts   if @parts && trim($parts[-1]) eq '';
    my @cells;
    for my $p (@parts) {
        $p =~ s/\\\|/|/g;
        push @cells, trim($p);
    }
    return \@cells;
}

sub is_md_separator {
    my ($cells) = @_;
    return 0 unless $cells && @$cells;
    for my $c (@$cells) {
        return 0 unless trim($c) =~ /\A:?-{1,}:?\z/;
    }
    return 1;
}

sub parse_outline {
    my ($text) = @_;
    my (@chapters, @figures);
    my $cur_section = '';
    my $headers;

    for my $raw (split_lines($text)) {
        my $line = $raw;
        $line =~ s/\r\z//;
        if ($line =~ /\A##\s+(.*)\z/) {
            $cur_section = lc(trim($1));
            $headers     = undef;
            next;
        }
        my $cells = split_md_row($line);
        if (!defined $cells) {
            $headers = undef;
            next;
        }
        if (is_md_separator($cells)) {
            next;
        }
        if (!defined $headers) {
            $headers = [ map { lc(trim($_)) } @$cells ];
            next;
        }
        my %row;
        my $limit = @$headers < @$cells ? scalar(@$headers) : scalar(@$cells);
        for my $i (0 .. $limit - 1) {
            $row{ $headers->[$i] } = $cells->[$i];
        }
        if ($cur_section =~ /\A(?:chapters|sections)/) {
            push @chapters, \%row;
        } elsif ($cur_section =~ /\Afigures/) {
            push @figures, \%row;
        }
    }
    return (\@chapters, \@figures);
}

sub parse_manifest {
    my ($root) = @_;
    my $manifest = join_path($root, $CFG{manifest_path});
    return {} unless path_exists_or_symlink($manifest);
    my $text = safe_read_text($manifest, $root);
    my %entries;
    my $cur_key;
    for my $raw (split_lines($text)) {
        my $line = $raw;
        $line =~ s/\r\z//;
        if (substr($line, 0, 3) eq '## ') {
            my $key = trim(substr($line, 3));
            if ($key eq '' || substr($key, 0, 1) eq '/' || has_dotdot_part($key) || index($key, '\\') >= 0) {
                die 'invalid manifest path: ' . py_repr($key) . "\n";
            }
            $cur_key = $key;
            $entries{$cur_key} = {};
        } elsif (defined $cur_key) {
            my $trimmed = trim($line);
            if ($trimmed =~ /\A-\s*([A-Za-z0-9_-]+):\s*(.*)\z/) {
                $entries{$cur_key}{ lc($1) } = strip_yaml_value($2);
            }
        }
    }
    return \%entries;
}

sub strip_tex_comment {
    my ($line) = @_;
    my @ch = split //, $line;
    my $bs = 0;
    for my $idx (0 .. $#ch) {
        if ($ch[$idx] eq '%' && ($bs % 2) == 0) {
            return (join('', @ch[0 .. $idx - 1]), 1);
        }
        $bs = ($ch[$idx] eq '\\') ? $bs + 1 : 0;
    }
    return ($line, 0);
}

sub build_tex_stream {
    my ($text) = @_;
    my @chunks;
    my @line_starts;
    my $offset       = 0;
    my $prev_comment = 0;
    my $idx          = 0;
    for my $raw (split_lines($text)) {
        $idx++;
        my $line = $raw;
        $line =~ s/\r\z//;
        my ($code, $had_comment) = strip_tex_comment($line);
        my $piece = $code;
        $piece =~ s/\A[ \t]+// if $prev_comment;
        push @line_starts, [ $offset, $idx ];
        if ($had_comment) {
            push @chunks, $piece;
            $offset += length($piece);
        } else {
            push @chunks, $piece . ' ';
            $offset += length($piece) + 1;
        }
        $prev_comment = $had_comment;
    }
    return (join('', @chunks), \@line_starts);
}

sub offset_to_line {
    my ($line_starts, $offset) = @_;
    my ($lo, $hi) = (0, scalar(@$line_starts) - 1);
    my $ans = 1;
    while ($lo <= $hi) {
        my $mid = int(($lo + $hi) / 2);
        if ($line_starts->[$mid][0] <= $offset) {
            $ans = $line_starts->[$mid][1];
            $lo  = $mid + 1;
        } else {
            $hi = $mid - 1;
        }
    }
    return $ans;
}

sub skip_ws_chars {
    my ($ch, $pos) = @_;
    my $n = scalar @$ch;
    while ($pos < $n && ($ch->[$pos] eq ' ' || $ch->[$pos] eq "\t" || $ch->[$pos] eq "\n" || $ch->[$pos] eq "\r")) {
        $pos++;
    }
    return $pos;
}

sub consume_balanced_chars {
    my ($ch, $pos, $open_ch, $close_ch) = @_;
    my $n = scalar @$ch;
    return (undef, $pos) if $pos >= $n || $ch->[$pos] ne $open_ch;
    my $depth       = 0;
    my $brace_depth = 0;
    my $start       = $pos + 1;
    my $i           = $pos;
    while ($i < $n) {
        my $c = $ch->[$i];
        if ($c eq '\\' && $i + 1 < $n) {
            $i += 2;
            next;
        }
        if ($open_ch eq '[') {
            if ($c eq '{') {
                $brace_depth++;
            } elsif ($c eq '}' && $brace_depth > 0) {
                $brace_depth--;
            } elsif ($brace_depth == 0) {
                if ($c eq '[') {
                    $depth++;
                } elsif ($c eq ']') {
                    $depth--;
                    if ($depth == 0) {
                        my $seg = $start <= $i - 1 ? join('', @{$ch}[$start .. $i - 1]) : '';
                        return ($seg, $i + 1);
                    }
                }
            }
        } else {
            if ($c eq $open_ch) {
                $depth++;
            } elsif ($c eq $close_ch) {
                $depth--;
                if ($depth == 0) {
                    my $seg = $start <= $i - 1 ? join('', @{$ch}[$start .. $i - 1]) : '';
                    return ($seg, $i + 1);
                }
            }
        }
        $i++;
    }
    return (undef, $pos);
}

sub extract_tex_commands {
    my ($text) = @_;
    my ($stream, $line_starts) = build_tex_stream($text);
    my (@inputs, @graphics, @logos);
    my $has_inline = ($stream =~ /\\begin\s*\{(?:tikzpicture|pgfpicture|picture)\}/) ? 1 : 0;

    my @ch = split //, $stream;
    my $n  = scalar @ch;
    my $i  = 0;
    while ($i < $n) {
        if ($ch[$i] ne '\\') {
            $i++;
            next;
        }
        my $bs_start = $i;
        while ($i < $n && $ch[$i] eq '\\') {
            $i++;
        }
        next if (($i - $bs_start) % 2) == 0;
        my $cmd_start  = $i - 1;
        my $name_start = $i;
        while ($i < $n && $ch[$i] =~ /\p{Alpha}/) {
            $i++;
        }
        my $cmd = $name_start <= $i - 1 ? join('', @ch[$name_start .. $i - 1]) : '';
        next unless $cmd eq 'input' || $cmd eq 'include' || $cmd eq 'includegraphics' || $cmd eq 'thesislogo';
        my $pos = $i;
        if ($pos < $n && $ch[$pos] eq '*') {
            $pos++;
        }
        while (1) {
            my $p2 = skip_ws_chars(\@ch, $pos);
            if ($p2 < $n && $ch[$p2] eq '[') {
                my ($opt, $p3) = consume_balanced_chars(\@ch, $p2, '[', ']');
                last unless defined $opt;
                $pos = $p3;
            } else {
                last;
            }
        }
        my $p2 = skip_ws_chars(\@ch, $pos);
        next if $p2 >= $n || $ch[$p2] ne '{';
        my ($arg, $end_pos) = consume_balanced_chars(\@ch, $p2, '{', '}');
        next unless defined $arg;
        my $lno    = offset_to_line($line_starts, $cmd_start);
        my $target = $arg;
        $target =~ s/\s+/ /g;
        $target = trim($target);
        if ($cmd eq 'input' || $cmd eq 'include') {
            push @inputs, [ $lno, $target ];
        } elsif ($cmd eq 'thesislogo') {
            push @logos, [ $lno, $target ];
        } else {
            push @graphics, [ $lno, $target ];
        }
        $i = $end_pos;
    }
    return (\@inputs, \@graphics, $has_inline, \@logos);
}

sub graphic_target_stem {
    my ($target) = @_;
    my $t = $target // '';
    $t =~ s{\A[./]+}{};
    return '' if $t eq '';
    if (index($t, "$CFG{srcs_dir}/") == 0) {
        my $after = substr($t, length("$CFG{srcs_dir}/"));
        my ($stem) = index($after, '/') >= 0 ? split(m{/}, $after, 2) : split(/\./, $after, 2);
        return $stem // '';
    }
    if (index($t, $CFG{srcs_rel_prefix}) == 0) {
        my $after = substr($t, length($CFG{srcs_rel_prefix}));
        my ($stem) = index($after, '/') >= 0 ? split(m{/}, $after, 2) : split(/\./, $after, 2);
        return $stem // '';
    }
    my $base = posix_name($t);
    my ($stem) = split /\./, $base, 2;
    return $stem // '';
}

# ==============================================================================
# Owner key width detection, resolution, and path normalizers
# ==============================================================================
sub detect_front_owner_key {
    my ($root, $chapter_rows) = @_;
    my %widths;

    my $chaps_dir = join_path($root, $CFG{chaps_dir});
    if (path_exists_or_symlink($chaps_dir) && path_is_dir($chaps_dir)) {
        for my $name (list_dir_sorted($chaps_dir)) {
            next if substr($name, 0, 1) eq '.' || $name !~ /\.tex\z/;
            if ($name =~ /\A(\d{1,2})_/) {
                $widths{ length($1) } = 1;
            }
        }
    }
    for my $row (@$chapter_rows) {
        my $fcell = strip_ws_bt($row->{file} // '');
        if ($fcell =~ /(?:^|\/)(\d{1,2})_[^\/]+\.tex\z/) {
            $widths{ length($1) } = 1;
        }
    }

    my @w = sort keys %widths;
    return '0'    if @w == 1 && $w[0] == 1;
    return '00'   if @w == 1 && $w[0] == 2;
    return '0|00';
}

sub owner_key_matches {
    my ($actual, $expected) = @_;
    return 0 unless defined($actual) && $actual ne '' && defined($expected) && $expected ne '';
    return ($actual eq '0' || $actual eq '00') ? 1 : 0 if $expected eq '0|00';
    return ($expected eq '0' || $expected eq '00') ? 1 : 0 if $actual eq '0|00';
    return $actual eq $expected ? 1 : 0;
}

sub build_owner_key_resolver {
    my ($chapter_rows, $front_key) = @_;
    my %exact = (
        'main.tex'        => $front_key,
        'manus/main.tex'  => $front_key,
        'main-zh.tex'     => $front_key,
        'manus/main-zh.tex' => $front_key,
        'main'            => $front_key,
        'front'           => $front_key,
        'fronts'          => $front_key,
        'frontmatter'     => $front_key,
        'teaser'          => $front_key,
        '00'              => '00',
        '0'               => '0',
    );
    my @title_pairs;
    for my $row (@$chapter_rows) {
        my $num   = strip_ws_bt($row->{chapter} // $row->{'#'} // '');
        my $fcell = strip_ws_bt($row->{file}    // '');
        my $title = strip_ws_bt($row->{title}   // '');
        $fcell =~ s{\A[./]+}{};
        my $key;
        if ($fcell =~ m{\Amanus/fronts/[^/]+\.tex\z}i) {
            $key = $front_key;
        } elsif ($fcell =~ $CFG{chapter_file_key_re}) {
            $key = $1;
        } elsif ($num =~ /\A(\d{1,2})\z/) {
            if ($front_key eq '0') {
                $key = int($1) . '';
            } elsif ($front_key eq '00') {
                $key = sprintf('%02d', int($1));
            } else {
                $key = $1;
            }
        } elsif ($num =~ /\A([A-Za-z])\z/) {
            $key = lc($1);
        }
        next unless defined $key && $key ne '';

        if ($num ne '') {
            $exact{ lc($num) } = $key;
            if ($num =~ /\A\d{1,2}\z/) {
                my $ni = int($num);
                $exact{ "$ni" }                 = $key;
                $exact{ sprintf('%02d', $ni) }  = $key;
                $exact{ "§$ni" }                = $key;
                $exact{ sprintf('§%02d', $ni) } = $key;
            } elsif ($num =~ /\A([A-Za-z])\z/) {
                my $lc = lc($1);
                $exact{$lc}           = $key;
                $exact{"appendix $lc"} = $key;
            }
        }
        if ($fcell ne '') {
            $exact{ lc($fcell) } = $key;
            my $base = lc(posix_name($fcell));
            $exact{$base} = $key;
            my $stem = ($base =~ /\.tex\z/) ? substr($base, 0, length($base) - 4) : $base;
            $exact{$stem} = $key;
            if (index($stem, '_') >= 0) {
                my (undef, $rest) = split /_/, $stem, 2;
                $exact{$rest} = $key if defined $rest && $rest ne '';
            }
        }
        if ($title ne '') {
            $exact{ lc($title) } = $key;
            push @title_pairs, [ lc($title), $key ];
        }
    }

    return sub {
        my ($owner_cell) = @_;
        my $s = trim(strip_ws_bt($owner_cell // ''));
        return undef if $s eq '';
        $s =~ s{\A[./]+}{};
        my $low = lc($s);
        return $exact{$low} if exists $exact{$low};

        if ($low =~ m{\A(?:manus/)?fronts/[^/]+(?:\.tex)?\z}) {
            return $front_key;
        }
        if ($low =~ m{\A(?:manus/)?(?:chaps|backs)/(\d{1,2}|[a-z])_[^/]+(?:\.tex)?\z}) {
            return $1;
        }
        if ($low =~ m{\A(\d{1,2}|[a-z])_[^/]+(?:\.tex)?\z}) {
            return $1;
        }
        if ($low =~ /\A(?:chapter\s+|chap\.?\s+|ch\.?\s+|section\s+|sec\.?\s+|§\s*)?(\d{1,2})(?:[_:\s\-–—(]|\z)/) {
            my $n = int($1);
            return "$n"                if $front_key eq '0';
            return sprintf('%02d', $n) if $front_key eq '00';
            return $1;
        }
        if ($low =~ /\A(?:appendix\s+|app\.?\s+)([a-z])(?:[_:\s\-–—(]|\z)/) {
            return $1;
        }

        my %matches;
        for my $pair (@title_pairs) {
            my ($t, $k) = @$pair;
            if (index($t, $low) >= 0 || index($low, $t) >= 0) {
                $matches{$k} = 1;
            }
        }
        my @mk = keys %matches;
        return $mk[0] if @mk == 1;
        return undef;
    };
}

sub normalize_fig_file {
    my ($cell) = @_;
    my $s = trim(strip_ws_bt($cell // ''));
    return '' if $s eq '';
    $s =~ s{\A[./]+}{};
    my $figs_pfx = "$CFG{figs_dir}/";
    return $s if index($s, $figs_pfx) == 0;
    return "$CFG{manus_prefix}/$s" if index($s, $CFG{figs_rel_prefix}) == 0;
    if (index($s, '/') < 0) {
        return $figs_pfx . ($s =~ /\.tex\z/ ? $s : "$s.tex");
    }
    return $s;
}

sub normalize_source_path {
    my ($cell) = @_;
    my $s = trim(strip_ws_bt($cell // ''));
    return '' if is_absent_sentinel($s);
    $s =~ s{\A[./]+}{};
    return "$CFG{manus_prefix}/$s" if index($s, $CFG{srcs_rel_prefix}) == 0;
    return $s;
}

sub file_stem_and_key {
    my ($rel_path) = @_;
    my $name = posix_name($rel_path);
    my $stem;
    if ($name =~ /\.tex\z/) {
        $stem = substr($name, 0, length($name) - 4);
    } else {
        ($stem) = split /\./, $name, 2;
    }
    my $key = ($stem =~ $CFG{owner_key_re}) ? $1 : undef;
    return ($stem, $key);
}

sub extract_evidence_mates_paths {
    my ($cell) = @_;
    return () if is_absent_sentinel($cell);
    my $s = $cell // '';
    $s =~ s/`//g;
    my @rels;
    my %seen;
    while ($s =~ /$MATES_PATH_RE/g) {
        my $m = $1;
        $m =~ s/[.,;:]+\z//;
        next if $m eq '' || $seen{$m}++;
        push @rels, $m;
    }
    return @rels;
}

# ==============================================================================
# Core audit checks
# ==============================================================================
sub audit_src_anchors {
    my ($root, $rel_path, $manifest, $disk_sha_cache, $require_sha) = @_;
    my (@findings, @unchecked, @cited_mates);
    my %cited_seen;
    my $text = safe_read_text(join_path($root, $rel_path), $root);

    my $lno = 0;
    for my $raw (split_lines($text)) {
        $lno++;
        my $line = $raw;
        $line =~ s/\r\z//;
        my @payloads;
        while ($line =~ /$HTML_SRC_RE/g) {
            push @payloads, $1;
        }
        if (!@payloads && $line =~ /$LINE_SRC_RE/) {
            push @payloads, $1;
        }
        for my $payload (@payloads) {
            my @mates_rels;
            while ($payload =~ /$MATES_PATH_RE/g) {
                my $m = $1;
                $m =~ s/[.,;:]+\z//;
                push @mates_rels, $m if $m ne '';
            }
            next unless @mates_rels;
            my $recorded_sha = ($payload =~ /$SHA_RE/) ? lc($1) : undef;

            for my $mrel (@mates_rels) {
                if ($mrel eq '' || substr($mrel, 0, 1) eq '/' || has_dotdot_part($mrel) || index($mrel, '\\') >= 0) {
                    push @findings, "[invalid-src-path] $rel_path:$lno: unsafe $EV_ROOT path '$EV_PREFIX$mrel'";
                    next;
                }
                if (!exists $manifest->{$mrel}) {
                    push @findings,
                        "[unregistered-evidence] $rel_path:$lno: $EV_PREFIX$mrel is not registered in $CFG{manifest_path}";
                    next;
                }
                my $disk_path = join_path($root, $EV_ROOT, $mrel);
                if (!path_exists_or_symlink($disk_path)) {
                    push @findings,
                        "[missing-evidence-file] $rel_path:$lno: $EV_PREFIX$mrel is missing on disk";
                    next;
                }
                if (!$cited_seen{$mrel}++) {
                    push @cited_mates, $mrel;
                }
                if (!exists $disk_sha_cache->{$mrel}) {
                    $disk_sha_cache->{$mrel} = sha256_file($disk_path, $root);
                }
                my $disk_sha = $disk_sha_cache->{$mrel};
                my $man_sha  = lc($manifest->{$mrel}{sha256} // '');

                if ($man_sha ne '' && $man_sha ne 'n/a' && $disk_sha ne $man_sha) {
                    push @findings,
                        "[tampered-evidence] $rel_path:$lno: $EV_PREFIX$mrel disk sha256 (" . substr($disk_sha, 0, 12) . ") "
                        . "disagrees with $CFG{manifest_path} (" . substr($man_sha, 0, 12) . ")";
                }

                if (defined $recorded_sha) {
                    if ($man_sha ne '' && $man_sha ne 'n/a' && $recorded_sha ne $man_sha) {
                        push @findings,
                            "[evidence-sha-mismatch] $rel_path:$lno: recorded sha256 (" . substr($recorded_sha, 0, 12) . ") "
                            . "!= MANIFEST.md (" . substr($man_sha, 0, 12) . ") for $EV_PREFIX$mrel — rebuild figure and return row to in-progress";
                    } elsif ($recorded_sha ne $disk_sha) {
                        push @findings,
                            "[evidence-disk-sha-mismatch] $rel_path:$lno: recorded sha256 (" . substr($recorded_sha, 0, 12) . ") "
                            . "!= disk sha256 (" . substr($disk_sha, 0, 12) . ") for $EV_PREFIX$mrel";
                    }
                } elsif ($require_sha) {
                    push @unchecked, "$rel_path:$lno: $EV_PREFIX$mrel has no recorded sha256: (unchecked)";
                }
            }
        }
    }
    return (\@findings, \@unchecked, \@cited_mates);
}

sub find_rendered_graphics_for_stem {
    my ($srcs_dir, $stem, $root) = @_;
    return () unless path_is_dir($srcs_dir);
    my @found;
    for my $ext (@GRAPHIC_EXTS) {
        my $cand = join_path($srcs_dir, $stem . $ext);
        push @found, $cand if path_exists_or_symlink($cand);
    }
    my $subdir = join_path($srcs_dir, $stem);
    if (path_exists_or_symlink($subdir) && path_is_dir($subdir)) {
        my @subfiles;
        walk_files_in_dir($subdir, $root, \@subfiles);
        for my $sf (@subfiles) {
            push @found, $sf if endswith_any($sf, \@GRAPHIC_EXTS);
        }
    }
    return @found;
}

sub find_editable_sources_for_stem {
    my ($srcs_dir, $stem, $root) = @_;
    return () unless path_is_dir($srcs_dir);
    my @found;
    for my $ext (@EDITABLE_EXTS) {
        my $cand = join_path($srcs_dir, $stem . $ext);
        push @found, $cand if path_exists_or_symlink($cand);
    }
    my $subdir = join_path($srcs_dir, $stem);
    if (path_exists_or_symlink($subdir) && path_is_dir($subdir)) {
        my @subfiles;
        walk_files_in_dir($subdir, $root, \@subfiles);
        for my $sf (@subfiles) {
            push @found, $sf if endswith_any($sf, \@EDITABLE_EXTS);
        }
    }
    return @found;
}

sub find_evidence_maps_for_stem {
    my ($srcs_dir, $stem, $root) = @_;
    return () unless path_is_dir($srcs_dir);
    my @found;
    for my $suf ($CFG{map_suffix}, $CFG{legacy_sources_suffix}) {
        my $cand = join_path($srcs_dir, $stem . $suf);
        push @found, $cand if path_exists_or_symlink($cand);
    }
    my $subdir = join_path($srcs_dir, $stem);
    if (path_exists_or_symlink($subdir) && path_is_dir($subdir)) {
        my @subfiles;
        walk_files_in_dir($subdir, $root, \@subfiles);
        for my $sf (@subfiles) {
            if (endswith_any($sf, [ $CFG{map_suffix}, $CFG{legacy_sources_suffix} ])
                || lc(posix_name($sf)) eq 'map.md')
            {
                push @found, $sf;
            }
        }
    }
    return @found;
}

sub resolve_graphic_target {
    my ($root, $target) = @_;
    my $t = $target;
    $t =~ s{\A[./]+}{};
    my @bases;
    if (index($t, "$CFG{srcs_dir}/") == 0) {
        @bases = (join_path($root, $t));
    } elsif (index($t, $CFG{srcs_rel_prefix}) == 0) {
        @bases = (join_path($root, $CFG{manus_prefix}, $t));
    } elsif (index($t, '/') < 0) {
        @bases = (join_path($root, $CFG{srcs_dir}, $t));
    } else {
        @bases = (
            join_path($root, $CFG{manus_prefix}, $t),
            join_path($root, $CFG{srcs_dir}, $t),
        );
    }

    for my $base (@bases) {
        my $suf = lc(posix_suffix($base));
        my @candidates;
        if (grep { $_ eq $suf } @GRAPHIC_EXTS) {
            @candidates = ($base);
        } else {
            @candidates = map { $base . $_ } @GRAPHIC_EXTS;
        }
        for my $cand (@candidates) {
            if (path_exists_or_symlink($cand)) {
                ensure_regular_file($cand, $root);
                return rel_to_root($cand, $root);
            }
        }
    }
    return undef;
}

sub graphic_owner_stem {
    my ($resolved_rel) = @_;
    my $srcs_pfx = "$CFG{srcs_dir}/";
    if (index($resolved_rel, $srcs_pfx) == 0) {
        my $after = substr($resolved_rel, length($srcs_pfx));
        if (index($after, '/') >= 0) {
            my ($top) = split m{/}, $after, 2;
            return $top;
        }
    }
    return posix_stem($resolved_rel);
}

sub check_render_yml {
    my ($root, $render_yml_path, $expected_src_path, $default_pdf_path) = @_;
    my @findings;
    my $rel_yml = rel_to_root($render_yml_path, $root);
    my $meta    = parse_flat_yml(safe_read_text($render_yml_path, $root));
    my $rec_src = lc($meta->{source_sha256} // '');
    my $rec_out = lc($meta->{output_sha256} // '');

    my $src_path = $expected_src_path;
    if (($meta->{source} // '') ne '') {
        my $srel = $meta->{source};
        if (index($srel, "$CFG{manus_prefix}/") == 0) {
            $src_path = join_path($root, $srel);
        } else {
            $src_path = join_path(posix_parent($render_yml_path), $srel);
        }
    }

    my $out_rel = $meta->{output} // '';
    my $out_path;
    if ($out_rel ne '') {
        my $manus_pfx = "$CFG{manus_prefix}/";
        if (index($out_rel, $manus_pfx) == 0) {
            $out_path = join_path($root, $out_rel);
        } else {
            $out_path = join_path(posix_parent($render_yml_path), $out_rel);
        }
    } else {
        $out_path = $default_pdf_path;
    }

    if ($rec_src eq '') {
        push @findings, "[render-missing-hash] $rel_yml: missing source_sha256";
    } elsif (!defined($src_path) || !path_exists_or_symlink($src_path)) {
        my $desc = defined($src_path) ? rel_to_root($src_path, $root) : '(unspecified source)';
        push @findings, "[missing-source] $rel_yml: source $desc absent";
    } else {
        my $actual_src = sha256_file($src_path, $root);
        if ($rec_src ne $actual_src) {
            push @findings,
                "[render-source-hash-mismatch] $rel_yml: source_sha256 (" . substr($rec_src, 0, 12) . ") != "
                . rel_to_root($src_path, $root) . " (" . substr($actual_src, 0, 12) . ")";
        }
    }

    if ($rec_out eq '') {
        push @findings, "[render-missing-hash] $rel_yml: missing output_sha256";
    } elsif (!path_exists_or_symlink($out_path)) {
        push @findings, "[missing-render] $rel_yml: rendered output " . rel_to_root($out_path, $root) . " absent";
    } else {
        my $actual_out = sha256_file($out_path, $root);
        if ($rec_out ne $actual_out) {
            push @findings,
                "[render-output-hash-mismatch] $rel_yml: output_sha256 (" . substr($rec_out, 0, 12) . ") != "
                . rel_to_root($out_path, $root) . " (" . substr($actual_out, 0, 12) . ")";
        }
    }
    return @findings;
}

sub run_audit {
    my ($root, %opts) = @_;
    my $no_pdf_check = $opts{no_pdf_check} ? 1 : 0;
    my $outline_path = join_path($root, $CFG{outline_path});
    if (!path_exists_or_symlink($outline_path)) {
        die "$CFG{outline_path} is absent ($CFG{outline_missing_hint})\n";
    }

    my $outline_text = safe_read_text($outline_path, $root);
    my ($chapter_rows, $figure_rows) = parse_outline($outline_text);
    my $front_key         = detect_front_owner_key($root, $chapter_rows);
    my $resolve_owner_key = build_owner_key_resolver($chapter_rows, $front_key);
    my $manifest          = parse_manifest($root);
    my $visual_style      = parse_visual_style($root);
    my %disk_sha_cache;

    my $self_abs = realpath(fs_path($0));
    my $fig_check_bin = defined($self_abs)
        ? join_path(dirname(dec_utf8($self_abs)), 'fig_check.pl')
        : undef;

    my $figs_dir = join_path($root, $CFG{figs_dir});
    my $srcs_dir = join_path($root, $CFG{srcs_dir});

    my (@findings, @unchecked_notes, @pdf_warnings, @pdf_degraded, @row_reports);
    my %audited_src_files;
    my (%planned_files, %planned_stems, %mates_origin_stems);

    my $slide_ext      = $CFG{slide_source_ext};
    my $html_ext       = $CFG{html_source_ext};
    my $map_suf        = $CFG{map_suffix};
    my $render_yml_suf = $CFG{render_meta_suffix};
    my $render_def_ext = $CFG{render_default_ext};
    my $text_src_exts  = $CFG{text_source_exts};
    my $bin_ev_exts    = $CFG{binary_evidence_exts};

    for my $row (@$figure_rows) {
        my $fid           = strip_ws_bt($row->{id} // '') || '?';
        my $file_rel      = normalize_fig_file($row->{file} // '');
        my $owner_cell    = trim($row->{chapter} // $row->{section} // '');
        my $evidence_cell = trim($row->{evidence} // '');
        my $source_rel    = normalize_source_path($row->{source} // '');
        my $status        = lc(strip_ws_bt($row->{status} // ''));
        my $is_active     = !$INACTIVE_STATUS{$status} ? 1 : 0;
        my @row_issues;

        if ($file_rel eq '') {
            my $issue = "[missing-outline-file] $fid: empty File column in $CFG{outline_path}";
            push @findings,    $issue;
            push @row_reports, [ $fid, '(empty)', $status, [$issue] ];
            next;
        }

        my ($stem, $actual_key) = file_stem_and_key($file_rel);
        $planned_files{$file_rel} = $row;
        $planned_stems{$stem}     = $row;

        # 1. Owner chapter/appendix/front key check
        my $expected_key = $resolve_owner_key->($owner_cell);
        if (!defined $expected_key) {
            push @row_issues,
                "[unknown-chapter] $fid ($file_rel): Chapter '$owner_cell' did not resolve to an owner key";
        } elsif (!owner_key_matches($actual_key, $expected_key)) {
            push @row_issues,
                "[chapter-key-mismatch] $fid ($file_rel): key '" . ($actual_key // '?') . "' != "
                . "expected '$expected_key' for Chapter '$owner_cell'";
        }

        # 2. Evidence column verification (STORY `Evidence` column)
        my %row_cited_mates;
        my $has_evidence   = !is_absent_sentinel($evidence_cell);
        my @ev_mates_paths = extract_evidence_mates_paths($evidence_cell);
        for my $mrel (@ev_mates_paths) {
            if (substr($mrel, 0, 1) eq '/' || has_dotdot_part($mrel) || index($mrel, '\\') >= 0) {
                push @row_issues, "[invalid-evidence-path] $fid: unsafe $EV_ROOT path '$EV_PREFIX$mrel'";
                next;
            }
            if (endswith_any($mrel, \@GRAPHIC_EXTS)) {
                $mates_origin_stems{$stem} = 1;
            }
            if (!exists $manifest->{$mrel}) {
                push @row_issues,
                    "[unregistered-evidence] $fid: $EV_PREFIX$mrel in Evidence column is not registered in $CFG{manifest_path}";
                next;
            }
            my $mpath = join_path($root, $EV_ROOT, $mrel);
            if (!path_exists_or_symlink($mpath)) {
                if ($is_active) {
                    push @row_issues, "[missing-evidence-file] $fid: $EV_PREFIX$mrel absent on disk";
                }
            } else {
                $row_cited_mates{$mrel} = 1;
                if (!exists $disk_sha_cache{$mrel}) {
                    $disk_sha_cache{$mrel} = sha256_file($mpath, $root);
                }
                my $man_sha = lc($manifest->{$mrel}{sha256} // '');
                if ($man_sha ne '' && $man_sha ne 'n/a' && $disk_sha_cache{$mrel} ne $man_sha) {
                    push @row_issues,
                        "[tampered-evidence] $fid: $EV_PREFIX$mrel disk sha256 != $CFG{manifest_path}";
                }
            }
        }

        # 3. Figure .tex file & included graphics check
        my $fig_path           = join_path($root, $file_rel);
        my $fig_exists         = path_exists_or_symlink($fig_path);
        my $has_inline_drawing = 0;
        if ($fig_exists) {
            my $fig_text = safe_read_text($fig_path, $root);
            my (undef, $fig_graphics, $inline_flag) = extract_tex_commands($fig_text);
            $has_inline_drawing = $inline_flag;
            my ($f_src_issues, undef, $f_cited) = audit_src_anchors($root, $file_rel, $manifest, \%disk_sha_cache, 0);
            push @row_issues, @$f_src_issues;
            $row_cited_mates{$_} = 1 for @$f_cited;
            $audited_src_files{$file_rel} = 1;
            if (!@$fig_graphics && !$has_inline_drawing && $is_active) {
                push @row_issues, "[figure-without-graphic] $fid ($file_rel): no \\includegraphics or inline drawing";
            }
            for my $g (@$fig_graphics) {
                my ($g_lno, $g_target) = @$g;
                my $resolved_g = resolve_graphic_target($root, $g_target);
                if (!defined $resolved_g) {
                    push @row_issues,
                        "[missing-render] $fid ($file_rel:$g_lno): graphic '$g_target' not found under $CFG{srcs_dir}/";
                } else {
                    my $g_stem = graphic_owner_stem($resolved_g);
                    if ($g_stem ne $stem) {
                        push @row_issues,
                            "[graphic-name-mismatch] $fid ($file_rel:$g_lno): includes '$resolved_g' "
                            . "whose stem '$g_stem' != figure stem '$stem'";
                    }
                }
            }
        } elsif ($is_active) {
            push @row_issues, "[missing-file] $fid: $file_rel absent on disk (status: $status)";
        }

        # 4. Evidence map (<owner>_<slug>.map.md), editable sources, and optional .render.yml
        my @maps      = find_evidence_maps_for_stem($srcs_dir, $stem, $root);
        my @editables = find_editable_sources_for_stem($srcs_dir, $stem, $root);
        my @renders   = find_rendered_graphics_for_stem($srcs_dir, $stem, $root);

        for my $mp (@maps) {
            my $m_rel = rel_to_root($mp, $root);
            next if $audited_src_files{$m_rel};
            my ($m_issues, $m_unchk, $m_cited) = audit_src_anchors($root, $m_rel, $manifest, \%disk_sha_cache, 1);
            push @row_issues,      @$m_issues;
            push @unchecked_notes, @$m_unchk;
            $row_cited_mates{$_} = 1 for @$m_cited;
            $audited_src_files{$m_rel} = 1;
        }

        if ($is_active && $has_evidence && !@maps) {
            push @row_issues,
                "[missing-evidence-map] $fid: $CFG{srcs_dir}/$stem$map_suf is missing for evidence-bearing figure";
        }

        for my $ed (@editables) {
            my $e_rel = rel_to_root($ed, $root);
            if (endswith_any($e_rel, $text_src_exts) && !$audited_src_files{$e_rel}) {
                my ($e_issues, $e_unchk, $e_cited) = audit_src_anchors($root, $e_rel, $manifest, \%disk_sha_cache, 1);
                push @row_issues,      @$e_issues;
                push @unchecked_notes, @$e_unchk;
                $row_cited_mates{$_} = 1 for @$e_cited;
                $audited_src_files{$e_rel} = 1;
            }
        }

        # Optional explicit Source column support (if present in outline table)
        if (index($source_rel, $EV_PREFIX) == 0) {
            my $mates_key = substr($source_rel, length($EV_PREFIX));
            $mates_origin_stems{$stem} = 1;
            if (!exists $manifest->{$mates_key}) {
                push @row_issues,
                    "[unregistered-mates-source] $fid: $source_rel is not in $CFG{manifest_path}";
            } else {
                my $mpath = join_path($root, $source_rel);
                if (!path_exists_or_symlink($mpath)) {
                    if ($is_active) {
                        push @row_issues, "[missing-source] $fid: $source_rel absent on disk";
                    }
                } else {
                    $row_cited_mates{$mates_key} = 1;
                    if (!exists $disk_sha_cache{$mates_key}) {
                        $disk_sha_cache{$mates_key} = sha256_file($mpath, $root);
                    }
                    my $man_sha = lc($manifest->{$mates_key}{sha256} // '');
                    if ($man_sha ne '' && $man_sha ne 'n/a' && $disk_sha_cache{$mates_key} ne $man_sha) {
                        push @row_issues,
                            "[tampered-evidence] $fid: $source_rel disk sha256 != $CFG{manifest_path}";
                    }
                }
            }
        } elsif ($source_rel ne '') {
            my $src_path   = join_path($root, $source_rel);
            my $src_exists = path_exists_or_symlink($src_path);
            if (index($source_rel, "$CFG{srcs_dir}/") == 0) {
                my ($src_stem) = split /\./, posix_name($source_rel), 2;
                if ($src_stem ne $stem) {
                    push @row_issues,
                        "[source-name-mismatch] $fid: Source '$source_rel' stem '$src_stem' != '$stem'";
                }
            }
            if (!$src_exists && $is_active) {
                push @row_issues, "[missing-source] $fid: $source_rel absent on disk (status: $status)";
            }
        }

        # Active non-inline figures must have a rendered graphic and an editable or mates origin
        if ($is_active && !$has_inline_drawing) {
            if (!@renders) {
                push @row_issues,
                    "[missing-render] $fid: no rendered graphic under $CFG{srcs_dir}/$stem.* (status: $status)";
            }
            if (!@editables && !$mates_origin_stems{$stem} && $source_rel eq '') {
                push @row_issues,
                    "[missing-source] $fid: no editable source under $CFG{srcs_dir}/$stem.* and no mates/ graphic origin";
            }
        }

        # Verify optional .render.yml when present
        my $render_yml = join_path($srcs_dir, $stem . $render_yml_suf);
        if (path_exists_or_symlink($render_yml)) {
            my $pdf_path = join_path($srcs_dir, $stem . $render_def_ext);
            my $exp_src;
            if ($source_rel ne '' && index($source_rel, $EV_PREFIX) != 0) {
                $exp_src = join_path($root, $source_rel);
            } else {
                # Prefer .html, then .pptx, then other editable sources for this stem
                my $html_cand = join_path($srcs_dir, $stem . $html_ext);
                my $pptx_cand = join_path($srcs_dir, $stem . $slide_ext);
                if (path_exists_or_symlink($html_cand)) {
                    $exp_src = $html_cand;
                } elsif (path_exists_or_symlink($pptx_cand)) {
                    $exp_src = $pptx_cand;
                } elsif (@editables) {
                    $exp_src = $editables[0];
                }
            }
            push @row_issues, check_render_yml($root, $render_yml, $exp_src, $pdf_path);
        }

        # 4b. Integrated PDF print-quality & strays check via sibling fig_check.pl
        if (!$no_pdf_check && $is_active && defined($fig_check_bin) && -f fs_path($fig_check_bin)) {
            my @pdf_renders = grep { lc(posix_suffix($_)) eq '.pdf' } @renders;
            if (@pdf_renders) {
                my @text_mates_paths;
                for my $mrel (sort keys %row_cited_mates) {
                    next if endswith_any($mrel, $bin_ev_exts);
                    my $mp = join_path($root, $EV_ROOT, $mrel);
                    if (path_exists_or_symlink($mp)) {
                        ensure_regular_file($mp, $root);
                        push @text_mates_paths, $mp;
                    }
                }
                my $floor_pt = $visual_style->{floor_pt} // $CFG{default_floor_pt};
                my $slot_w   = $visual_style->{id_widths}{ uc($fid) } // $visual_style->{single_width};

                for my $pdf_p (@pdf_renders) {
                    ensure_regular_file($pdf_p, $root);
                    my $pdf_rel = rel_to_root($pdf_p, $root);
                    my @cmd = ($^X, $fig_check_bin, $pdf_p, '--floor', $floor_pt, '--quiet');
                    push @cmd, ('--width', $slot_w) if defined $slot_w;
                    if (@text_mates_paths) {
                        push @cmd, '--strays';
                        for my $sp (@text_mates_paths) {
                            push @cmd, ('--sources', $sp);
                        }
                        push @cmd, ('--sources', $fig_path) if $fig_exists;
                    } else {
                        push @cmd, '--no-strays';
                    }

                    my ($frc, $fout, $ferr) = run_cmd(\@cmd, timeout => 60);
                    my $saw_err = 0;
                    for my $fl (split_lines($fout)) {
                        my $l = trim($fl);
                        next if $l eq '';
                        if ($l =~ /\AERROR\s+(\[[^\]]+\])\s*(.*)\z/) {
                            $saw_err = 1;
                            push @row_issues, "$1 $fid ($pdf_rel): $2";
                        } elsif ($l =~ /\AWARN\s+(\[[^\]]+\])\s*(.*)\z/) {
                            push @pdf_warnings, "$1 $fid ($pdf_rel): $2";
                        } elsif ($l =~ /\ADEGRADED\s+(.*)\z/) {
                            push @pdf_degraded, "$fid ($pdf_rel): $1";
                        }
                    }
                    if ($frc == 2 && !$saw_err) {
                        push @row_issues, "[pdf-check-failed] $fid ($pdf_rel): fig_check.pl exited 2";
                    } elsif ($frc != 0 && $frc != 2) {
                        my $msg = trim($ferr || $fout || "exit $frc");
                        push @row_issues, "[pdf-check-error] $fid ($pdf_rel): $msg";
                    }
                }
            }
        }

        push @findings,    @row_issues;
        push @row_reports, [ $fid, $file_rel, $status, \@row_issues ];
    }

    # 5. Scan disk manus/figs/*.tex for unplanned figure files
    my @disk_fig_tex;
    if (path_exists_or_symlink($figs_dir)) {
        ensure_dir_inside_root($figs_dir, $root);
        for my $name (list_dir_sorted($figs_dir)) {
            next if substr($name, 0, 1) eq '.' || $name !~ /\.tex\z/;
            my $p = join_path($figs_dir, $name);
            next if path_is_dir($p);
            ensure_regular_file($p, $root);
            my $rel = rel_to_root($p, $root);
            push @disk_fig_tex, $rel;
            if (!exists $planned_files{$rel}) {
                push @findings, "[unplanned-figure-file] $rel: present on disk with no row in $CFG{outline_path}";
            }
            if (!$audited_src_files{$rel}) {
                my ($f_issues) = audit_src_anchors($root, $rel, $manifest, \%disk_sha_cache, 0);
                push @findings, @$f_issues;
                $audited_src_files{$rel} = 1;
            }
        }
    }

    # Collect \thesislogo{...} graphic stems from entry points, degree/profile.tex,
    # and manus/fronts/*.tex so cover logos stored under manus/figs/srcs/ are exempt
    # from figure-outline [unplanned-graphic] and [orphan-graphic] findings.
    my %logo_stems;
    my @logo_sources;
    my %logo_seen;
    my $manus_dir = join_path($root, $CFG{manus_prefix});
    for my $main_rel (@{ $CFG{main_tex_files} }) {
        my $p = join_path($root, $main_rel);
        if (path_exists_or_symlink($p) && !path_is_dir($p)) {
            $logo_seen{$main_rel} = 1;
            push @logo_sources, $p;
        }
    }
    if (path_exists_or_symlink($manus_dir) && path_is_dir($manus_dir)) {
        for my $name (list_dir_sorted($manus_dir)) {
            next if substr($name, 0, 1) eq '.' || $name !~ /\.tex\z/;
            my $rel = "$CFG{manus_prefix}/$name";
            next if $logo_seen{$rel};
            my $p = join_path($manus_dir, $name);
            next if path_is_dir($p);
            $logo_seen{$rel} = 1;
            push @logo_sources, $p;
        }
    }
    my $profile_tex = join_path($root, 'degree/profile.tex');
    if (path_exists_or_symlink($profile_tex) && !path_is_dir($profile_tex)) {
        push @logo_sources, $profile_tex;
    }
    my $fronts_dir_logo = join_path($root, $CFG{fronts_dir});
    if (path_exists_or_symlink($fronts_dir_logo) && path_is_dir($fronts_dir_logo)) {
        for my $name (list_dir_sorted($fronts_dir_logo)) {
            next if substr($name, 0, 1) eq '.' || $name !~ /\.tex\z/;
            my $p = join_path($fronts_dir_logo, $name);
            next if path_is_dir($p);
            push @logo_sources, $p;
        }
    }
    for my $lp (@logo_sources) {
        ensure_regular_file($lp, $root);
        my $ltext = safe_read_text($lp, $root);
        my (undef, undef, undef, $logos) = extract_tex_commands($ltext);
        for my $lg (@$logos) {
            my $lstem = graphic_target_stem($lg->[1]);
            $logo_stems{$lstem} = 1 if $lstem ne '';
        }
    }

    # 6. Scan disk manus/figs/srcs/ (and multi-file subdirs) for orphan graphics & unaudited maps
    my @disk_graphics;
    my %disk_editables_by_stem;
    if (path_exists_or_symlink($srcs_dir)) {
        ensure_dir_inside_root($srcs_dir, $root);
        my @entries = list_dir_sorted($srcs_dir);

        # First pass: collect editable stems and validate all entries (FIFO / symlink fail-fast)
        my @top_files;
        my @subdir_files;
        for my $name (@entries) {
            next if substr($name, 0, 1) eq '.';
            my $p = join_path($srcs_dir, $name);
            if (path_is_dir($p)) {
                my @sub;
                walk_files_in_dir($p, $root, \@sub);
                for my $sf (@sub) {
                    push @subdir_files, [ $name, $sf ];
                    if (endswith_any($sf, \@EDITABLE_EXTS)) {
                        $disk_editables_by_stem{$name} = 1;
                    }
                }
            } else {
                ensure_regular_file($p, $root);
                push @top_files, [ $name, $p ];
                my ($stem) = split /\./, $name, 2;
                if (endswith_any($name, \@EDITABLE_EXTS)) {
                    $disk_editables_by_stem{$stem} = 1;
                }
            }
        }

        my %manifest_basenames = map { posix_name($_) => 1 } keys %$manifest;

        for my $pair (@top_files) {
            my ($name, $p) = @$pair;
            my $rel = rel_to_root($p, $root);
            my ($stem) = split /\./, $name, 2;

            if ((endswith_any($name, [ $map_suf, $CFG{legacy_sources_suffix} ])
                    || endswith_any($name, $text_src_exts))
                && !$audited_src_files{$rel})
            {
                my ($s_issues, $s_unchk) = audit_src_anchors($root, $rel, $manifest, \%disk_sha_cache, 1);
                push @findings,        @$s_issues;
                push @unchecked_notes, @$s_unchk;
                $audited_src_files{$rel} = 1;
            }

            if (endswith_any($name, \@GRAPHIC_EXTS)) {
                push @disk_graphics, $rel;
                next if exists $logo_stems{$stem};
                my $has_local_origin = $disk_editables_by_stem{$stem} ? 1 : 0;
                my $has_mates_origin = ($mates_origin_stems{$stem} || $manifest_basenames{$name}) ? 1 : 0;
                if (!$has_local_origin && !$has_mates_origin) {
                    push @findings,
                        "[orphan-graphic] $rel: no local editable source ($stem.{html,pptx,py,r,jl,tex,drawio,svg}) "
                        . "and no registered $CFG{manifest_path} origin";
                }
                if (!exists $planned_stems{$stem}) {
                    push @findings,
                        "[unplanned-graphic] $rel: stem '$stem' has no row in $CFG{outline_path}";
                }
            }
        }

        for my $pair (@subdir_files) {
            my ($stem, $p) = @$pair;
            my $rel  = rel_to_root($p, $root);
            my $name = posix_name($p);

            if ((endswith_any($name, [ $map_suf, $CFG{legacy_sources_suffix} ])
                    || lc($name) eq 'map.md'
                    || endswith_any($name, $text_src_exts))
                && !$audited_src_files{$rel})
            {
                my ($s_issues, $s_unchk) = audit_src_anchors($root, $rel, $manifest, \%disk_sha_cache, 1);
                push @findings,        @$s_issues;
                push @unchecked_notes, @$s_unchk;
                $audited_src_files{$rel} = 1;
            }

            if (endswith_any($name, \@GRAPHIC_EXTS)) {
                push @disk_graphics, $rel;
                next if exists $logo_stems{$stem};
                my $has_local_origin = $disk_editables_by_stem{$stem} ? 1 : 0;
                my $has_mates_origin = ($mates_origin_stems{$stem} || $manifest_basenames{$name}) ? 1 : 0;
                if (!$has_local_origin && !$has_mates_origin) {
                    push @findings,
                        "[orphan-graphic] $rel: no local editable source under $CFG{srcs_dir}/$stem/ "
                        . "and no registered $CFG{manifest_path} origin";
                }
                if (!exists $planned_stems{$stem}) {
                    push @findings,
                        "[unplanned-graphic] $rel: stem '$stem' has no row in $CFG{outline_path}";
                }
            }
        }
    }

    # 7. Scan manus/main*.tex, manus/fronts/*.tex, manus/chaps/*.tex, manus/backs/*.tex
    my @scan_tex;
    for my $main_rel (@{ $CFG{main_tex_files} }) {
        my $main_tex = join_path($root, $main_rel);
        if (path_exists_or_symlink($main_tex)) {
            ensure_regular_file($main_tex, $root);
            push @scan_tex, [ $main_rel, $front_key ];
        }
    }
    my $fronts_dir = join_path($root, $CFG{fronts_dir});
    if (path_exists_or_symlink($fronts_dir)) {
        ensure_dir_inside_root($fronts_dir, $root);
        for my $name (list_dir_sorted($fronts_dir)) {
            next if substr($name, 0, 1) eq '.' || $name !~ /\.tex\z/;
            my $p = join_path($fronts_dir, $name);
            next if path_is_dir($p);
            ensure_regular_file($p, $root);
            push @scan_tex, [ rel_to_root($p, $root), $front_key ];
        }
    }
    for my $dir_key (qw(chaps_dir backs_dir)) {
        my $dir = join_path($root, $CFG{$dir_key});
        if (path_exists_or_symlink($dir)) {
            ensure_dir_inside_root($dir, $root);
            for my $name (list_dir_sorted($dir)) {
                next if substr($name, 0, 1) eq '.' || $name !~ /\.tex\z/;
                my $p = join_path($dir, $name);
                next if path_is_dir($p);
                ensure_regular_file($p, $root);
                my $ik = ($name =~ $CFG{owner_key_re}) ? $1 : undef;
                push @scan_tex, [ rel_to_root($p, $root), $ik ];
            }
        }
    }

    my $figs_pfx  = "$CFG{figs_dir}/";
    my $manus_pfx = "$CFG{manus_prefix}/";
    for my $item (@scan_tex) {
        my ($rel, $includer_key) = @$item;
        my $text = safe_read_text(join_path($root, $rel), $root);
        my ($inputs, $graphics) = extract_tex_commands($text);
        for my $inp (@$inputs) {
            my ($lno, $target) = @$inp;
            my $t = $target;
            $t =~ s{\A[./]+}{};
            next unless index($t, $CFG{figs_rel_prefix}) == 0 || index($t, $figs_pfx) == 0;
            my $norm_fig = (index($t, $manus_pfx) == 0) ? $t : "$manus_pfx$t";
            $norm_fig .= '.tex' unless $norm_fig =~ /\.tex\z/;
            if (!exists $planned_files{$norm_fig}) {
                push @findings,
                    "[unplanned-input] $rel:$lno: \\input{$target} has no row in $CFG{outline_path}";
            }
            my (undef, $tgt_key) = file_stem_and_key($norm_fig);
            if (defined($includer_key) && $includer_key ne '' && defined($tgt_key) && $tgt_key ne ''
                && !owner_key_matches($tgt_key, $includer_key))
            {
                push @findings,
                    "[includer-key-mismatch] $rel:$lno: \\input{$target} has key '$tgt_key', "
                    . "expected includer key '$includer_key'";
            }
        }

        for my $gr (@$graphics) {
            my ($lno, $target) = @$gr;
            my $stem = graphic_target_stem($target);
            if (!exists $planned_stems{$stem}) {
                push @findings,
                    "[unplanned-includegraphics] $rel:$lno: \\includegraphics{$target} has no row in $CFG{outline_path}";
            }
            my $gk = ($stem =~ $CFG{owner_key_re}) ? $1 : undef;
            if (defined($includer_key) && $includer_key ne '' && defined($gk) && $gk ne ''
                && !owner_key_matches($gk, $includer_key))
            {
                push @findings,
                    "[includer-key-mismatch] $rel:$lno: \\includegraphics{$target} has key '$gk', "
                    . "expected includer key '$includer_key'";
            }
        }
    }

    # Deduplicate while keeping deterministic sorted order
    my (%f_seen, %u_seen, %w_seen, %d_seen);
    @findings        = sort grep { !$f_seen{$_}++ } @findings;
    @unchecked_notes = sort grep { !$u_seen{$_}++ } @unchecked_notes;
    @pdf_warnings    = sort grep { !$w_seen{$_}++ } @pdf_warnings;
    @pdf_degraded    = sort grep { !$d_seen{$_}++ } @pdf_degraded;

    print "# Figure Audit\n";
    printf "Summary: %d outline row(s), %d %s/*.tex, %d graphic(s) in %s/, %d finding(s), %d unchecked src line(s)\n",
        scalar(@$figure_rows), scalar(@disk_fig_tex), $CFG{figs_dir},
        scalar(@disk_graphics), $CFG{srcs_dir},
        scalar(@findings), scalar(@unchecked_notes);

    print "\n## Outline rows\n";
    if (!@row_reports) {
        print "(none)\n";
    } else {
        for my $rr (@row_reports) {
            my ($fid, $file_rel, $status, $r_issues) = @$rr;
            my $verdict = @$r_issues ? scalar(@$r_issues) . ' issue(s)' : 'ok';
            printf "- %s: %s (status: %s) -> %s\n", $fid, $file_rel, ($status ne '' ? $status : '?'), $verdict;
        }
    }

    print "\n## Findings\n";
    if (!@findings) {
        print "(none)\n";
    } else {
        for my $item (@findings) {
            print "- $item\n";
        }
    }

    if (@pdf_warnings) {
        print "\n## Warnings\n";
        for my $item (@pdf_warnings) {
            print "- WARN: $item\n";
        }
    }

    if (@pdf_degraded) {
        print "\n## Degraded checks\n";
        for my $item (@pdf_degraded) {
            print "- DEGRADED: $item\n";
        }
    }

    if (@unchecked_notes) {
        print "\n## Unchecked src entries (no sha256 recorded)\n";
        for my $item (@unchecked_notes) {
            print "- $item\n";
        }
    }

    return @findings ? 2 : 0;
}

sub print_usage {
    my ($fh) = @_;
    print {$fh} "usage: $CFG{prog_name} [-h] [--root DIR] [--no-pdf-check]\n\n"
        . "Read-only audit of $CFG{outline_path} Figures against $CFG{figs_dir}/, $CFG{srcs_dir}/,\n"
        . "$CFG{manifest_path}, manuscript includes, and PDF print/stray checks.\n\n"
        . "options:\n"
        . "  --root DIR      thesis root directory (default: current working directory)\n"
        . "  --no-pdf-check  skip sibling fig_check.pl PDF print-quality and strays checks\n"
        . "  -h, --help      show this help message and exit\n";
}

sub main {
    my @argv = map { dec_utf8($_) } @_;
    my $help         = 0;
    my $no_pdf_check = 0;
    my $root_arg;
    my $ok = GetOptionsFromArray(
        \@argv,
        'root=s'       => \$root_arg,
        'no-pdf-check' => \$no_pdf_check,
        'h|help'       => \$help,
    );
    if (!$ok) {
        print_usage(\*STDERR);
        return 2;
    }
    if ($help) {
        print_usage(\*STDOUT);
        return 0;
    }
    if (@argv) {
        print STDERR "$CFG{prog_name}: error: unrecognized arguments: " . join(' ', @argv) . "\n";
        return 2;
    }

    my $target_dir = defined($root_arg) ? $root_arg : dec_utf8(getcwd());
    my $root_raw   = realpath(fs_path($target_dir));
    if (!defined $root_raw) {
        print STDERR "error: cannot resolve root directory '$target_dir': $!\n";
        return 1;
    }
    my $root = dec_utf8($root_raw);
    if (!path_is_dir(join_path($root, $CFG{root_marker_dir}))) {
        print STDERR "error: run from the $CFG{root_label} ($CFG{root_marker_dir}/ absent)\n";
        return 1;
    }

    my $rc;
    my $ok_run = eval {
        $rc = run_audit($root, no_pdf_check => $no_pdf_check);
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
