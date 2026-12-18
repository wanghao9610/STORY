#!/usr/bin/env perl
# Zero-Python core Perl 5 rendering, preview, contact-sheet, and layout-measure
# toolchain for STORY figures and tables.
#
# Core Perl 5 + standard CLI tools (Chrome/Chromium, Poppler pdfinfo/pdftoppm/
# pdftotext, LaTeX latexmk/pdflatex/xelatex/lualatex, optional montage fallback).
# Zero Python, zero jq, zero CPAN.
#
# Subcommands:
#   html    <src.html> [out.pdf] [--fonts DIR ...] [--scale 3] [--no-png] [--render-yml PATH]
#   table   <src.tex> <out.pdf> --width <pt> [--main manus/main.tex] [--scale 3] [--no-png]
#   onpage  <asset> <out.png> --label <lbl> [--main manus/main.tex] [--chapter PATH] [--width <pt>] [--caption FILE] [--end TEXT] [--dpi 144]
#   grid    <out.png> LABEL=IMG ... [--per-row 2] [--width 1500]
#   pages   <doc.pdf> <out.png> [--pages 1 2 ...] [--range 1-8] [--per-row 4] [--dpi 110] [--width PX]
#   measure [--main manus/main.tex] [--template DIR]
#
# Exit codes: 0 = success, 1 = error.

use strict;
use warnings;
use utf8;

use Cwd qw(getcwd realpath);
use Digest::SHA ();
use Encode qw(decode encode find_encoding FB_DEFAULT);
use Fcntl qw(S_ISREG O_RDONLY O_NONBLOCK);
use File::Basename qw(basename dirname);
use File::Copy qw(copy);
use File::Find qw(find);
use File::Path qw(make_path remove_tree);
use File::Spec ();
use File::Temp qw(tempdir);
use Getopt::Long qw(GetOptionsFromArray :config no_ignore_case permute);
use IPC::Open3 qw(open3);
use POSIX qw(strftime);
use Symbol qw(gensym);

binmode(STDOUT, ':encoding(UTF-8)');
binmode(STDERR, ':encoding(UTF-8)');

# ==============================================================================
# Repo-specific configuration constants (STORY)
# ==============================================================================
my %CFG = (
    prog_name          => 'fig_render.pl',
    default_main       => 'manus/main.tex',
    main_env_key       => 'STORY_MAIN',
    measure_tag        => 'STORY_MEASURE',
    default_scale      => 3.0,
    default_onpage_dpi => 144,
    default_pages_dpi  => 110,
    default_grid_cols  => 2,
    default_pages_cols => 4,
    default_grid_width => 1500,
    chrome_timeout_s   => 90,
    latex_timeout_s    => 180,
    poppler_timeout_s  => 60,
);

my $HAS_MACROMAN = find_encoding('MacRoman') ? 1 : 0;

my @CLEANUP_FILES;
my @CLEANUP_DIRS;

END {
    for my $f (@CLEANUP_FILES) {
        unlink fs_path($f) if defined($f) && -e fs_path($f);
    }
    for my $d (@CLEANUP_DIRS) {
        if (defined($d) && -d fs_path($d)) {
            remove_tree(fs_path($d), { error => \my $err });
        }
    }
}

# ==============================================================================
# Low-level path, I/O, URI, and subprocess helpers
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

sub abs_path_existing {
    my ($path) = @_;
    my $rp = realpath(fs_path($path));
    die "cannot resolve path '$path': $!\n" unless defined $rp;
    return dec_utf8($rp);
}

sub abs_path_maybe_new {
    my ($path) = @_;
    my $abs = File::Spec->file_name_is_absolute($path)
        ? $path
        : join_path(dec_utf8(getcwd()), $path);
    my $dir  = dirname($abs);
    my $base = basename($abs);
    if (-d fs_path($dir)) {
        my $rdir = realpath(fs_path($dir));
        return join_path(dec_utf8($rdir), $base) if defined $rdir;
    }
    return $abs;
}

sub ensure_regular_file {
    my ($path) = @_;
    my $fs  = fs_path($path);
    my @lst = lstat($fs);
    die "missing file: $path\n" unless @lst;
    my @st = stat($fs);
    die "cannot stat file: $path ($!)\n" unless @st;
    die "not a regular file: $path\n" unless S_ISREG($st[2]);
    return abs_path_existing($path);
}

sub safe_read_bytes {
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
    return $buf;
}

sub safe_read_text {
    my ($path) = @_;
    return decode('UTF-8', safe_read_bytes($path), FB_DEFAULT);
}

sub write_bytes {
    my ($path, $bytes) = @_;
    my $dir = dirname($path);
    make_path(fs_path($dir)) unless -d fs_path($dir);
    open my $fh, '>:raw', fs_path($path) or die "cannot write $path: $!\n";
    print {$fh} $bytes;
    close $fh or die "cannot close $path: $!\n";
    return $path;
}

sub write_text {
    my ($path, $text) = @_;
    return write_bytes($path, encode('UTF-8', $text));
}

sub sha256_file {
    my ($path) = @_;
    my $sha = Digest::SHA->new(256);
    $sha->add(safe_read_bytes($path));
    return $sha->hexdigest;
}

sub path_to_file_uri {
    my ($abs_path) = @_;
    my $bytes = encode('UTF-8', $abs_path);
    $bytes =~ s/([^A-Za-z0-9._~\/:-])/sprintf('%%%02X', ord($1))/ge;
    $bytes = '/' . $bytes unless substr($bytes, 0, 1) eq '/';
    return 'file://' . $bytes;
}

sub html_escape {
    my ($s) = @_;
    $s = '' unless defined $s;
    $s =~ s/&/&amp;/g;
    $s =~ s/</&lt;/g;
    $s =~ s/>/&gt;/g;
    $s =~ s/"/&quot;/g;
    $s =~ s/'/&#39;/g;
    return $s;
}

sub css_escape_string {
    my ($s) = @_;
    $s = '' unless defined $s;
    $s =~ s/\\/\\\\/g;
    $s =~ s/"/\\"/g;
    $s =~ s/\r|\n/ /g;
    return $s;
}

sub find_in_path {
    my ($cmd) = @_;
    return undef if !defined($cmd) || $cmd eq '';
    if (index($cmd, '/') >= 0) {
        my $fs = fs_path($cmd);
        return (-f $fs && -x $fs) ? $cmd : undef;
    }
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
    my $timeout = $opts{timeout} // 60;
    my $orig_cwd;
    if (defined $opts{cwd}) {
        $orig_cwd = getcwd();
        chdir(fs_path($opts{cwd})) or die "cannot chdir to $opts{cwd}: $!\n";
    }
    local %ENV = %ENV;
    if (defined $opts{env}) {
        for my $k (keys %{ $opts{env} }) {
            if (defined $opts{env}{$k}) {
                $ENV{$k} = $opts{env}{$k};
            } else {
                delete $ENV{$k};
            }
        }
    }
    my ($in, $out);
    my $err    = gensym();
    my @fs_cmd = map { fs_path($_) } @$cmd;
    my $pid    = eval { open3($in, $out, $err, @fs_cmd) };
    my $open_err = $@;
    if (defined $orig_cwd) {
        chdir($orig_cwd);
    }
    die $open_err if $open_err;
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

# ==============================================================================
# Thesis root & .env discovery
# ==============================================================================
sub find_thesis_root {
    my ($hint) = @_;
    my @starts;
    if (defined($hint) && $hint ne '') {
        my $abs = abs_path_maybe_new($hint);
        push @starts, (-d fs_path($abs) ? $abs : dirname($abs));
    }
    push @starts, dec_utf8(getcwd());

    for my $s (@starts) {
        my $cur = $s;
        for (1 .. 12) {
            last unless defined($cur) && $cur ne '';
            if (-d fs_path(join_path($cur, 'manus'))) {
                return abs_path_existing($cur);
            }
            my $parent = dirname($cur);
            last if $parent eq $cur;
            $cur = $parent;
        }
    }
    return undef;
}

sub read_dotenv_file {
    my ($env_file) = @_;
    my %vals;
    return \%vals unless defined($env_file) && -f fs_path($env_file) && -r fs_path($env_file);
    my $text = eval { safe_read_text($env_file) };
    return \%vals unless defined $text;
    my @lines = split /\r?\n/, $text;
    my $lno   = 0;
    for my $raw (@lines) {
        $lno++;
        my $line = $raw;
        $line =~ s/\A\x{FEFF}// if $lno == 1;
        $line = trim($line);
        next if $line eq '' || substr($line, 0, 1) eq '#';
        $line =~ s/\Aexport\s+//;
        next unless $line =~ /\A([A-Za-z_][A-Za-z0-9_]*)=(.*)\z/;
        my ($key, $val) = ($1, $2);
        $val =~ s/\A\s+//;
        if ($val =~ /\A"(.*)"\s*(?:#.*)?\z/) {
            my $inner = $1;
            $inner =~ s/\\(["\\])/$1/g;
            $val = $inner;
        } elsif ($val =~ /\A'([^']*)'\s*(?:#.*)?\z/) {
            $val = $1;
        } else {
            $val =~ s/\A#.*\z//;
            $val =~ s/\s+#.*\z//;
            $val = trim($val);
        }
        $vals{$key} = $val;
    }
    return \%vals;
}

sub load_dotenv {
    my ($root) = @_;
    my @candidates;
    push @candidates, join_path($root, '.env') if defined $root;
    push @candidates, join_path(dec_utf8(getcwd()), '.env');
    for my $c (@candidates) {
        if (-f fs_path($c) && -r fs_path($c)) {
            return (read_dotenv_file($c), dirname(abs_path_existing($c)));
        }
    }
    return ({}, undef);
}

# ==============================================================================
# Pure-Perl OpenType / TrueType SFNT metadata parser (name + OS/2 + post)
# ==============================================================================
sub parse_sfnt_font {
    my ($path) = @_;
    my $buf = eval { safe_read_bytes($path) };
    return undef if !defined($buf) || length($buf) < 12;

    my $sig = substr($buf, 0, 4);
    return undef unless $sig eq "\x00\x01\x00\x00" || $sig eq 'OTTO' || $sig eq 'true' || $sig eq 'typ1';

    my $num_tables = unpack('n', substr($buf, 4, 2));
    return undef if $num_tables == 0 || 12 + 16 * $num_tables > length($buf);

    my %tables;
    for my $i (0 .. $num_tables - 1) {
        my ($tag, undef, $off, $len) = unpack('a4 N N N', substr($buf, 12 + 16 * $i, 16));
        next if $off + $len > length($buf);
        $tables{$tag} = [ $off, $len ];
    }
    return undef unless exists $tables{'name'};

    # 1. Parse 'name' table for ID 16 (Preferred Family) fallback ID 1 (Family)
    my ($n_off, $n_len) = @{ $tables{'name'} };
    return undef if $n_len < 6;
    my (undef, $count, $str_off) = unpack('n n n', substr($buf, $n_off, 6));

    my (%best_val, %best_prio);
    for my $j (0 .. $count - 1) {
        last if 6 + 12 * ($j + 1) > $n_len;
        my ($plat, $enc, $lang, $nid, $slen, $soff) =
            unpack('n n n n n n', substr($buf, $n_off + 6 + 12 * $j, 12));
        next unless $nid == 16 || $nid == 1;
        my $abs_s = $n_off + $str_off + $soff;
        next if $slen == 0 || $abs_s + $slen > length($buf);
        my $raw = substr($buf, $abs_s, $slen);

        my ($decoded, $prio);
        if ($plat == 3 && ($enc == 1 || $enc == 10)) {
            $decoded = decode('UTF-16BE', $raw, FB_DEFAULT);
            $prio    = ($lang == 0x0409) ? 100 : 80;
        } elsif ($plat == 0) {
            $decoded = decode('UTF-16BE', $raw, FB_DEFAULT);
            $prio    = 90;
        } elsif ($plat == 1 && $enc == 0) {
            $decoded = decode($HAS_MACROMAN ? 'MacRoman' : 'iso-8859-1', $raw, FB_DEFAULT);
            $prio    = ($lang == 0) ? 70 : 50;
        } elsif ($plat == 3) {
            $decoded = decode('UTF-16BE', $raw, FB_DEFAULT);
            $prio    = 40;
        } else {
            next;
        }
        $decoded =~ s/\x00//g;
        $decoded = trim($decoded);
        next if $decoded eq '';
        if (!defined($best_prio{$nid}) || $prio > $best_prio{$nid}) {
            $best_prio{$nid} = $prio;
            $best_val{$nid}  = $decoded;
        }
    }

    my $family = defined($best_val{16}) ? $best_val{16} : $best_val{1};
    return undef if !defined($family) || $family eq '';

    # 2. Parse 'OS/2' table: usWeightClass (offset 4) and fsSelection bit 0 (offset 62)
    my $weight    = 400;
    my $is_italic = 0;
    if (exists $tables{'OS/2'}) {
        my ($o_off, $o_len) = @{ $tables{'OS/2'} };
        if ($o_len >= 6) {
            my $w = unpack('n', substr($buf, $o_off + 4, 2));
            $weight = $w if $w >= 1 && $w <= 1000;
        }
        if ($o_len >= 64) {
            my $fs_sel = unpack('n', substr($buf, $o_off + 62, 2));
            $is_italic = 1 if ($fs_sel & 1);
        }
    }

    # 3. Parse 'post' table: italicAngle Fixed 16.16 (offset 4)
    if (exists $tables{'post'}) {
        my ($p_off, $p_len) = @{ $tables{'post'} };
        if ($p_len >= 8) {
            my $angle = unpack('N', substr($buf, $p_off + 4, 4));
            $is_italic = 1 if $angle != 0;
        }
    }

    return {
        family => $family,
        weight => $weight,
        style  => ($is_italic ? 'italic' : 'normal'),
        path   => abs_path_existing($path),
    };
}

sub build_font_face_css {
    my (@dirs) = @_;
    my %rules;
    my %families;

    for my $dir (@dirs) {
        next if !defined($dir) || $dir eq '' || !-d fs_path($dir);
        my @font_files;
        find(
            {
                wanted => sub {
                    my $p = dec_utf8($File::Find::name);
                    return unless -f fs_path($p);
                    return unless $p =~ /\.(?:ttf|otf)\z/i;
                    push @font_files, $p;
                },
                no_chdir => 1,
            },
            fs_path($dir)
        );
        for my $ff (sort @font_files) {
            my $info = parse_sfnt_font($ff);
            next unless defined $info;
            my $key = join("\0", $info->{family}, $info->{weight}, $info->{style});
            my $esc_fam = css_escape_string($info->{family});
            my $uri     = path_to_file_uri($info->{path});
            $rules{$key} = sprintf(
                '@font-face{font-family:"%s";font-weight:%d;font-style:%s;src:url("%s")}',
                $esc_fam, $info->{weight}, $info->{style}, $uri
            );
            $families{ $info->{family} } = 1;
        }
    }

    return ('', []) unless %rules;
    my $css = '<style>' . join('', map { $rules{$_} } sort keys %rules) . '</style>';
    return ($css, [ sort keys %families ]);
}

# ==============================================================================
# Chrome/Chromium discovery & headless PDF printing
# ==============================================================================
sub find_chrome {
    my ($dotenv) = @_;

    if (defined $ENV{CHROME} && trim($ENV{CHROME}) ne '') {
        my $cand = trim($ENV{CHROME});
        return undef if lc($cand) eq 'none';
        my $found = find_in_path($cand);
        return $found if defined $found;
        die "CHROME='$cand' is not executable. Set CHROME to a valid Chrome/Chromium binary.\n";
    }

    if (defined $dotenv && defined $dotenv->{CHROME} && trim($dotenv->{CHROME}) ne '') {
        my $cand = trim($dotenv->{CHROME});
        if (lc($cand) ne 'none') {
            my $found = find_in_path($cand);
            return $found if defined $found;
        }
    }

    for my $name (qw(google-chrome google-chrome-stable chromium chromium-browser chrome microsoft-edge)) {
        my $found = find_in_path($name);
        return $found if defined $found;
    }

    if (!$ENV{FIG_RENDER_NO_DEFAULT_CHROME}) {
        for my $abs (
            '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
            '/Applications/Chromium.app/Contents/MacOS/Chromium',
            '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
            '/mnt/c/Program Files/Google/Chrome/Application/chrome.exe',
            '/mnt/c/Program Files (x86)/Google/Chrome/Application/chrome.exe',
        ) {
            return $abs if -f fs_path($abs) && -x fs_path($abs);
        }
    }

    return undef;
}

sub run_chrome_pdf {
    my ($chrome_bin, $html_abs, $pdf_abs) = @_;
    die "No Chrome or Chromium found. Install Chrome/Chromium, or set CHROME in environment or .env.\n"
        unless defined $chrome_bin;

    my $pdf_dir = dirname($pdf_abs);
    make_path(fs_path($pdf_dir)) unless -d fs_path($pdf_dir);

    my @root_flag = ($> == 0) ? ('--no-sandbox') : ();
    my $uri       = path_to_file_uri($html_abs);
    my $last_err  = '';

    for my $attempt (1 .. 3) {
        my $profile = tempdir('story-chrome-XXXXXX', TMPDIR => 1, CLEANUP => 1);
        my $start   = time();
        my @cmd = (
            $chrome_bin,
            @root_flag,
            '--headless',
            '--disable-gpu',
            '--allow-file-access-from-files',
            '--hide-scrollbars',
            "--user-data-dir=$profile",
            '--no-first-run',
            '--no-default-browser-check',
            '--no-pdf-header-footer',
            '--virtual-time-budget=8000',
            '--run-all-compositor-stages-before-draw',
            "--print-to-pdf=$pdf_abs",
            $uri,
        );
        my ($rc, $out, $err) = run_cmd(\@cmd, timeout => $CFG{chrome_timeout_s});
        my @st = stat(fs_path($pdf_abs));
        if ($rc == 0 && @st && $st[7] > 0) {
            return 1;
        }
        if (@st && $st[7] > 0 && $st[9] >= $start) {
            return 1;
        }
        $last_err = trim($err || $out || "exit $rc");
        select(undef, undef, undef, 1.5) if $attempt < 3;
    }

    die "headless Chrome failed to print '$pdf_abs' after 3 attempts: $last_err\n";
}

sub pdfinfo_dims {
    my ($pdf_abs) = @_;
    my $pdfinfo = find_in_path('pdfinfo');
    return undef unless defined $pdfinfo;
    my ($rc, $out) = run_cmd([ $pdfinfo, $pdf_abs ], timeout => $CFG{poppler_timeout_s}, env => { LC_ALL => 'C' });
    return undef if $rc != 0;
    my %info;
    $info{pages} = int($1) if $out =~ /^Pages:\s*(\d+)\s*$/m;
    my $rot = ($out =~ /^Page rot:\s*(-?\d+)\s*$/m) ? ((int($1) % 360) + 360) % 360 : 0;
    if ($out =~ /^Page size:\s*([0-9.]+)\s*x\s*([0-9.]+)\s*pts/m) {
        my ($w, $h) = ($1 + 0.0, $2 + 0.0);
        ($w, $h) = ($h, $w) if $rot == 90 || $rot == 270;
        $info{width_pt}  = $w;
        $info{height_pt} = $h;
    }
    return \%info;
}

sub render_pdf_page_png {
    my ($pdf_abs, $out_png, $dpi, $page_num) = @_;
    $page_num //= 1;
    my $pdftoppm = find_in_path('pdftoppm');
    if (!defined $pdftoppm) {
        return (0, 'pdftoppm not installed — skipped PNG rasterization');
    }
    my $png_abs = abs_path_maybe_new($out_png);
    my $png_dir = dirname($png_abs);
    make_path(fs_path($png_dir)) unless -d fs_path($png_dir);
    (my $prefix = $png_abs) =~ s/\.png\z//i;

    my ($rc, $out, $err) = run_cmd(
        [ $pdftoppm, '-png', '-r', "$dpi", '-f', "$page_num", '-l', "$page_num", '-singlefile', $pdf_abs, $prefix ],
        timeout => $CFG{poppler_timeout_s},
    );
    if ($rc != 0) {
        die "pdftoppm failed (exit $rc): " . trim($err || $out) . "\n";
    }
    my $produced = "$prefix.png";
    if ($produced ne $png_abs && -f fs_path($produced)) {
        copy(fs_path($produced), fs_path($png_abs)) or die "cannot copy $produced -> $png_abs: $!\n";
        unlink fs_path($produced);
    }
    die "pdftoppm did not produce $png_abs\n" unless -f fs_path($png_abs);
    return (1, $png_abs);
}

# ==============================================================================
# LaTeX helpers: engine detection, tree copying, balanced TeX stripping
# ==============================================================================
sub detect_magic_engine {
    my ($tex_path) = @_;
    my $text  = safe_read_text($tex_path);
    my @lines = split /\r?\n/, $text;
    my $lim   = @lines < 20 ? $#lines : 19;
    for my $i (0 .. $lim) {
        my $line = $lines[$i];
        $line =~ s/\A\x{FEFF}// if $i == 0;
        $line =~ s/\r\z//;
        if (lc($line) =~ /\A\s*%\s*!tex\s+(?:ts-)?program\s*=\s*(pdflatex|xelatex|lualatex)\s*\z/) {
            return $1;
        }
    }
    return undef;
}

sub resolve_main_and_engine {
    my ($root, $main_opt, $dotenv, $extra_tex_text) = @_;
    my $main_explicit = defined($main_opt) && $main_opt ne '' ? 1 : 0;

    my $default_main = $ENV{ $CFG{main_env_key} } // $dotenv->{ $CFG{main_env_key} } // $CFG{default_main};
    my $default_abs  = File::Spec->file_name_is_absolute($default_main)
        ? $default_main
        : (defined($root) ? join_path($root, $default_main) : abs_path_maybe_new($default_main));

    my $main_raw = $main_explicit ? $main_opt : $default_abs;
    my $main_abs = File::Spec->file_name_is_absolute($main_raw)
        ? $main_raw
        : (-f fs_path($main_raw) ? abs_path_existing($main_raw)
           : (defined($root) ? join_path($root, $main_raw) : abs_path_maybe_new($main_raw)));
    $main_abs = ensure_regular_file($main_abs);

    my $is_default = (-f fs_path($default_abs) && abs_path_existing($default_abs) eq $main_abs) ? 1 : 0;

    my $env_eng    = trim($ENV{LATEX_ENGINE} // '');
    my $dotenv_eng = trim($dotenv->{LATEX_ENGINE} // '');
    my $magic_eng  = detect_magic_engine($main_abs) // '';

    my $engine;
    if ($env_eng ne '') {
        $engine = $env_eng;
    } elsif ($main_explicit && !$is_default) {
        $engine = ($magic_eng ne '') ? $magic_eng : $dotenv_eng;
    } else {
        $engine = ($dotenv_eng ne '') ? $dotenv_eng : $magic_eng;
    }

    if (!defined($engine) || $engine eq '') {
        # Auto-select xelatex for STORY Chinese/CJK mains or CJK table content.
        my $main_text = safe_read_text($main_abs);
        if (basename($main_abs) =~ /-zh\.tex\z/i
            || $main_text =~ /\\documentclass\s*\[[^\]]*\b(?:zh|chinese|cjk)\b/i
            || $main_text =~ /\\(?:documentclass|RequirePackage|usepackage)\b[^%\n]*\bctex/i
            || (defined($extra_tex_text) && $extra_tex_text =~ /\p{Han}/))
        {
            $engine = 'xelatex';
        } else {
            $engine = 'pdflatex';
        }
    }
    $engine = lc(trim($engine));
    die "Unsupported LATEX_ENGINE '$engine' (expected pdflatex, xelatex, or lualatex)\n"
        unless $engine eq 'pdflatex' || $engine eq 'xelatex' || $engine eq 'lualatex';

    my %flag_map = (pdflatex => '-pdf', xelatex => '-xelatex', lualatex => '-lualatex');
    return ($main_abs, $engine, $flag_map{$engine});
}

sub copy_tree_filtered {
    my ($src_dir, $dst_dir) = @_;
    $src_dir = abs_path_existing($src_dir);
    make_path(fs_path($dst_dir));

    my %skip_dir  = map { $_ => 1 } ('.git', 'wkdrs', '.build', '__pycache__');
    my $skip_ext_re = qr/\.(?:aux|log|fls|fdb_latexmk|synctex\.gz|toc|lof|lot|out|bbl|blg|bcf|run\.xml|nav|snm|vrb)\z/i;

    my @stack = ('');
    while (@stack) {
        my $rel = shift @stack;
        my $cur_src = ($rel eq '') ? $src_dir : join_path($src_dir, $rel);
        my $cur_dst = ($rel eq '') ? $dst_dir : join_path($dst_dir, $rel);
        make_path(fs_path($cur_dst)) unless -d fs_path($cur_dst);

        opendir(my $dh, fs_path($cur_src)) or die "cannot open directory $cur_src: $!\n";
        my @entries = sort grep { $_ ne '.' && $_ ne '..' } map { dec_utf8($_) } readdir($dh);
        closedir($dh);

        for my $name (@entries) {
            my $sp = join_path($cur_src, $name);
            my $dp = join_path($cur_dst, $name);
            my $next_rel = ($rel eq '') ? $name : "$rel/$name";
            if (-d fs_path($sp)) {
                next if $skip_dir{$name};
                push @stack, $next_rel;
            } elsif (-f fs_path($sp)) {
                next if $name =~ $skip_ext_re;
                copy(fs_path($sp), fs_path($dp)) or die "copy $sp -> $dp failed: $!\n";
            }
        }
    }
}

sub copy_manus_and_degree {
    my ($root, $main_abs, $tmp_root) = @_;
    my $manus_src = (defined($root) && -d fs_path(join_path($root, 'manus')))
        ? join_path($root, 'manus')
        : dirname($main_abs);
    my $manus_dst = join_path($tmp_root, 'manus');
    copy_tree_filtered($manus_src, $manus_dst);

    # Copy sibling degree/ so \input{../degree/profile} resolves identically in STORY.
    if (defined($root) && -d fs_path(join_path($root, 'degree'))) {
        copy_tree_filtered(join_path($root, 'degree'), join_path($tmp_root, 'degree'));
    } else {
        my $parent_degree = join_path(dirname($manus_src), 'degree');
        if (-d fs_path($parent_degree)) {
            copy_tree_filtered($parent_degree, join_path($tmp_root, 'degree'));
        }
    }

    # If main_abs lives outside manus/ (e.g. a template or defense deck), copy its file into $manus_dst too.
    my $main_rel_in_manus;
    my $manus_src_abs = abs_path_existing($manus_src);
    if (index($main_abs, "$manus_src_abs/") == 0) {
        $main_rel_in_manus = substr($main_abs, length($manus_src_abs) + 1);
    } else {
        $main_rel_in_manus = basename($main_abs);
        copy(fs_path($main_abs), fs_path(join_path($manus_dst, $main_rel_in_manus)))
            or die "copy $main_abs failed: $!\n";
    }
    return ($manus_dst, $main_rel_in_manus);
}

sub run_latex_build {
    my ($work_dir, $tex_name, $engine, $engine_flag, $extra_texinputs) = @_;
    my $texinputs = ".:$work_dir/stys//:" . (defined($extra_texinputs) && $extra_texinputs ne '' ? "$extra_texinputs:" : '')
        . ($ENV{TEXINPUTS} // '') . ':';
    my $bstinputs = ".:$work_dir/stys//:" . ($ENV{BSTINPUTS} // '') . ':';
    my %env = (TEXINPUTS => $texinputs, BSTINPUTS => $bstinputs);

    my $latexmk = find_in_path('latexmk');
    if (defined $latexmk) {
        return run_cmd(
            [ $latexmk, $engine_flag, '-interaction=nonstopmode', $tex_name ],
            cwd     => $work_dir,
            env     => \%env,
            timeout => $CFG{latex_timeout_s},
        );
    }
    my $eng_bin = find_in_path($engine);
    die "Neither latexmk nor $engine found on PATH. Install TeX Live or MacTeX.\n" unless defined $eng_bin;
    return run_cmd(
        [ $eng_bin, '-interaction=nonstopmode', $tex_name ],
        cwd     => $work_dir,
        env     => \%env,
        timeout => $CFG{latex_timeout_s},
    );
}

sub strip_balanced_cmd {
    my ($text, $cmd_name) = @_;
    my @ch = split //, $text;
    my $n  = scalar @ch;
    my $out = '';
    my $i = 0;
    my $cmd_len = length($cmd_name);

    while ($i < $n) {
        if ($ch[$i] eq '\\' && $i + 1 + $cmd_len <= $n
            && join('', @ch[$i + 1 .. $i + $cmd_len]) eq $cmd_name
            && ($i + 1 + $cmd_len == $n || $ch[$i + 1 + $cmd_len] !~ /[A-Za-z]/))
        {
            my $p = $i + 1 + $cmd_len;
            $p++ if $p < $n && $ch[$p] eq '*';
            while ($p < $n && $ch[$p] =~ /\s/) { $p++; }
            # Optional [...] argument
            if ($p < $n && $ch[$p] eq '[') {
                my ($d, $bd) = (0, 0);
                while ($p < $n) {
                    if ($ch[$p] eq '\\' && $p + 1 < $n) { $p += 2; next; }
                    if ($ch[$p] eq '{') { $bd++; }
                    elsif ($ch[$p] eq '}' && $bd > 0) { $bd--; }
                    elsif ($bd == 0) {
                        if ($ch[$p] eq '[') { $d++; }
                        elsif ($ch[$p] eq ']') { $d--; $p++; last if $d == 0; next; }
                    }
                    $p++;
                }
                while ($p < $n && $ch[$p] =~ /\s/) { $p++; }
            }
            # Required {...} argument
            if ($p < $n && $ch[$p] eq '{') {
                my $d = 0;
                while ($p < $n) {
                    if ($ch[$p] eq '\\' && $p + 1 < $n) { $p += 2; next; }
                    if ($ch[$p] eq '{') { $d++; }
                    elsif ($ch[$p] eq '}') { $d--; $p++; last if $d == 0; next; }
                    $p++;
                }
                $i = $p;
                next;
            }
        }
        $out .= $ch[$i];
        $i++;
    }
    return $out;
}

sub unwrap_table_source {
    my ($raw) = @_;
    my $body = $raw;
    if ($body =~ /\\begin\s*\{table\*?\}/) {
        $body =~ s/\\begin\s*\{table\*?\}(?:\s*\[[^\]]*\])?//g;
        $body =~ s/\\end\s*\{table\*?\}//g;
        $body = strip_balanced_cmd($body, 'caption');
        $body = strip_balanced_cmd($body, 'label');
    }
    return trim($body);
}

sub split_at_begin_document {
    my ($tex_text) = @_;
    my @lines = split /\n/, $tex_text, -1;
    for my $i (0 .. $#lines) {
        my $line = $lines[$i];
        (my $code = $line) =~ s/(?:(?<!\\)(?:\\\\)*)%.*\z//;
        if ($code =~ /\A(.*?)(\\begin\s*\{document\})/) {
            my $pre_in_line = $1;
            my $before = ($i > 0 ? join("\n", @lines[0 .. $i - 1]) . "\n" : '') . $pre_in_line;
            my $after  = substr($line, length($pre_in_line))
                . ($i < $#lines ? "\n" . join("\n", @lines[$i + 1 .. $#lines]) : '');
            return ($before, $after);
        }
    }
    die "could not locate uncommented \\begin{document} in main TeX file\n";
}

sub extract_preamble {
    my ($tex_text) = @_;
    my ($preamble) = split_at_begin_document($tex_text);
    return $preamble;
}

# ==============================================================================
# Pure-Perl image dimension readers (PNG IHDR & JPEG SOF)
# ==============================================================================
sub image_dimensions {
    my ($path) = @_;
    my $bytes = eval { safe_read_bytes($path) };
    return (800, 600) if !defined($bytes) || length($bytes) < 24;

    # PNG: 8-byte signature + 4-byte length + "IHDR" + 4-byte W + 4-byte H
    if (substr($bytes, 0, 8) eq "\x89PNG\r\n\x1a\n" && substr($bytes, 12, 4) eq 'IHDR') {
        my ($w, $h) = unpack('N N', substr($bytes, 16, 8));
        return ($w, $h) if $w > 0 && $h > 0;
    }

    # JPEG: walk markers until SOF0..SOF3/SOF5..SOF7/SOF9..SOF11/SOF13..SOF15
    if (substr($bytes, 0, 2) eq "\xFF\xD8") {
        my $pos = 2;
        my $len = length($bytes);
        while ($pos + 4 <= $len) {
            last if ord(substr($bytes, $pos, 1)) != 0xFF;
            while ($pos < $len && ord(substr($bytes, $pos, 1)) == 0xFF) { $pos++; }
            last if $pos >= $len;
            my $marker = ord(substr($bytes, $pos, 1));
            $pos++;
            last if $marker == 0xD9 || $marker == 0xDA;
            next if $marker == 0x01 || ($marker >= 0xD0 && $marker <= 0xD7);
            last if $pos + 2 > $len;
            my $seglen = unpack('n', substr($bytes, $pos, 2));
            last if $seglen < 2 || $pos + $seglen > $len;
            if (($marker >= 0xC0 && $marker <= 0xC3)
                || ($marker >= 0xC5 && $marker <= 0xC7)
                || ($marker >= 0xC9 && $marker <= 0xCB)
                || ($marker >= 0xCD && $marker <= 0xCF))
            {
                if ($pos + 7 <= $len) {
                    my ($h, $w) = unpack('n n', substr($bytes, $pos + 3, 4));
                    return ($w, $h) if $w > 0 && $h > 0;
                }
            }
            $pos += $seglen;
        }
    }

    return (800, 600);
}

# ==============================================================================
# Subcommand 1: html
# ==============================================================================
sub cmd_html {
    my (@argv) = @_;
    my ($help, $no_png, $scale, $render_yml) = (0, 0, $CFG{default_scale}, undef);
    my @fonts_dirs;

    my $ok = GetOptionsFromArray(
        \@argv,
        'h|help'       => \$help,
        'fonts=s@'     => \@fonts_dirs,
        'scale=s'      => \$scale,
        'no-png'       => \$no_png,
        'render-yml=s' => \$render_yml,
    );
    if (!$ok || $help) {
        print { $help ? \*STDOUT : \*STDERR }
            "usage: $CFG{prog_name} html <src.html> [out.pdf] [--fonts DIR ...] [--scale 3] [--no-png] [--render-yml PATH]\n";
        return $help ? 0 : 1;
    }
    die "html: missing <src.html> argument\n" unless @argv >= 1;
    die "html: too many positional arguments\n" if @argv > 2;
    die "html: --scale must be positive (got '$scale')\n" unless is_finite_float($scale) && ($scale + 0.0) > 0;
    $scale += 0.0;

    my $src_abs = ensure_regular_file($argv[0]);
    my $out_pdf;
    if (defined $argv[1]) {
        $out_pdf = abs_path_maybe_new($argv[1]);
    } else {
        ($out_pdf = $src_abs) =~ s/\.html?\z/.pdf/i;
        $out_pdf .= '.pdf' unless $out_pdf =~ /\.pdf\z/i;
    }

    my $root = find_thesis_root($src_abs);
    my ($dotenv, $env_dir) = load_dotenv($root);

    # Gather font directories (increasing precedence: .env/env -> sibling figure dir -> --fonts)
    my @scan_font_dirs;
    my $env_fonts = trim($ENV{FIG_FONTS_DIR} // $dotenv->{FIG_FONTS_DIR} // '');
    if ($env_fonts ne '') {
        my $fdir = File::Spec->file_name_is_absolute($env_fonts)
            ? $env_fonts
            : join_path($env_dir // dec_utf8(getcwd()), $env_fonts);
        push @scan_font_dirs, $fdir if -d fs_path($fdir);
    }

    my $src_dir  = dirname($src_abs);
    my $src_base = basename($src_abs);
    (my $src_stem = $src_base) =~ s/\.[^.]+\z//;
    if (basename($src_dir) eq 'srcs') {
        my $sib_dir = join_path($src_dir, $src_stem);
        push @scan_font_dirs, $sib_dir if -d fs_path($sib_dir);
    } else {
        push @scan_font_dirs, $src_dir;
    }

    for my $fd (@fonts_dirs) {
        die "html: --fonts directory not found: $fd\n" unless -d fs_path($fd);
        push @scan_font_dirs, abs_path_existing($fd);
    }

    my ($font_css, $families) = build_font_face_css(@scan_font_dirs);
    my $html_text = safe_read_text($src_abs);
    if ($font_css ne '') {
        if ($html_text =~ s/(<head\b[^>]*>)/$1$font_css/i) {
            # injected after <head>
        } else {
            $html_text = $font_css . $html_text;
        }
    }

    # Write temporary sibling HTML so relative <img> paths resolve identically.
    my $tmp_html = join_path($src_dir, ".tmp.${src_stem}.$$.html");
    push @CLEANUP_FILES, $tmp_html;
    write_text($tmp_html, $html_text);

    my $chrome_bin = find_chrome($dotenv);
    my $ok_print = eval {
        run_chrome_pdf($chrome_bin, $tmp_html, $out_pdf);
        1;
    };
    my $print_err = $@;
    unlink fs_path($tmp_html);
    die $print_err unless $ok_print;

    my $info = pdfinfo_dims($out_pdf);
    my $png_note = '';
    if (!$no_png) {
        (my $out_png = $out_pdf) =~ s/\.pdf\z/.png/i;
        $out_png .= '.png' unless $out_png =~ /\.png\z/i;
        my $dpi = int(72.0 * $scale + 0.5);
        my ($ok_png, $png_res) = render_pdf_page_png($out_pdf, $out_png, $dpi, 1);
        $png_note = $ok_png ? " | png: $png_res (${dpi} dpi)" : " | note: $png_res";
    }

    if (defined $render_yml && $render_yml ne '') {
        my $yml_abs = abs_path_maybe_new($render_yml);
        my $yml_dir = dirname($yml_abs);
        make_path(fs_path($yml_dir)) unless -d fs_path($yml_dir);
        my $rel_src = File::Spec->abs2rel($src_abs, abs_path_existing($yml_dir));
        my $rel_out = File::Spec->abs2rel(abs_path_existing($out_pdf), abs_path_existing($yml_dir));
        my $src_sha = sha256_file($src_abs);
        my $out_sha = sha256_file($out_pdf);
        my $today   = strftime('%Y-%m-%d', localtime());
        my $yml     = "source: $rel_src\n"
                    . "output: $rel_out\n"
                    . "source_sha256: $src_sha\n"
                    . "output_sha256: $out_sha\n"
                    . "renderer: chrome-headless\n"
                    . "rendered: $today\n";
        if (defined($info) && defined($info->{width_pt})) {
            $yml .= sprintf("width_pt: %.2f\nheight_pt: %.2f\n", $info->{width_pt}, $info->{height_pt});
        }
        write_text($yml_abs, $yml);
    }

    my $dim_str = (defined($info) && defined($info->{width_pt}))
        ? sprintf('%.1f x %.1f pt, %d page(s)', $info->{width_pt}, $info->{height_pt}, $info->{pages} // 0)
        : 'pdfinfo unavailable';
    my $fam_str = @$families ? (' | fonts injected: ' . join(', ', @$families)) : '';
    print "rendered $out_pdf ($dim_str)$png_note$fam_str\n";
    return 0;
}

# ==============================================================================
# Subcommand 2: table
# ==============================================================================
sub cmd_table {
    my (@argv) = @_;
    my ($help, $width_pt, $main_opt, $scale, $no_png) = (0, undef, undef, $CFG{default_scale}, 0);

    my $ok = GetOptionsFromArray(
        \@argv,
        'h|help'  => \$help,
        'width=s' => \$width_pt,
        'main=s'  => \$main_opt,
        'scale=s' => \$scale,
        'no-png'  => \$no_png,
    );
    if (!$ok || $help) {
        print { $help ? \*STDOUT : \*STDERR }
            "usage: $CFG{prog_name} table <src.tex> <out.pdf> --width <pt> [--main manus/main.tex] [--scale 3] [--no-png]\n";
        return $help ? 0 : 1;
    }
    die "table: expected <src.tex> <out.pdf>\n" unless @argv == 2;
    die "table: --width <pt> is required and must be positive\n"
        unless defined($width_pt) && is_finite_float($width_pt) && ($width_pt + 0.0) > 0;
    die "table: --scale must be positive\n" unless is_finite_float($scale) && ($scale + 0.0) > 0;
    $width_pt += 0.0;
    $scale    += 0.0;

    my $src_abs = ensure_regular_file($argv[0]);
    my $out_pdf = abs_path_maybe_new($argv[1]);
    my $src_raw = safe_read_text($src_abs);
    my $body    = unwrap_table_source($src_raw);

    my $root = find_thesis_root($main_opt // $src_abs);
    my ($dotenv) = load_dotenv($root);
    my ($main_abs, $engine, $engine_flag) = resolve_main_and_engine($root, $main_opt, $dotenv, $src_raw);

    my $tmp = tempdir('story-table-XXXXXX', TMPDIR => 1, CLEANUP => 0);
    push @CLEANUP_DIRS, $tmp;
    my ($manus_tmp, $main_rel) = copy_manus_and_degree($root, $main_abs, $tmp);

    my $main_text = safe_read_text(join_path($manus_tmp, $main_rel));
    my $preamble  = extract_preamble($main_text);

    my $pic_tex = $preamble . "\n" . <<"TEX";
\\begin{document}
\\pagestyle{empty}
\\hoffset=-1in \\voffset=-1in
\\setbox0=\\vbox{\\hsize=${width_pt}pt \\linewidth=\\hsize \\columnwidth=\\hsize \\centering
${body}
\\par}
\\ifdefined\\XeTeXversion
  \\pdfpagewidth=\\wd0 \\pdfpageheight=\\dimexpr\\ht0+\\dp0\\relax
  \\shipout\\vbox{\\special{papersize=\\the\\wd0,\\the\\dimexpr\\ht0+\\dp0\\relax}\\box0}%
\\else
  \\ifdefined\\pagewidth
    \\pagewidth=\\wd0 \\pageheight=\\dimexpr\\ht0+\\dp0\\relax
  \\else
    \\pdfpagewidth=\\wd0 \\pdfpageheight=\\dimexpr\\ht0+\\dp0\\relax
  \\fi
  \\shipout\\vbox{\\box0}%
\\fi
\\csname \@\@end\\endcsname
TEX

    write_text(join_path($manus_tmp, 'picture.tex'), $pic_tex);
    my ($rc, $out, $err) = run_latex_build($manus_tmp, 'picture.tex', $engine, $engine_flag);
    my $built_pdf = join_path($manus_tmp, 'picture.pdf');
    if (!-f fs_path($built_pdf)) {
        my $tail = substr(($err || $out || ''), -1500);
        die "table compile failed ($engine, exit $rc):\n$tail\n";
    }

    make_path(fs_path(dirname($out_pdf))) unless -d fs_path(dirname($out_pdf));
    copy(fs_path($built_pdf), fs_path($out_pdf)) or die "copy $built_pdf -> $out_pdf failed: $!\n";

    my $info = pdfinfo_dims($out_pdf);
    my $png_note = '';
    if (!$no_png) {
        (my $out_png = $out_pdf) =~ s/\.pdf\z/.png/i;
        $out_png .= '.png' unless $out_png =~ /\.png\z/i;
        my $dpi = int(72.0 * $scale + 0.5);
        my ($ok_png, $png_res) = render_pdf_page_png($out_pdf, $out_png, $dpi, 1);
        $png_note = $ok_png ? " | png: $png_res (${dpi} dpi)" : " | note: $png_res";
    }

    my $dim_str = (defined($info) && defined($info->{width_pt}))
        ? sprintf('%.1f x %.1f pt, %d page(s)', $info->{width_pt}, $info->{height_pt}, $info->{pages} // 0)
        : 'pdfinfo unavailable';
    print "rendered $out_pdf ($dim_str, engine=$engine)$png_note\n";
    return 0;
}

# ==============================================================================
# Subcommand 3: onpage
# ==============================================================================
sub normalize_chapter_target {
    my ($chap) = @_;
    my $s = trim($chap // '');
    $s =~ s{\A[./]+}{};
    $s =~ s{\Amanus/}{};
    $s =~ s{\.tex\z}{};
    if (index($s, '/') < 0) {
        $s = ($s =~ /\A[a-z]_/) ? "backs/$s" : "chaps/$s";
    }
    return $s;
}

sub trim_main_to_chapter {
    my ($main_text, $chap_target) = @_;
    my @lines = split /\r?\n/, $main_text, -1;
    my $matched = 0;
    my @out;

    for my $line (@lines) {
        if ($line =~ /\A(\s*)\\(input|include)\s*\{([^}]+)\}(.*)\z/) {
            my ($indent, $cmd, $raw_tgt, $tail) = ($1, $2, $3, $4);
            my $norm = trim($raw_tgt);
            $norm =~ s{\A[./]+}{};
            $norm =~ s{\.tex\z}{};
            if ($norm =~ m{\A(?:chaps|backs)/}) {
                if ($norm eq $chap_target) {
                    $matched = 1;
                    push @out, $line;
                } else {
                    push @out, "% [onpage-trimmed] $line";
                }
                next;
            }
        }
        push @out, $line;
    }

    my $joined = join("\n", @out);
    if (!$matched) {
        # Uncomment if already present commented, else inject after \mainmatter / \appendix / \begin{document}
        my $re = qr/^\s*%\s*(\\input\s*\{\s*\Q$chap_target\E(?:\.tex)?\s*\})/m;
        if ($joined =~ s/$re/$1/) {
            $matched = 1;
        } elsif ($chap_target =~ m{\Abacks/} && $joined =~ s/(\\appendix\b[^\n]*\n)/$1\\input{$chap_target}\n/) {
            $matched = 1;
        } elsif ($joined =~ s/(\\mainmatter\b[^\n]*\n)/$1\\input{$chap_target}\n/) {
            $matched = 1;
        } elsif ($joined =~ s/(\\end\s*\{document\})/\\input{$chap_target}\n$1/) {
            $matched = 1;
        }
    }
    return $joined;
}

sub normalize_fold {
    my ($s) = @_;
    $s = lc($s // '');
    $s =~ s/[\s\-]+//g;
    return $s;
}

sub cmd_onpage {
    my (@argv) = @_;
    my ($help, $label, $main_opt, $chapter_opt, $width_pt, $caption_file, $end_text, $dpi) =
        (0, undef, undef, undef, undef, undef, undef, $CFG{default_onpage_dpi});

    my $ok = GetOptionsFromArray(
        \@argv,
        'h|help'    => \$help,
        'label=s'   => \$label,
        'main=s'    => \$main_opt,
        'chapter=s' => \$chapter_opt,
        'width=s'   => \$width_pt,
        'caption=s' => \$caption_file,
        'end=s'     => \$end_text,
        'dpi=s'     => \$dpi,
    );
    if (!$ok || $help) {
        print { $help ? \*STDOUT : \*STDERR }
            "usage: $CFG{prog_name} onpage <asset> <out.png> --label <lbl> [--main manus/main.tex] [--chapter PATH] [--width <pt>] [--caption FILE] [--end TEXT] [--dpi 144]\n";
        return $help ? 0 : 1;
    }
    die "onpage: expected <asset> <out.png>\n" unless @argv == 2;
    die "onpage: --label <lbl> is required\n" unless defined($label) && trim($label) ne '';
    die "onpage: --dpi must be positive\n" unless is_finite_float($dpi) && ($dpi + 0.0) > 0;
    if (defined $width_pt) {
        die "onpage: --width must be positive\n" unless is_finite_float($width_pt) && ($width_pt + 0.0) > 0;
        $width_pt += 0.0;
    }
    $dpi   = int($dpi + 0.5);
    $label = trim($label);

    my $asset_abs = ensure_regular_file($argv[0]);
    my $out_png   = abs_path_maybe_new($argv[1]);
    my $is_table  = ($asset_abs =~ /\.tex\z/i) ? 1 : 0;
    my $asset_raw = $is_table ? safe_read_text($asset_abs) : undef;
    my $cap_text  = defined($caption_file) ? trim(safe_read_text(ensure_regular_file($caption_file))) : undef;

    my $root = find_thesis_root($main_opt // $chapter_opt // $asset_abs);
    my ($dotenv) = load_dotenv($root);
    my ($main_abs, $engine, $engine_flag) = resolve_main_and_engine($root, $main_opt, $dotenv, $asset_raw);

    my $tmp = tempdir('story-onpage-XXXXXX', TMPDIR => 1, CLEANUP => 0);
    push @CLEANUP_DIRS, $tmp;
    my ($manus_tmp, $main_rel) = copy_manus_and_degree($root, $main_abs, $tmp);

    # Optionally trim unrelated chapters for fast single-chapter preview.
    my $main_tmp_path = join_path($manus_tmp, $main_rel);
    my $main_text     = safe_read_text($main_tmp_path);
    if (defined($chapter_opt) && trim($chapter_opt) ne '') {
        my $chap_tgt = normalize_chapter_target($chapter_opt);
        $main_text = trim_main_to_chapter($main_text, $chap_tgt);
    }

    # Inject physical-page hook so frontmatter/mainmatter page resets still locate exact PDF page.
    my $phys_hook = <<'TEX';
\makeatletter
\newcount\story@onpage@phys \story@onpage@phys=0
\@ifundefined{AddToHook}{}{%
  \AddToHook{shipout/before}{\global\advance\story@onpage@phys by 1}%
}
\newcommand{\storyonpage}[2]{}
\DeclareRobustCommand{\storyOnPageMark}[1]{\write\@auxout{\string\storyonpage{#1}{\the\story@onpage@phys}}}
\makeatother
TEX
    my ($pre_doc, $post_doc) = split_at_begin_document($main_text);
    $main_text = $pre_doc . $phys_hook . $post_doc;
    write_text($main_tmp_path, $main_text);

    # Locate the .tex file containing \label{<label>}
    my @tex_files;
    find(
        {
            wanted => sub {
                my $p = dec_utf8($File::Find::name);
                push @tex_files, $p if -f fs_path($p) && $p =~ /\.tex\z/i;
            },
            no_chdir => 1,
        },
        fs_path($manus_tmp)
    );

    my $label_needle = "\\label{$label}";
    my $patched_file;
    for my $tf (sort @tex_files) {
        my $txt = safe_read_text($tf);
        next if index($txt, $label_needle) < 0;

        my $env_kind = $is_table ? 'table' : 'figure';
        if ($is_table) {
            my $tbl_body = unwrap_table_source($asset_raw);
            if (defined $width_pt) {
                $tbl_body = "\\begin{minipage}{${width_pt}pt}\\centering\n${tbl_body}\n\\end{minipage}";
            }
            if ($txt =~ s{(\\begin\s*\{(?:tabularx?|threeparttable|longtable)\*?\}.*?\\end\s*\{(?:tabularx?|threeparttable|longtable)\*?\})}{$tbl_body}s) {
                # replaced inner table body
            } else {
                $txt =~ s{(\\end\s*\{table\*?\})}{$tbl_body\n$1};
            }
        } else {
            my $ext = ($asset_abs =~ /(\.[^.]+)\z/) ? lc($1) : '.pdf';
            my $slot_rel = "figs/srcs/__onpage_asset$ext";
            my $slot_dst = join_path($manus_tmp, $slot_rel);
            make_path(fs_path(dirname($slot_dst))) unless -d fs_path(dirname($slot_dst));
            copy(fs_path($asset_abs), fs_path($slot_dst)) or die "copy asset failed: $!\n";

            my $w_opt = defined($width_pt) ? "width=${width_pt}pt" : 'width=\linewidth';
            if ($txt =~ /\\includegraphics\b/) {
                if (defined $width_pt) {
                    $txt =~ s|\\includegraphics\*?(?:\s*\[[^\]]*\])?\s*\{[^}]*\}|\\includegraphics[$w_opt]{$slot_rel}|;
                } else {
                    $txt =~ s|(\\includegraphics\*?(?:\s*\[[^\]]*\])?\s*)\{[^}]*\}|$1\{$slot_rel\}|;
                }
            } else {
                $txt =~ s|(\\begin\s*\{figure\*?\}(?:\s*\[[^\]]*\])?)|$1\n\\centering\n\\includegraphics[$w_opt]{$slot_rel}|;
            }
        }

        if (defined $cap_text) {
            $txt = strip_balanced_cmd($txt, 'caption');
            $txt =~ s{(\Q$label_needle\E)}{\\caption{$cap_text}\n$1};
        }

        # Insert physical-page marker inside the float right before \end{figure|table} (else after \label)
        if ($txt !~ s{(\\end\s*\{(?:$env_kind)\*?\})}{\\storyOnPageMark{$label}\n$1}) {
            $txt =~ s{(\Q$label_needle\E)}{$1\\storyOnPageMark{$label}};
        }

        write_text($tf, $txt);
        $patched_file = $tf;
        last;
    }
    die "onpage: $label_needle not found in manus/\n" unless defined $patched_file;

    my ($rc, $out, $err) = run_latex_build($manus_tmp, $main_rel, $engine, $engine_flag);
    (my $base_no_ext = $main_rel) =~ s/\.tex\z//;
    my $built_pdf = join_path($manus_tmp, "$base_no_ext.pdf");
    my $built_log = join_path($manus_tmp, "$base_no_ext.log");
    my $built_aux = join_path($manus_tmp, "$base_no_ext.aux");

    if (!-f fs_path($built_pdf)) {
        my $tail = substr(($err || $out || ''), -1200);
        die "onpage: no PDF produced ($engine, exit $rc):\n$tail\n";
    }

    my $log_text  = -f fs_path($built_log) ? safe_read_text($built_log) : '';
    my $aux_text  = -f fs_path($built_aux) ? safe_read_text($built_aux) : '';
    my @undefs    = ($log_text =~ /(?:Reference|Citation) `[^']*' .*undefined/g);
    my $undef_cnt = scalar @undefs;

    my ($float_num, $logical_page) = ('?', undef);
    if ($aux_text =~ /\\newlabel\{\Q$label\E\}\{\{([^}]*)\}\{([^}]*)\}/) {
        ($float_num, $logical_page) = ($1, $2);
    }
    my $phys_page;
    while ($aux_text =~ /\\storyonpage\{\Q$label\E\}\{(\d+)\}/g) {
        $phys_page = int($1) if int($1) >= 1;
    }
    if (!defined($phys_page)) {
        if (defined($logical_page) && $logical_page =~ /\A(\d+)\z/ && int($1) >= 1) {
            $phys_page = int($1);
        } else {
            die "onpage: could not resolve page number for '$label' from $base_no_ext.aux\n";
        }
    }

    my $info = pdfinfo_dims($built_pdf);
    my $total_pages = defined($info) && defined($info->{pages}) ? $info->{pages} : '?';
    if ($total_pages =~ /\A\d+\z/ && $phys_page > $total_pages) {
        $phys_page = $total_pages;
    }

    my ($ok_png, $png_res) = render_pdf_page_png($built_pdf, $out_png, $dpi, $phys_page);
    die "onpage: $png_res\n" unless $ok_png;

    print "exit $rc, $total_pages page(s), $undef_cnt undefined, label $label ($float_num) on page "
        . ($logical_page // '?') . " (pdf page $phys_page) -> $png_res\n";

    if (defined($end_text) && trim($end_text) ne '') {
        my $pdftotext = find_in_path('pdftotext');
        if (defined $pdftotext && $total_pages =~ /\A\d+\z/) {
            my $needle   = normalize_fold($end_text);
            my $end_page = '?';
            for my $p (1 .. $total_pages) {
                my ($trc, $tout) = run_cmd([ $pdftotext, '-f', "$p", '-l', "$p", $built_pdf, '-' ], timeout => 15);
                if ($trc == 0 && index(normalize_fold($tout), $needle) >= 0) {
                    $end_page = $p;
                    last;
                }
            }
            print "body end text found on pdf page $end_page\n";
        }
    }
    return 0;
}

# ==============================================================================
# Subcommand 4 & 5: grid & pages
# ==============================================================================
sub build_grid_html {
    my ($items, $per_row, $target_width_px) = @_;
    my $n    = scalar(@$items);
    my $cols = $n < $per_row ? $n : $per_row;
    $cols    = 1 if $cols < 1;

    # Layout in pt at 144 DPI (2 px/pt) so Chrome prints a single exact-sized PDF page.
    my $scale_px_per_pt = 2.0;
    my $page_w_pt       = $target_width_px / $scale_px_per_pt;
    my $pad_pt          = 12.0;
    my $gap_pt          = 10.0;
    my $head_pt         = 18.0;
    my $cell_w_pt       = ($page_w_pt - 2.0 * $pad_pt - ($cols - 1) * $gap_pt) / $cols;
    $cell_w_pt          = 40.0 if $cell_w_pt < 40.0;

    my @rows;
    my $total_h_pt = 2.0 * $pad_pt;
    for (my $i = 0; $i < $n; $i += $cols) {
        my $end = ($i + $cols - 1 < $n) ? ($i + $cols - 1) : ($n - 1);
        my @row_cells;
        my $max_img_h = 0.0;
        for my $k ($i .. $end) {
            my ($lbl, $img_abs) = @{ $items->[$k] };
            my ($iw, $ih) = image_dimensions($img_abs);
            my $disp_h = ($iw > 0) ? ($cell_w_pt * $ih / $iw) : ($cell_w_pt * 0.75);
            $max_img_h = $disp_h if $disp_h > $max_img_h;
            push @row_cells, {
                label  => $lbl,
                uri    => path_to_file_uri($img_abs),
                disp_h => $disp_h,
            };
        }
        my $row_h = $head_pt + $max_img_h + 6.0;
        push @rows, { cells => \@row_cells, height_pt => $row_h };
        $total_h_pt += $row_h;
        $total_h_pt += $gap_pt if $end < $n - 1;
    }
    $total_h_pt += 4.0;

    my $w_fmt = sprintf('%.2f', $page_w_pt);
    my $h_fmt = sprintf('%.2f', $total_h_pt);
    my $cw_fmt = sprintf('%.2f', $cell_w_pt);

    my $body_html = '';
    for my $r (@rows) {
        $body_html .= qq{<div class="row">\n};
        for my $c (@{ $r->{cells} }) {
            my $elbl = html_escape($c->{label});
            my $euri = html_escape($c->{uri});
            $body_html .= qq{  <div class="cell"><div class="lbl">$elbl</div><div class="frame"><img src="$euri" alt="$elbl"></div></div>\n};
        }
        $body_html .= qq{</div>\n};
    }

    my $html = <<"HTML";
<!doctype html>
<html>
<head>
<meta charset="utf-8">
<style>
\@page { size: ${w_fmt}pt ${h_fmt}pt; margin: 0; }
* { box-sizing: border-box; }
html, body { margin: 0; padding: 0; width: ${w_fmt}pt; height: ${h_fmt}pt; background: #ffffff; overflow: hidden; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif; }
.sheet { padding: ${pad_pt}pt; display: flex; flex-direction: column; gap: ${gap_pt}pt; }
.row { display: flex; flex-direction: row; gap: ${gap_pt}pt; align-items: flex-start; }
.cell { width: ${cw_fmt}pt; flex: 0 0 ${cw_fmt}pt; }
.lbl { font-size: 11pt; font-weight: 600; color: #161b22; height: ${head_pt}pt; line-height: ${head_pt}pt; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.frame { border: 0.75pt solid #d0d7de; background: #ffffff; padding: 2pt; }
.frame img { display: block; width: 100%; height: auto; }
</style>
</head>
<body>
<div class="sheet">
${body_html}</div>
</body>
</html>
HTML

    return ($html, $page_w_pt, $total_h_pt, int(72.0 * $scale_px_per_pt));
}

sub run_grid {
    my ($out_png, $items, $per_row, $width_px) = @_;
    die "grid: at least one LABEL=IMG item is required\n" unless @$items;

    my @resolved_items;
    for my $it (@$items) {
        my ($lbl, $img_path) = @$it;
        my $img_abs = ensure_regular_file($img_path);
        push @resolved_items, [ $lbl, $img_abs ];
    }

    my $out_abs = abs_path_maybe_new($out_png);
    my $root    = find_thesis_root($out_abs);
    my ($dotenv) = load_dotenv($root);
    my $chrome_bin = eval { find_chrome($dotenv) };
    my $chrome_err = $@;

    if (defined $chrome_bin) {
        my $tmp = tempdir('story-grid-XXXXXX', TMPDIR => 1, CLEANUP => 0);
        push @CLEANUP_DIRS, $tmp;
        my ($html, $pw, $ph, $dpi) = build_grid_html(\@resolved_items, $per_row, $width_px);
        my $html_path = join_path($tmp, 'grid.html');
        my $pdf_path  = join_path($tmp, 'grid.pdf');
        write_text($html_path, $html);
        run_chrome_pdf($chrome_bin, $html_path, $pdf_path);
        my ($ok_png, $png_res) = render_pdf_page_png($pdf_path, $out_abs, $dpi, 1);
        die "grid: $png_res\n" unless $ok_png;
        printf "grid: %d item(s) -> %s (%.0f x %.0f pt @ %d dpi)\n",
            scalar(@resolved_items), $png_res, $pw, $ph, $dpi;
        return 0;
    }

    # Fallback: ImageMagick montage when Chrome is unavailable
    my $montage = find_in_path('montage');
    if (defined $montage) {
        make_path(fs_path(dirname($out_abs))) unless -d fs_path(dirname($out_abs));
        my $cols    = @resolved_items < $per_row ? scalar(@resolved_items) : $per_row;
        my $cell_px = int($width_px / ($cols > 0 ? $cols : 1));
        $cell_px    = 200 if $cell_px < 200;
        my @cmd     = ($montage, '-background', '#ffffff', '-fill', '#161b22', '-pointsize', '16',
                       '-tile', "${cols}x", '-geometry', "${cell_px}x+12+12");
        for my $it (@resolved_items) {
            push @cmd, '-label', $it->[0], $it->[1];
        }
        push @cmd, $out_abs;
        my ($rc, $out, $err) = run_cmd(\@cmd, timeout => $CFG{poppler_timeout_s});
        die "grid: montage failed (exit $rc): " . trim($err || $out) . "\n" if $rc != 0;
        printf "grid: %d item(s) -> %s (montage fallback)\n", scalar(@resolved_items), $out_abs;
        return 0;
    }

    die($chrome_err || "grid: neither Chrome/Chromium nor ImageMagick montage found. Install Chrome or montage, or set CHROME.\n");
}

sub cmd_grid {
    my (@argv) = @_;
    my ($help, $per_row, $width_px) = (0, $CFG{default_grid_cols}, $CFG{default_grid_width});
    my $ok = GetOptionsFromArray(
        \@argv,
        'h|help'    => \$help,
        'per-row=i' => \$per_row,
        'width=i'   => \$width_px,
    );
    if (!$ok || $help) {
        print { $help ? \*STDOUT : \*STDERR }
            "usage: $CFG{prog_name} grid <out.png> LABEL=IMG ... [--per-row 2] [--width 1500]\n";
        return $help ? 0 : 1;
    }
    die "grid: expected <out.png> LABEL=IMG ...\n" unless @argv >= 2;
    die "grid: --per-row must be >= 1\n" unless $per_row >= 1;
    die "grid: --width must be >= 100\n" unless $width_px >= 100;

    my $out_png = shift @argv;
    my @items;
    for my $spec (@argv) {
        if (index($spec, '=') >= 0) {
            my ($lbl, $path) = split /=/, $spec, 2;
            push @items, [ $lbl, $path ];
        } else {
            push @items, [ basename($spec), $spec ];
        }
    }
    return run_grid($out_png, \@items, $per_row, $width_px);
}

sub parse_page_spec_tokens {
    my ($tokens, $max_pages) = @_;
    my @chosen;
    my %seen;
    for my $tok (@$tokens) {
        for my $part (split /,/, $tok) {
            $part = trim($part);
            next if $part eq '';
            if ($part =~ /\A(\d+)-(\d+)\z/) {
                my ($a, $b) = (int($1), int($2));
                die "pages: invalid range '$part'\n" if $a < 1 || $b < $a;
                $b = $max_pages if defined($max_pages) && $b > $max_pages;
                for my $p ($a .. $b) {
                    push @chosen, $p unless $seen{$p}++;
                }
            } elsif ($part =~ /\A(\d+)\z/) {
                my $p = int($1);
                die "pages: page number must be >= 1 (got '$part')\n" if $p < 1;
                next if defined($max_pages) && $p > $max_pages;
                push @chosen, $p unless $seen{$p}++;
            } else {
                die "pages: invalid page selector '$part'\n";
            }
        }
    }
    return \@chosen;
}

sub cmd_pages {
    my (@raw_argv) = @_;
    # Pre-group space-separated numbers after --pages (e.g. `--pages 1 2 3`)
    my @argv;
    my @pages_tokens;
    my $i = 0;
    while ($i < @raw_argv) {
        if ($raw_argv[$i] eq '--pages') {
            $i++;
            while ($i < @raw_argv && $raw_argv[$i] =~ /\A\d+(?:-\d+)?(?:,\d+(?:-\d+)?)*\z/) {
                push @pages_tokens, $raw_argv[$i];
                $i++;
            }
            next;
        } elsif ($raw_argv[$i] =~ /\A--pages=(.+)\z/) {
            push @pages_tokens, $1;
            $i++;
            next;
        }
        push @argv, $raw_argv[$i];
        $i++;
    }

    my ($help, $range_opt, $per_row, $dpi, $width_px) =
        (0, undef, $CFG{default_pages_cols}, $CFG{default_pages_dpi}, undef);
    my $ok = GetOptionsFromArray(
        \@argv,
        'h|help'    => \$help,
        'range=s'   => \$range_opt,
        'per-row=i' => \$per_row,
        'dpi=i'     => \$dpi,
        'width=i'   => \$width_px,
    );
    if (!$ok || $help) {
        print { $help ? \*STDOUT : \*STDERR }
            "usage: $CFG{prog_name} pages <doc.pdf> <out.png> [--pages 1 2 ...] [--range 1-8] [--per-row 4] [--dpi 110] [--width PX]\n";
        return $help ? 0 : 1;
    }
    die "pages: expected <doc.pdf> <out.png>\n" unless @argv == 2;
    die "pages: --per-row must be >= 1\n" unless $per_row >= 1;
    die "pages: --dpi must be >= 36\n" unless $dpi >= 36;

    my $doc_abs = ensure_regular_file($argv[0]);
    my $out_png = $argv[1];
    my $info    = pdfinfo_dims($doc_abs);
    my $total   = defined($info) ? $info->{pages} : undef;

    push @pages_tokens, $range_opt if defined($range_opt) && trim($range_opt) ne '';
    my $selected;
    if (@pages_tokens) {
        $selected = parse_page_spec_tokens(\@pages_tokens, $total);
    } else {
        die "pages: pdfinfo is unavailable and no --pages/--range was specified\n" unless defined($total) && $total >= 1;
        $selected = [ 1 .. $total ];
    }
    die "pages: no valid pages selected\n" unless @$selected;

    my $tmp = tempdir('story-pages-XXXXXX', TMPDIR => 1, CLEANUP => 0);
    push @CLEANUP_DIRS, $tmp;

    my @items;
    for my $p (@$selected) {
        my $page_png = join_path($tmp, sprintf('page_%04d.png', $p));
        my ($ok_png, $res) = render_pdf_page_png($doc_abs, $page_png, $dpi, $p);
        die "pages: $res\n" unless $ok_png;
        push @items, [ "page $p", $res ];
    }

    my $sheet_w = defined($width_px) ? $width_px : ($per_row * 400);
    $sheet_w    = 800 if $sheet_w < 800;
    return run_grid($out_png, \@items, $per_row, $sheet_w);
}

# ==============================================================================
# Subcommand 6: measure
# ==============================================================================
sub parse_measure_output {
    my ($text) = @_;
    if ($text =~ /(?:STORY|STAGE)_MEASURE:\s*textwidth=([0-9.]+)pt\s*columnwidth=([0-9.]+)pt(?:\s*columns=([12]))?/i) {
        my ($tw, $cw, $cols) = ($1 + 0.0, $2 + 0.0, $3);
        if (!defined($cols)) {
            $cols = ($cw > 0 && ($tw / $cw) > 1.4) ? 2 : 1;
        }
        return ($tw, $cw, int($cols));
    }
    return ();
}

sub cmd_measure {
    my (@argv) = @_;
    my ($help, $main_opt, $template_dir) = (0, undef, undef);
    my $ok = GetOptionsFromArray(
        \@argv,
        'h|help'     => \$help,
        'main=s'     => \$main_opt,
        'template=s' => \$template_dir,
    );
    if (!$ok || $help) {
        print { $help ? \*STDOUT : \*STDERR }
            "usage: $CFG{prog_name} measure [--main manus/main.tex] [--template DIR]\n";
        return $help ? 0 : 1;
    }
    die "measure: unexpected arguments: " . join(' ', @argv) . "\n" if @argv;

    my $root = find_thesis_root($main_opt // $template_dir);
    my ($dotenv) = load_dotenv($root);

    my $tmp = tempdir('story-measure-XXXXXX', TMPDIR => 1, CLEANUP => 0);
    push @CLEANUP_DIRS, $tmp;

    my $extra_texinputs = '';
    my $target_main_opt = $main_opt;
    if (defined($template_dir) && trim($template_dir) ne '') {
        die "measure: --template directory not found: $template_dir\n" unless -d fs_path($template_dir);
        my $tpl_dst = join_path($tmp, 'template');
        copy_tree_filtered($template_dir, $tpl_dst);
        $extra_texinputs = "$tpl_dst//";
        if (!defined($target_main_opt)) {
            # Pick a template .tex entry with \documentclass if present
            my @cands;
            find(
                {
                    wanted => sub {
                        my $p = dec_utf8($File::Find::name);
                        push @cands, $p if -f fs_path($p) && $p =~ /\.tex\z/i;
                    },
                    no_chdir => 1,
                },
                fs_path($tpl_dst)
            );
            for my $c (sort @cands) {
                my $t = eval { safe_read_text($c) } // '';
                if ($t =~ /\\documentclass\b/ && $t =~ /\\begin\s*\{document\}/) {
                    $target_main_opt = $c;
                    last;
                }
            }
        }
    }

    my ($main_abs, $engine, $engine_flag) = resolve_main_and_engine($root, $target_main_opt, $dotenv, undef);
    my ($manus_tmp, $main_rel) = copy_manus_and_degree($root, $main_abs, $tmp);

    my $main_text = safe_read_text(join_path($manus_tmp, $main_rel));
    my $preamble  = extract_preamble($main_text);
    my $probe_tex = $preamble . "\n" . <<"TEX";
\\begin{document}
\\makeatletter
\\typeout{$CFG{measure_tag}: textwidth=\\the\\textwidth\\space columnwidth=\\the\\columnwidth\\space columns=\\if\@twocolumn 2\\else 1\\fi}
\\makeatother
\\null
\\end{document}
TEX
    write_text(join_path($manus_tmp, '__measure_probe.tex'), $probe_tex);

    my ($rc, $out, $err) = run_latex_build($manus_tmp, '__measure_probe.tex', $engine, $engine_flag, $extra_texinputs);
    my $log_path = join_path($manus_tmp, '__measure_probe.log');
    my $log_text = -f fs_path($log_path) ? safe_read_text($log_path) : '';

    my ($tw, $cw, $cols) = parse_measure_output("$out\n$log_text");
    if (!defined $tw) {
        my $tail = substr(($err || $out || $log_text), -1200);
        die "measure: failed to parse textwidth/columnwidth ($engine, exit $rc):\n$tail\n";
    }

    printf "textwidth_pt: %.2f\n",   $tw;
    printf "columnwidth_pt: %.2f\n", $cw;
    printf "columns: %d\n",          $cols;
    printf "engine: %s\n",           $engine;
    return 0;
}

# ==============================================================================
# Top-level dispatcher
# ==============================================================================
sub print_usage {
    my ($fh) = @_;
    print {$fh} <<"USAGE";
usage: $CFG{prog_name} <subcommand> [options...]

Zero-Python core Perl 5 rendering, preview, contact-sheet, and measure tool (STORY).

subcommands:
  html    <src.html> [out.pdf] [--fonts DIR ...] [--scale 3] [--no-png] [--render-yml PATH]
  table   <src.tex> <out.pdf> --width <pt> [--main manus/main.tex] [--scale 3] [--no-png]
  onpage  <asset> <out.png> --label <lbl> [--main manus/main.tex] [--chapter PATH] [--width <pt>] [--caption FILE] [--end TEXT] [--dpi 144]
  grid    <out.png> LABEL=IMG ... [--per-row 2] [--width 1500]
  pages   <doc.pdf> <out.png> [--pages 1 2 ...] [--range 1-8] [--per-row 4] [--dpi 110] [--width PX]
  measure [--main manus/main.tex] [--template DIR]

Run '$CFG{prog_name} <subcommand> --help' for subcommand options.
USAGE
}

sub main {
    my @argv = map { dec_utf8($_) } @_;
    if (!@argv || $argv[0] eq '-h' || $argv[0] eq '--help') {
        print_usage(@argv ? \*STDOUT : \*STDERR);
        return @argv ? 0 : 1;
    }

    my $sub = shift @argv;
    my %dispatch = (
        html    => \&cmd_html,
        table   => \&cmd_table,
        onpage  => \&cmd_onpage,
        grid    => \&cmd_grid,
        pages   => \&cmd_pages,
        measure => \&cmd_measure,
    );

    if (!exists $dispatch{$sub}) {
        print STDERR "$CFG{prog_name}: error: unknown subcommand '$sub'\n";
        print_usage(\*STDERR);
        return 1;
    }

    my $rc;
    my $ok = eval {
        $rc = $dispatch{$sub}->(@argv);
        1;
    };
    if (!$ok) {
        my $err = $@ || 'unknown error';
        $err =~ s/\s+\z//;
        print STDERR "error: $err\n";
        return 1;
    }
    return $rc;
}

exit(main(@ARGV));
