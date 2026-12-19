#!/usr/bin/env perl
# Comprehensive core-Perl regression suite for STORY deterministic skill helpers.
# Zero Python, zero CPAN, zero jq.
#
# Usage:
#   perl .github/scripts/tests/test_skill_helpers.pl [SuiteName ...]

use strict;
use warnings;
use utf8;

use Cwd qw(abs_path getcwd);
use Digest::SHA qw(sha256_hex);
use Encode qw(decode encode FB_DEFAULT);
use File::Basename qw(dirname);
use File::Path qw(make_path remove_tree);
use File::Spec;
use File::Temp qw(tempdir);
use POSIX qw(mkfifo);
use Time::HiRes qw(stat utime);

binmode STDOUT, ':encoding(UTF-8)';
binmode STDERR, ':encoding(UTF-8)';

my $ROOT          = abs_path(dirname(dirname(dirname(dirname(abs_path($0))))));
my $AUDIT_INPUTS  = "$ROOT/.agents/skills/story-clms-auditor/scripts/audit_inputs.pl";
my $CITE_CHECK    = "$ROOT/.agents/skills/story-cite-auditor/scripts/cite_check.pl";
my $CONSERVATION  = "$ROOT/.agents/skills/story-copy-editor/scripts/check_conservation.pl";
my $STYLE_METRICS = "$ROOT/.agents/skills/story-copy-editor/scripts/style_metrics.pl";
my $AUDIT_FIGS    = "$ROOT/.agents/skills/story-figs-designer/scripts/audit_figs.pl";
my $FIG_CHECK     = "$ROOT/.agents/skills/story-figs-designer/scripts/fig_check.pl";
my $FIG_RENDER    = "$ROOT/.agents/skills/story-figs-designer/scripts/fig_render.pl";
my $LINT_SH       = "$ROOT/execs/scpts/lint.sh";
my $PERL_BIN      = File::Spec->file_name_is_absolute($^X) ? $^X : (which_exe($^X) // '/usr/bin/perl');

my @CLEANUP_DIRS;
my @CLEANUP_CHMODS;

END {
    for my $p (@CLEANUP_CHMODS) {
        chmod 0755, $p if -e $p;
    }
    for my $d (@CLEANUP_DIRS) {
        if (defined($d) && -d $d) {
            remove_tree($d, { error => \my $err });
        }
    }
}

sub which_exe {
    my ($name, $path_str) = @_;
    $path_str = $ENV{PATH} // '' unless defined $path_str;
    for my $dir (split /:/, $path_str) {
        $dir = '.' if $dir eq '';
        my $cand = File::Spec->catfile($dir, $name);
        return $cand if -f $cand && -x $cand;
    }
    return undef;
}

sub fs_path {
    my ($p) = @_;
    return utf8::is_utf8($p) ? encode('UTF-8', $p) : $p;
}

sub read_bytes {
    my ($path) = @_;
    open my $fh, '<:raw', fs_path($path) or die "cannot read $path: $!\n";
    local $/;
    my $data = <$fh>;
    close $fh;
    return defined($data) ? $data : '';
}

sub read_text {
    my ($path) = @_;
    return decode('UTF-8', read_bytes($path), FB_DEFAULT);
}

sub write_bytes {
    my ($path, $bytes) = @_;
    make_path(fs_path(dirname($path)));
    open my $fh, '>:raw', fs_path($path) or die "cannot write $path: $!\n";
    print {$fh} $bytes;
    close $fh or die "cannot close $path: $!\n";
    return $path;
}

sub write_text {
    my ($path, $text) = @_;
    return write_bytes($path, encode('UTF-8', $text));
}

sub run_proc {
    my (%opt) = @_;
    my $cmd     = $opt{cmd}     or die "missing cmd\n";
    my $cwd     = $opt{cwd}     // getcwd();
    my $env     = $opt{env}     // \%ENV;
    my $timeout = $opt{timeout} // 120;

    my $tdir  = tempdir('story-hproc-XXXXXX', TMPDIR => 1, CLEANUP => 1);
    my $out_f = "$tdir/stdout";
    my $err_f = "$tdir/stderr";

    my $pid = fork();
    die "fork failed: $!\n" unless defined $pid;
    if ($pid == 0) {
        chdir(fs_path($cwd)) or do { print STDERR "chdir $cwd failed: $!\n"; POSIX::_exit(127); };
        %ENV = %$env;
        open STDIN,  '<', '/dev/null' or POSIX::_exit(127);
        open STDOUT, '>', $out_f      or POSIX::_exit(127);
        open STDERR, '>', $err_f      or POSIX::_exit(127);
        my @raw_cmd = map { fs_path($_) } @$cmd;
        { exec { $raw_cmd[0] } @raw_cmd; }
        print STDERR "exec $raw_cmd[0] failed: $!\n";
        POSIX::_exit(127);
    }

    my $timed_out = 0;
    eval {
        local $SIG{ALRM} = sub { $timed_out = 1; kill 'KILL', $pid; die "TIMEOUT\n"; };
        alarm($timeout);
        waitpid($pid, 0);
        alarm(0);
    };
    alarm(0);
    if ($timed_out) {
        waitpid($pid, 0);
        die "command timed out after ${timeout}s: @$cmd\n";
    }
    my $status = $?;
    my $rc     = ($status & 127) ? (128 + ($status & 127)) : ($status >> 8);
    my $stdout = -f $out_f ? read_text($out_f) : '';
    my $stderr = -f $err_f ? read_text($err_f) : '';
    if ($opt{check} && $rc != 0) {
        die "command failed (rc=$rc): @$cmd\nSTDOUT:\n$stdout\nSTDERR:\n$stderr\n";
    }
    return { rc => $rc, stdout => $stdout, stderr => $stderr };
}

sub assert_true {
    my ($cond, $msg) = @_;
    die "Assertion failed: " . ($msg // 'expected true') . "\n" unless $cond;
}

sub assert_eq {
    my ($got, $want, $msg) = @_;
    if (!defined($got) || !defined($want) || $got ne $want) {
        my $g = defined($got)  ? "'$got'"  : 'undef';
        my $w = defined($want) ? "'$want'" : 'undef';
        die "Assertion failed: expected $w, got $g" . (defined($msg) ? "\n$msg" : '') . "\n";
    }
}

sub assert_ne {
    my ($got, $bad, $msg) = @_;
    if (defined($got) && defined($bad) && $got eq $bad) {
        die "Assertion failed: did not expect '$bad'" . (defined($msg) ? "\n$msg" : '') . "\n";
    }
}

sub assert_num_eq {
    my ($got, $want, $msg) = @_;
    if (!defined($got) || $got != $want) {
        die "Assertion failed: expected $want, got " . (defined($got) ? $got : 'undef')
          . (defined($msg) ? "\n$msg" : '') . "\n";
    }
}

sub assert_in {
    my ($needle, $haystack, $msg) = @_;
    if (index($haystack // '', $needle) < 0) {
        die "Assertion failed: expected substring '$needle' not found"
          . (defined($msg) ? " ($msg)" : '') . "\n--- OUTPUT ---\n" . ($haystack // '') . "\n";
    }
}

sub assert_not_in {
    my ($needle, $haystack, $msg) = @_;
    if (index($haystack // '', $needle) >= 0) {
        die "Assertion failed: unexpected substring '$needle' found"
          . (defined($msg) ? " ($msg)" : '') . "\n--- OUTPUT ---\n" . ($haystack // '') . "\n";
    }
}

sub assert_regex {
    my ($text, $re, $msg) = @_;
    if (($text // '') !~ $re) {
        die "Assertion failed: '$text' did not match $re" . (defined($msg) ? " ($msg)" : '') . "\n";
    }
}

# --- HelperFixture ---
sub new_fx {
    my $base   = tempdir('story-helpers-XXXXXX', TMPDIR => 1, CLEANUP => 0);
    push @CLEANUP_DIRS, $base;
    my $thesis = "$base/thesis";
    make_path("$thesis/manus");
    my %env = %ENV;
    delete $env{$_} for qw(RESEARCH_HOME STORY_MAIN STORY_LANG INVOLVE LATEX_ENGINE TEXINPUTS BSTINPUTS);
    $env{GIT_CONFIG_GLOBAL}   = '/dev/null';
    $env{GIT_CONFIG_NOSYSTEM} = '1';
    return { base => $base, thesis => $thesis, env => \%env };
}

sub fx_write {
    my ($fx, $rel, $text) = @_;
    return write_text("$fx->{thesis}/$rel", $text);
}

sub fx_write_bytes {
    my ($fx, $rel, $bytes) = @_;
    return write_bytes("$fx->{thesis}/$rel", $bytes);
}

sub fx_run_pl {
    my ($fx, $script, $args_ref, %extra) = @_;
    return run_proc(
        cmd     => [$PERL_BIN, $script, @$args_ref],
        cwd     => $extra{cwd}     // $fx->{thesis},
        env     => $extra{env}     // $fx->{env},
        timeout => $extra{timeout} // 120,
    );
}

sub fx_git {
    my ($fx, $args_ref, %extra) = @_;
    my $res = run_proc(
        cmd => [
            'git', '-c', 'core.hooksPath=/dev/null',
            '-c', 'user.name=STORY Test',
            '-c', 'user.email=test@example.invalid',
            @$args_ref,
        ],
        cwd     => $extra{cwd} // $fx->{thesis},
        env     => $fx->{env},
        timeout => 30,
        check   => 1,
    );
    (my $out = $res->{stdout}) =~ s/^\s+|\s+$//g;
    return $out;
}

sub fx_make_stub_bin {
    my ($fx, $name, $body) = @_;
    my $bindir = "$fx->{base}/stubbin";
    make_path($bindir);
    my $stub = "$bindir/$name";
    write_text($stub, "#!/usr/bin/env bash\n$body");
    chmod 0755, $stub;
    return $bindir;
}

sub fx_install_poppler_stubs {
    my ($fx, %opt) = @_;
    my $pages    = $opt{pages}    // 1;
    my $width    = $opt{width}    // 412.0;
    my $height   = $opt{height}   // 240.0;
    my $fonts    = $opt{fonts}    // "AAAAAA+RobotoSerif                   CID TrueType      Identity-H       yes yes yes      4  0\n";
    my $bbox_xml = $opt{bbox_xml} // <<'XML';
<!DOCTYPE html><html><body><doc>
  <page width="412.000000" height="240.000000">
    <flow><block><line>
      <word xMin="20.0" yMin="20.0" xMax="60.0" yMax="30.5">Ours</word>
      <word xMin="66.0" yMin="20.0" xMax="92.0" yMax="30.5">54.6</word>
    </line></block></flow>
  </page>
</doc></body></html>
XML
    my $bindir = fx_make_stub_bin($fx, 'pdfinfo', <<"SH");
cat <<'EOF'
Pages:          $pages
Page size:      $width x $height pts
Page rot:       0
EOF
SH
    fx_make_stub_bin($fx, 'pdffonts', <<"SH");
cat <<'EOF'
name                                 type              encoding         emb sub uni object ID
------------------------------------ ----------------- ---------------- --- --- --- ---------
$fonts
EOF
SH
    fx_make_stub_bin($fx, 'pdftotext', <<"SH");
cat <<'EOF'
$bbox_xml
EOF
SH
    return $bindir;
}

sub make_minimal_png {
    my ($w, $h) = @_;
    return "\x89PNG\r\n\x1a\n" . pack('N a4 N N C5 N', 13, 'IHDR', $w, $h, 8, 2, 0, 0, 0, 0);
}

sub make_minimal_sfnt_ttf {
    my (%opt) = @_;
    my $weight       = $opt{weight}       // 400;
    my $fs_selection = $opt{fs_selection} // 0;
    my $italic_angle = $opt{italic_angle} // 0;
    my $records      = $opt{names}        // [
        [ 3, 1, 0x0409, 1,  encode('UTF-16BE', 'FallbackFam') ],
        [ 3, 1, 0x0409, 16, encode('UTF-16BE', 'PreferredFam') ],
    ];

    # Build 'name' table
    my $str_pool = '';
    my $rec_bin  = '';
    for my $r (@$records) {
        my ($plat, $enc, $lang, $nid, $raw) = @$r;
        my $soff = length($str_pool);
        $str_pool .= $raw;
        $rec_bin  .= pack('n n n n n n', $plat, $enc, $lang, $nid, length($raw), $soff);
    }
    my $str_offset = 6 + length($rec_bin);
    my $name_tbl   = pack('n n n', 0, scalar(@$records), $str_offset) . $rec_bin . $str_pool;

    # Build 'OS/2' table (64 bytes minimum: version, xAvgCharWidth, usWeightClass at offset 4, fsSelection at offset 62)
    my $os2_tbl = pack('n n n', 4, 500, $weight) . ("\x00" x 56) . pack('n', $fs_selection);

    # Build 'post' table (32 bytes: version + italicAngle at offset 4)
    my $post_tbl = pack('N N', 0x00020000, $italic_angle) . ("\x00" x 24);

    my @tbls = (
        [ 'OS/2', $os2_tbl  ],
        [ 'name', $name_tbl ],
        [ 'post', $post_tbl ],
    );
    my $num_t   = scalar @tbls;
    my $header  = "\x00\x01\x00\x00" . pack('n n n n', $num_t, 32, 1, 16);
    my $dir_len = 12 + 16 * $num_t;
    my $dir_bin = '';
    my $body    = '';
    for my $t (@tbls) {
        my ($tag, $data) = @$t;
        my $off = $dir_len + length($body);
        $dir_bin .= pack('a4 N N N', $tag, 0, $off, length($data));
        my $pad = (4 - (length($data) % 4)) % 4;
        $body .= $data . ("\x00" x $pad);
    }
    return $header . $dir_bin . $body;
}

# =====================================================================
# 1. AuditInputsTests (story-clms-auditor/scripts/audit_inputs.pl)
# =====================================================================
sub seed_claims_repo {
    my ($fx) = @_;
    fx_write($fx, 'degree/profile.tex', "%% Profile\n% degree_level: doctoral\n% dissertation_language: en\n");
    fx_write($fx, 'manus/main.tex', "\\documentclass{stys/story}\n\\input{fronts/abstract}\n\\input{chaps/01_intro}\n\\input{backs/a_proofs}\n");
    fx_write($fx, 'manus/main-zh.tex', "\\documentclass[zh]{stys/story}\n\\input{fronts/abstract-zh}\n");
    fx_write($fx, 'manus/fronts/abstract.tex', "Abstract text.\n");
    fx_write($fx, 'manus/fronts/abstract-zh.tex', "摘要内容。\n");
    fx_write($fx, 'manus/chaps/01_intro.tex', "Chapter 1 reaches 54.6 mIoU.\n");
    fx_write($fx, 'manus/backs/a_proofs.tex', "Appendix A proof.\n");
    fx_write($fx, 'manus/tabs/01_main.tex', "\\begin{table}\\caption{Results}\\end{table}\n");
    fx_write($fx, 'manus/figs/01_arch.tex', "\\begin{figure}\\includegraphics{figs/srcs/01_arch}\\end{figure}\n");
    fx_write_bytes($fx, 'manus/figs/srcs/01_arch.pdf', "%PDF-1.4 arch\n");
    fx_write($fx, 'manus/bibs/reference.bib', "\@article{k1, author={A}, title={T}, journal={J}, year={2025}}\n");
    fx_write($fx, 'manus/stys/story.sty', "%% style package\n");
    fx_write($fx, 'notes/claims.md', "| ID | Claim | Status |\n|---|---|---|\n| C001 | Main | drafted |\n");
    fx_write($fx, 'notes/contributions.md', "| ID | Contribution | Status |\n|---|---|---|\n| D001 | Method | confirmed |\n");
    fx_write($fx, 'notes/publications.md', "None in scope.\n");
    fx_write($fx, 'notes/outline.md', "## Chapters\n| Chapter | File | Status |\n|---|---|---|\n| 01 | manus/chaps/01_intro.tex | in-progress |\n");
    fx_write($fx, 'notes/story.md', "---\nstatus: finalized\n---\n");
    fx_write($fx, 'notes/adopt.md', "---\nadopted: 2026-01-01\n---\n");
    my $ev = fx_write($fx, 'mates/exp/results.md', "mIoU: 54.6\n");
    my $sha = sha256_hex(read_bytes($ev));
    fx_write($fx, 'mates/MANIFEST.md', "# Manifest\n\n## exp/results.md\n- sha256: $sha\n");
}

sub audit_test_snapshot_check_and_has_current_all {
    my $fx = new_fx();
    seed_claims_repo($fx);

    # No report yet -> exit 1
    my $no_rep = fx_run_pl($fx, $AUDIT_INPUTS, ['check']);
    assert_num_eq($no_rep->{rc}, 1, $no_rep->{stdout} . $no_rep->{stderr});
    assert_in('no claims audit report', $no_rep->{stdout});

    my $snap = fx_run_pl($fx, $AUDIT_INPUTS, ['snapshot']);
    assert_num_eq($snap->{rc}, 0, $snap->{stdout} . $snap->{stderr});
    (my $digest_line = $snap->{stdout}) =~ s/\s+\z//;
    assert_regex($digest_line, qr/\Ainputs_sha256: v1:[0-9a-f]{64}\z/);

    my $r_cur    = fx_write($fx, 'wkdrs/reports/CLAIMS_2026-08-03.md', "---\nscope: all\n$digest_line\n---\nOK\n");
    my $r_scoped = fx_write($fx, 'wkdrs/reports/CLAIMS_2026-08-02.md', "---\nscope: 01_intro\n$digest_line\n---\nScoped\n");
    my $r_stale  = fx_write($fx, 'wkdrs/reports/CLAIMS_2026-08-01.md', "---\nscope: all\ninputs_sha256: v1:" . ('0' x 64) . "\n---\nStale\n");
    my $r_legacy = fx_write($fx, 'wkdrs/reports/CLAIMS_2026-07-01.md', "---\nscope: all\n---\nLegacy\n");

    assert_num_eq(fx_run_pl($fx, $AUDIT_INPUTS, ['check', $r_cur])->{rc}, 0);
    assert_num_eq(fx_run_pl($fx, $AUDIT_INPUTS, ['check', $r_stale])->{rc}, 2);
    assert_num_eq(fx_run_pl($fx, $AUDIT_INPUTS, ['check', $r_legacy])->{rc}, 1);

    # Mixed stale + current-all: default check exits 2, --has-current-all exits 0
    assert_num_eq(fx_run_pl($fx, $AUDIT_INPUTS, ['check', $r_stale, $r_cur])->{rc}, 2);
    assert_num_eq(fx_run_pl($fx, $AUDIT_INPUTS, ['check', '--has-current-all', $r_stale, $r_legacy, $r_cur])->{rc}, 0);

    # Default directory scan with --has-current-all finds r_cur -> 0
    assert_num_eq(fx_run_pl($fx, $AUDIT_INPUTS, ['check', '--has-current-all'])->{rc}, 0);

    # Scoped-only fails --has-current-all with exit 2; legacy-only exits 1
    assert_num_eq(fx_run_pl($fx, $AUDIT_INPUTS, ['check', '--has-current-all', $r_scoped])->{rc}, 2);
    assert_num_eq(fx_run_pl($fx, $AUDIT_INPUTS, ['check', '--has-current-all', $r_legacy])->{rc}, 1);
}

sub audit_test_story_input_sensitivity_and_stys_exclusion {
    my $fx = new_fx();
    seed_claims_repo($fx);
    my $snap0 = fx_run_pl($fx, $AUDIT_INPUTS, ['snapshot']);
    assert_num_eq($snap0->{rc}, 0);
    (my $d0 = $snap0->{stdout}) =~ s/\s+\z//;
    my $report = fx_write($fx, 'wkdrs/reports/CLAIMS_2026-08-03.md', "---\nscope: all\n$d0\n---\n");

    # Editing manus/stys/ must NOT invalidate the digest
    fx_write($fx, 'manus/stys/story.sty', "%% changed style package\n");
    assert_num_eq(fx_run_pl($fx, $AUDIT_INPUTS, ['check', $report])->{rc}, 0);

    # Editing any STORY-tracked input (even with mtime restored) MUST invalidate
    my @tracked = (
        'degree/profile.tex',
        'notes/contributions.md',
        'notes/publications.md',
        'manus/main-zh.tex',
        'manus/bibs/reference.bib',
        'manus/fronts/abstract.tex',
        'manus/chaps/01_intro.tex',
        'manus/backs/a_proofs.tex',
        'manus/figs/srcs/01_arch.pdf',
        'mates/exp/results.md',
    );
    for my $rel (@tracked) {
        my $full = "$fx->{thesis}/$rel";
        my $orig = read_bytes($full);
        my @st   = stat($full);
        write_bytes($full, $orig . "\n% mutated\n");
        utime($st[8], $st[9], $full);
        my $chk = fx_run_pl($fx, $AUDIT_INPUTS, ['check', $report]);
        assert_num_eq($chk->{rc}, 2, "mutating $rel did not invalidate snapshot");
        write_bytes($full, $orig);
        utime($st[8], $st[9], $full);
    }

    # Creating a new .bib file under manus/bibs/ also invalidates
    fx_write($fx, 'manus/bibs/extra.bib', "\@misc{x, title={Extra}}\n");
    assert_num_eq(fx_run_pl($fx, $AUDIT_INPUTS, ['check', $report])->{rc}, 2, 'extra.bib did not invalidate');
}

sub audit_test_fifo_broken_symlink_escaping_and_outside_root {
    my $fx = new_fx();
    seed_claims_repo($fx);

    # Outside thesis root (manus/ absent) -> exit 1
    my $outside = "$fx->{base}/not_a_thesis";
    make_path($outside);
    my $r_out = fx_run_pl($fx, $AUDIT_INPUTS, ['snapshot'], cwd => $outside);
    assert_num_eq($r_out->{rc}, 1, $r_out->{stdout} . $r_out->{stderr});
    assert_in('thesis root (manus/ absent)', $r_out->{stderr});

    # FIFO at degree/profile.tex fails fast with exit 1 (does not hang)
    my $prof = "$fx->{thesis}/degree/profile.tex";
    my $prof_bak = read_bytes($prof);
    unlink $prof;
    mkfifo($prof, 0600) or die "mkfifo: $!\n";
    my $r_fifo = fx_run_pl($fx, $AUDIT_INPUTS, ['snapshot'], timeout => 10);
    assert_num_eq($r_fifo->{rc}, 1, $r_fifo->{stdout} . $r_fifo->{stderr});
    unlink $prof;
    write_bytes($prof, $prof_bak);

    # FIFO as explicit report path fails fast with exit 1
    my $rfifo = "$fx->{thesis}/wkdrs/reports/CLAIMS_fifo.md";
    make_path(dirname($rfifo));
    mkfifo($rfifo, 0600) or die "mkfifo: $!\n";
    my $r_rfifo = fx_run_pl($fx, $AUDIT_INPUTS, ['check', $rfifo], timeout => 10);
    assert_num_eq($r_rfifo->{rc}, 1, $r_rfifo->{stdout} . $r_rfifo->{stderr});
    unlink $rfifo;

    # Broken symlink under manus/chaps/ fails fast with exit 1
    my $broken = "$fx->{thesis}/manus/chaps/02_broken.tex";
    symlink('/nonexistent/target.tex', $broken) or die "symlink: $!\n";
    my $r_brk = fx_run_pl($fx, $AUDIT_INPUTS, ['snapshot']);
    assert_num_eq($r_brk->{rc}, 1, $r_brk->{stdout} . $r_brk->{stderr});
    unlink $broken;

    # Escaping symlink pointing outside thesis root fails fast with exit 1
    my $ext = write_text("$fx->{base}/outside.tex", "secret\n");
    my $esc = "$fx->{thesis}/manus/chaps/02_escape.tex";
    symlink($ext, $esc) or die "symlink: $!\n";
    my $r_esc = fx_run_pl($fx, $AUDIT_INPUTS, ['snapshot']);
    assert_num_eq($r_esc->{rc}, 1, $r_esc->{stdout} . $r_esc->{stderr});
    unlink $esc;

    # Manifest traversal fails fast with exit 1
    fx_write($fx, 'mates/MANIFEST.md', "# Manifest\n\n## ../escape.md\n- sha256: deadbeef\n");
    my $r_trav = fx_run_pl($fx, $AUDIT_INPUTS, ['snapshot']);
    assert_num_eq($r_trav->{rc}, 1, $r_trav->{stdout} . $r_trav->{stderr});
}

# =====================================================================
# 2. CiteCheckTests (story-cite-auditor/scripts/cite_check.pl)
# =====================================================================
sub seed_clean_cite_repo {
    my ($fx) = @_;
    fx_write($fx, 'manus/main.tex', "\\documentclass{stys/story}\n\\input{fronts/abstract}\n\\input{chaps/01_intro}\n\\input{chaps/02_related}\n\\input{backs/a_proofs}\n");
    fx_write($fx, 'manus/main-zh.tex', "\\documentclass[zh,biblatex]{stys/story}\n\\input{fronts/abstract-zh}\n");
    fx_write($fx, 'manus/fronts/abstract.tex', "Abstract cites \\autocite{2021_CLIP_Radford}.\n");
    fx_write($fx, 'manus/fronts/abstract-zh.tex',
        "本文在视觉分割任务中参考了\\parencite{2021_CLIP_Radford}的方法。\n后续实验见\\textcite{2023_SAM_Kirillov}。\n");
    fx_write($fx, 'manus/chaps/01_intro.tex', <<'TEX');
% \cite{commented_ghost}
\citestyle{gb7714-2015}
\citesetup{}
\citetext{see overview}
Vision encoders \citep[see][p.~3]{2021_CLIP_Radford, 2023_SAM_Kirillov} work well.
Biblatex forms \footcite{2021_CLIP_Radford}, \fullcite{2023_SAM_Kirillov}, \supercite{2021_CLIP_Radford}, and \smartcite{2023_SAM_Kirillov} parse cleanly.
Multi-cite \parencites(See)(all)[p.~1]{2021_CLIP_Radford}[p.~2]{2024_Imported_Doe} and \cites{2021_CLIP_Radford}{2023_SAM_Kirillov} and \textcites{2023_SAM_Kirillov}{2024_Imported_Doe} and \autocites{2021_CLIP_Radford}{2024_Imported_Doe}.
Line break \\cite{not_a_citation} stays literal, while 50\% \citet*{2021_CLIP_Radford} is cited.
\nocite{2022_Mask_Cheng}
\nocite{*}
\input{tabs/01_compare}
TEX
    fx_write($fx, 'manus/chaps/02_related.tex',
        "Multiline citation \\citealt{\n  2023_SAM_Kirillov,\n  2024_Imported_Doe\n} builds on masks.\n");
    fx_write($fx, 'manus/backs/a_proofs.tex',
        "Appendix proof cites \\textcite{2023_SAM_Kirillov}.\n");
    fx_write($fx, 'manus/tabs/01_compare.tex',
        "\\begin{table}\\caption{Compared with \\citeauthor{2021_CLIP_Radford}.}\\label{tab:cmp}\\end{table}\n");
    fx_write($fx, 'manus/stys/story.sty', "% \\cite{should_never_scan}\n\\newcommand{\\foo}{\\cite{sty_ghost}}\n");
    fx_write($fx, 'manus/bibs/reference.bib', <<'BIB');
@string{icml = {ICML}}
@preamble{"ok"}
@comment{ignored entry}
@inproceedings{2021_CLIP_Radford,
  author = {Alec Radford},
  title = {Learning Transferable Visual Models},
  booktitle = icml,
  year = {2021},
  doi = {10.1000/clip}
}
@inproceedings{2023_SAM_Kirillov,
  author = {Alexander Kirillov},
  title = {Segment Anything},
  booktitle = {ICCV},
  year = {2023},
  doi = {10.1000/sam}
}
@article{2022_Mask_Cheng,
  author = {Bowen Cheng},
  title = {Mask2Former},
  journal = {CVPR},
  year = {2022}
}
@inproceedings{2024_Imported_Doe,
  author = {Jane Doe},
  title = {Imported Method},
  booktitle = {NeurIPS},
  year = {2024}
}
BIB
    # STORY canonical refs_index.md columns (`Bibkey | Work | Reading note | Used in chapters | Verification status`)
    fx_write($fx, 'notes/refs/refs_index.md',
        "---\nupdated: 2026-08-01\n---\n"
      . "| Bibkey | Work | Reading note | Used in chapters | Verification status |\n"
      . "| --- | --- | --- | --- | --- |\n"
      . "| `2021_CLIP_Radford` | CLIP | [CLIP.md](CLIP.md) | manus/chaps/01_intro.tex | content-verified |\n");
    fx_write($fx, 'notes/refs/CLIP.md', "---\ntitle: CLIP\nbibkey: 2021_CLIP_Radford\n---\n## Citable facts\n- Zero-shot.\n");
    # STORY bullet-style reading note (`- Bibkey: ...`)
    fx_write($fx, 'notes/refs/SAM.md', "# Segment Anything\n- Bibkey: 2023_SAM_Kirillov\n- Summary: Promptable segmentation.\n");
    my $imp = fx_write($fx, 'mates/proj/metds/refs/Imported.md',
        "---\ntitle: Imported\nbibkey: 2024_Imported_Doe\ndepth: method-and-results\n---\n## Citable facts\n- Fact.\n");
    my $imp_sha = sha256_hex(read_bytes($imp));
    fx_write($fx, 'mates/MANIFEST.md', "# Manifest\n\n## proj/metds/refs/Imported.md\n- source-type: star\n- sha256: $imp_sha\n");
}

sub cite_test_clean_scan_natbib_biblatex_and_zh {
    my $fx = new_fx();
    seed_clean_cite_repo($fx);
    my $res = fx_run_pl($fx, $CITE_CHECK, ['scan']);
    assert_num_eq($res->{rc}, 0, $res->{stdout} . $res->{stderr});
    assert_in('2021_CLIP_Radford (note=notes/refs/CLIP.md | origin=notes/refs (refs_index) | depth=native)', $res->{stdout});
    assert_in('2023_SAM_Kirillov (note=notes/refs/SAM.md | origin=notes/refs (frontmatter) | depth=native)', $res->{stdout});
    assert_in('2024_Imported_Doe (note=mates/proj/metds/refs/Imported.md | origin=mates (MANIFEST-registered) | depth=method-and-results)', $res->{stdout});
    assert_in('4 cited key(s), 4 bib entry/entries, 0 undefined, 0 uncited', $res->{stdout});
    assert_in('manus/fronts/abstract-zh.tex:1 (\parencite): 本文在视觉分割任务中参考了\parencite{2021_CLIP_Radford}的方法。', $res->{stdout});
    assert_in('manus/fronts/abstract-zh.tex:2 (\textcite): 后续实验见\textcite{2023_SAM_Kirillov}。', $res->{stdout});
    assert_in('manus/backs/a_proofs.tex:1 (\textcite):', $res->{stdout});
    assert_not_in('### gb7714-2015', $res->{stdout});
    assert_not_in('- gb7714-2015', $res->{stdout});
    assert_not_in('### see overview', $res->{stdout});
    assert_not_in('- see overview', $res->{stdout});
    assert_not_in('commented_ghost', $res->{stdout});
    assert_not_in('### not_a_citation', $res->{stdout});
    assert_not_in('sty_ghost', $res->{stdout});
    assert_in('\nocite{*}', $res->{stdout});
}

sub cite_test_chapter_alias_and_section_scoping {
    my $fx = new_fx();
    fx_write($fx, 'manus/chaps/01_intro.tex', "See \\tabref{tab:res} and \\chapref{chap:m}.\n");
    fx_write($fx, 'manus/chaps/02_method.tex', "\\label{chap:m} Method cites \\parencite{other_key}.\n");
    fx_write($fx, 'manus/tabs/01_res.tex',
        "\\begin{table}\\label{tab:res}\\caption{Uses \\parencite[see\n"
      . "  also][p.~2]{paren_key, % ignored_mid_cite\n"
      . "  concat_key}.}\\end{table}\n");
    fx_write($fx, 'manus/bibs/reference.bib', <<'BIB');
@string{cvpr = {CVPR}}
@inproceedings(paren_key,
  author = {Ada},
  title = {Paren Delimited},
  booktitle = cvpr # " Workshop",
  year = 2025
)
@article{concat_key,
  author = {Ben},
  title = {Concat Title},
  journal = {JMLR},
  year = {2024}
}
@article{other_key,
  author = {Cal},
  title = {Other Method},
  journal = {TPAMI},
  year = {2024}
}
BIB
    fx_write($fx, 'notes/refs/Paren.md',  "---\nbibkey: paren_key\n---\n");
    fx_write($fx, 'notes/refs/Concat.md', "---\nbibkey: concat_key\n---\n");
    fx_write($fx, 'notes/refs/Other.md',  "---\nbibkey: other_key\n---\n");

    # --chapter alias works identically to --section
    my $res_chap = fx_run_pl($fx, $CITE_CHECK, ['scan', '--chapter', 'manus/chaps/01_intro.tex']);
    assert_num_eq($res_chap->{rc}, 0, $res_chap->{stdout} . $res_chap->{stderr});
    assert_in('### paren_key', $res_chap->{stdout});
    assert_in('### concat_key', $res_chap->{stdout});
    assert_not_in('### other_key', $res_chap->{stdout});
    assert_not_in('ignored_mid_cite', $res_chap->{stdout});

    my $res_eq = fx_run_pl($fx, $CITE_CHECK, ['scan', '--chapter=manus/chaps/02_method.tex']);
    assert_num_eq($res_eq->{rc}, 0, $res_eq->{stdout} . $res_eq->{stderr});
    assert_in('### other_key', $res_eq->{stdout});
    assert_not_in('### paren_key', $res_eq->{stdout});
}

sub cite_test_unregistered_mates_and_shallow_depth {
    my $fx = new_fx();
    seed_clean_cite_repo($fx);
    fx_write($fx, 'mates/MANIFEST.md', "# Manifest\n");
    my $res = fx_run_pl($fx, $CITE_CHECK, ['scan']);
    assert_num_eq($res->{rc}, 2, $res->{stdout} . $res->{stderr});
    assert_in('2024_Imported_Doe (note=MISSING | depth=none)', $res->{stdout});

    # Shallow note detection
    seed_clean_cite_repo($fx);
    fx_write($fx, 'notes/refs/SAM.md', "---\ntitle: SAM\nbibkey: 2023_SAM_Kirillov\ndepth: abstract-and-intro\n---\n");
    my $res_sh = fx_run_pl($fx, $CITE_CHECK, ['scan', '--chapter', 'manus/chaps/02_related.tex']);
    assert_num_eq($res_sh->{rc}, 2, $res_sh->{stdout} . $res_sh->{stderr});
    assert_in('depth=abstract-and-intro', $res_sh->{stdout});
}

sub cite_test_bib_hygiene_en_zh_and_extra_bib {
    my $fx = new_fx();
    fx_write($fx, 'manus/chaps/01_intro.tex', "See \\cite{dup_key, arx2025, undef_key, zh_a, zh_b, extra_k}.\n");
    fx_write($fx, 'manus/bibs/reference.bib', <<'BIB');
% src: https://api.crossref.org/works/1?mailto=a@b.com
@article{dup_key,
  author = {Alice},
  title = {Exact Same Title!},
  year = {2024},
  doi = {https://doi.org/10.1000/ABC}
}
@article{dup_key,
  author = {Alice},
  title = {Exact {Same} Title},
  journal = {TPAMI},
  year = {2024},
  doi = {10.1000/abc}
}
@article{zh_a,
  author = {张三},
  title = {基于深度学习的医学图像分割方法！},
  journal = {计算机学报},
  year = {2025}
}
@article{zh_b,
  author = {李四},
  title = {基于深度学习的医学图像分割方法},
  journal = {软件学报},
  year = {2025}
}
@misc{arx2025,
  author = {Bob},
  title = {Preprint Paper},
  year = {2025},
  eprint = {2501.00001},
  archivePrefix = {arXiv}
}
@inproceedings{uncited_entry,
  author = {Carol},
  title = {Unused Work},
  booktitle = {CVPR},
  year = {2023}
}
%% Needs manual check — 1 paper
% "Preprint Paper" — overlaps active entry
BIB
    fx_write($fx, 'manus/bibs/extra.bib',
        "\@article{extra_k, author={Dan}, title={Extra Bib Entry}, journal={JMLR}, year={2025}}\n");
    fx_write($fx, 'notes/refs/refs_index.md',
        "| Bibkey | Reading note |\n|---|---|\n| `extra_k` | [Missing.md](Missing.md) |\n");

    my $res = fx_run_pl($fx, $CITE_CHECK, ['scan']);
    assert_num_eq($res->{rc}, 2, $res->{stdout} . $res->{stderr});
    for my $m (
        '- undef_key:',
        '- uncited_entry',
        '[duplicate-key] dup_key',
        "[duplicate-title] 'exact same title'",
        "[duplicate-title] '基于深度学习的医学图像分割方法'",
        '[duplicate-doi]',
        '[missing-required-fields] dup_key',
        '[at-in-comment]',
        '[manual-check-overlap]',
        '[broken-note-link] extra_k',
        '- arx2025 (@misc',
    ) {
        assert_in($m, $res->{stdout});
    }
    assert_not_in('- extra_k:', $res->{stdout});
}

sub cite_test_snapshot_check_and_fifo_fail_fast {
    my $fx = new_fx();
    seed_clean_cite_repo($fx);
    my $snap = fx_run_pl($fx, $CITE_CHECK, ['snapshot']);
    assert_num_eq($snap->{rc}, 0, $snap->{stdout} . $snap->{stderr});
    (my $digest_line = $snap->{stdout}) =~ s/\s+\z//;
    assert_regex($digest_line, qr/^inputs_sha256: v1:[0-9a-f]{64}$/);

    my $r_cur   = fx_write($fx, 'wkdrs/reports/CITES_2026-08-02.md', "---\nscope: all\n$digest_line\n---\nOK\n");
    my $r_stale = fx_write($fx, 'wkdrs/reports/CITES_2026-08-01.md', "---\nscope: all\ninputs_sha256: v1:" . ('0' x 64) . "\n---\nOld\n");
    assert_num_eq(fx_run_pl($fx, $CITE_CHECK, ['check', $r_cur])->{rc}, 0);
    my $chk_all = fx_run_pl($fx, $CITE_CHECK, ['check', '--has-current-all']);
    assert_num_eq($chk_all->{rc}, 0, $chk_all->{stdout} . $chk_all->{stderr});
    assert_in('has-current-all: yes', $chk_all->{stdout});

    # Mutate mates note with mtime restored -> stale
    unlink $r_stale;
    my $imp = "$fx->{thesis}/mates/proj/metds/refs/Imported.md";
    my @st  = stat($imp);
    write_text($imp, "---\nbibkey: 2024_Imported_Doe\n---\nChanged!\n");
    utime($st[8], $st[9], $imp);
    my $chk_mut = fx_run_pl($fx, $CITE_CHECK, ['check']);
    assert_num_eq($chk_mut->{rc}, 2, $chk_mut->{stdout} . $chk_mut->{stderr});
    assert_in(': stale', $chk_mut->{stdout});

    # FIFO fail-fast
    my $bib = "$fx->{thesis}/manus/bibs/reference.bib";
    unlink $bib;
    mkfifo($bib, 0600) or die "mkfifo: $!\n";
    my $r_fifo = fx_run_pl($fx, $CITE_CHECK, ['scan'], timeout => 10);
    assert_num_eq($r_fifo->{rc}, 1, $r_fifo->{stdout} . $r_fifo->{stderr});
    unlink $bib;
    write_text($bib, '');

    # Escaping symlink fail-fast
    my $ext = write_text("$fx->{base}/ext.tex", "\\cite{x}\n");
    my $esc = "$fx->{thesis}/manus/chaps/09_esc.tex";
    symlink($ext, $esc) or die "symlink: $!\n";
    my $r_esc = fx_run_pl($fx, $CITE_CHECK, ['snapshot']);
    assert_num_eq($r_esc->{rc}, 1, $r_esc->{stdout} . $r_esc->{stderr});
    unlink $esc;

    # Manifest traversal fail-fast
    fx_write($fx, 'mates/MANIFEST.md', "# Manifest\n\n## ../escape.md\n- sha256: deadbeef\n");
    assert_num_eq(fx_run_pl($fx, $CITE_CHECK, ['snapshot'])->{rc}, 1);
}

# =====================================================================
# 3. CheckConservationTests (story-copy-editor/scripts/check_conservation.pl)
# =====================================================================
sub cons_test_conserved_en_zh_prose_and_cite_swap {
    my $fx = new_fx();
    my $before = fx_write($fx, 'manus/chaps/01_intro.tex', <<'TEX');
% src: mates/exp/res.md#tab1
Our method achieves 54.6 mIoU (+1.3) at \$5 cost with $x_i + 1$ as in \citep{2021_CLIP_Radford}.
在2026年实验中，模型准确率提升3.2\%，最终达到95.4\%，详见\chapref{chap:method}与\appref{app:proofs}。
Also see \Chapref{chap:method}, \Appref{app:proofs}, \figref{fig:arch}, and \algref{alg:train}{ln:step} \todo{add runtime}.
\parencites[p.~1]{k1}[p.~2]{k2}
$$ z = a + b $$
\begin{equation*}
y = W x + b \label{eq:lin}
\end{equation*}
TEX
    my $after = fx_write($fx, 'manus/chaps/01_intro_after.tex', <<'TEX');
Details appear in \Chapref{chap:method}, \Appref{app:proofs}, \figref{fig:arch}, and \algref{alg:train}{ln:step} \todo{add runtime}.
% src: mates/exp/res.md#tab1
Following \textcite{2021_CLIP_Radford}, our approach attains 54.6 mIoU (+1.3) for \$5 using $x_i + 1$.
参考\chapref{chap:method}与\appref{app:proofs}，2026年评测表明准确率达到95.4\%（提升3.2\%）。
\textcites[p.~1]{k1}[p.~2]{k2}
$$ z = a + b $$
\begin{equation*}
y = W x + b \label{eq:lin}
\end{equation*}
TEX
    my $res = fx_run_pl($fx, $CONSERVATION, [$before, $after]);
    assert_num_eq($res->{rc}, 0, $res->{stdout} . $res->{stderr});
}

sub cons_test_detects_all_protected_en_zh_violations {
    my $fx = new_fx();
    my $base_tex = <<'TEX';
% src: mates/exp/res.md#tab1
We reach 54.6 mIoU using $x + 1$, $$p = q$$, and \[a = b\] in \parencite{k1}, \parencites{m1}{m2}.
2026年准确率提升3.2\%，达到95.4\%，见\chapref{chap:m}、\appref{app:a}、\Chapref{chap:m}、\Appref{app:a}、\ref{sec:m}、\algref{alg:a}{ln:1}。
\begin{align*} z &= 2 \label{eq:z} \end{align*}
Pending \todo{import delta}.
TEX
    my @cases = (
        ['en-numeric',    sub { my $s = shift; $s =~ s/54\.6/54.7/; $s },                                      'numeric tokens'],
        ['zh-pct',        sub { my $s = shift; $s =~ s/3\.2/3.5/; $s },                                        'numeric tokens'],
        ['zh-year',       sub { my $s = shift; $s =~ s/2026年/2025年/; $s },                                    'numeric tokens'],
        ['zh-acc',        sub { my $s = shift; $s =~ s/95\.4/95.8/; $s },                                      'numeric tokens'],
        ['inline-math',   sub { my $s = shift; $s =~ s/\$x \+ 1\$/\$x + 2\$/; $s },                            'math spans'],
        ['dollar2-math',  sub { my $s = shift; $s =~ s/\$\$p = q\$\$/\$\$p = r\$\$/; $s },                     'math spans'],
        ['bracket-math',  sub { my $s = shift; $s =~ s/\\\[a = b\\\]/\\[a = c\\]/; $s },                       'math spans'],
        ['align-math',    sub { my $s = shift; $s =~ s/z &= 2/z &= 3/; $s },                                   'math spans'],
        ['cite-key',      sub { my $s = shift; $s =~ s/\\parencite\{k1\}/\\parencite{k2}/; $s },               'citation/ref/label keys'],
        ['multicite-key', sub { my $s = shift; $s =~ s/\\parencites\{m1\}\{m2\}/\\parencites{m1}{m3}/; $s },   'citation/ref/label keys'],
        ['cite-page-opt', sub { my $s = shift; $s =~ s/\\parencite\{k1\}/\\parencite[p.~12]{k1}/; $s },        'numeric tokens'],
        ['chapref-key',   sub { my $s = shift; $s =~ s/\\chapref\{chap:m\}/\\chapref{chap:n}/; $s },           'citation/ref/label keys'],
        ['appref-key',    sub { my $s = shift; $s =~ s/\\appref\{app:a\}/\\appref{app:b}/; $s },               'citation/ref/label keys'],
        ['Chapref-key',   sub { my $s = shift; $s =~ s/\\Chapref\{chap:m\}/\\Chapref{chap:x}/; $s },           'citation/ref/label keys'],
        ['Appref-key',    sub { my $s = shift; $s =~ s/\\Appref\{app:a\}/\\Appref{app:x}/; $s },               'citation/ref/label keys'],
        ['ref-key',       sub { my $s = shift; $s =~ s/\\ref\{sec:m\}/\\ref{sec:n}/; $s },                     'citation/ref/label keys'],
        ['algref-line',   sub { my $s = shift; $s =~ s/\\algref\{alg:a\}\{ln:1\}/\\algref{alg:a}{ln:2}/; $s }, 'citation/ref/label keys'],
        ['label-key',     sub { my $s = shift; $s =~ s/\\label\{eq:z\}/\\label{eq:w}/; $s },                   'citation/ref/label keys'],
        ['src-comment',   sub { my $s = shift; $s =~ s/#tab1/#tab2/; $s },                                     '% src: comment lines'],
        ['todo-arg',      sub { my $s = shift; $s =~ s/import delta/import gain/; $s },                        '\todo{...} markers'],
    );
    my $b = fx_write($fx, 'before.tex', $base_tex);
    for my $c (@cases) {
        my ($name, $mut_fn, $expected) = @$c;
        my $a   = fx_write($fx, "after_$name.tex", $mut_fn->($base_tex));
        my $res = fx_run_pl($fx, $CONSERVATION, [$b, $a]);
        assert_num_eq($res->{rc}, 2, "case=$name " . $res->{stdout} . $res->{stderr});
        assert_in($expected, $res->{stdout}, "case=$name");
    }
}

sub cons_test_float_body_preservation_and_git_mode {
    my $fx = new_fx();
    my $table_before = <<'TEX';
\begin{table}[t]
\caption{Main results.
% src: mates/exp/res.md#t1
Our method gets 54.6 mIoU.}
\label{tab:main}
\begin{tabular}{lc}
OVSeg & 53.3 \\ % src: mates/exp/res.md#t1
Ours & 54.6 \\[2pt] % src: mates/exp/res.md#t1
\end{tabular}
\end{table}
TEX
    (my $table_caption_edit = $table_before) =~ s/Our method gets 54\.6 mIoU\./Our model attains 54.6 mIoU./;
    (my $table_body_edit    = $table_before) =~ s/OVSeg & 53\.3/OV-Seg & 53.3/;

    my $p_orig = fx_write($fx, 'manus/tabs/04_main.tex',     $table_before);
    my $p_ok   = fx_write($fx, 'manus/tabs/04_main_ok.tex',  $table_caption_edit);
    my $p_bad  = fx_write($fx, 'manus/tabs/04_main_bad.tex', $table_body_edit);

    assert_num_eq(fx_run_pl($fx, $CONSERVATION, [$p_orig, $p_ok])->{rc}, 0);
    my $bad = fx_run_pl($fx, $CONSERVATION, [$p_orig, $p_bad]);
    assert_num_eq($bad->{rc}, 2, $bad->{stdout} . $bad->{stderr});
    assert_in('non-\caption lines are not byte-identical', $bad->{stdout});

    # --git mode across manus/fronts, manus/chaps, manus/backs, manus/tabs
    fx_git($fx, ['init', '-q']);
    my $front = fx_write($fx, 'manus/fronts/abstract.tex', "Abstract reports 95.4\\% accuracy.\n");
    my $chap  = fx_write($fx, 'manus/chaps/01_intro.tex', "We achieve 54.6 mIoU \\citep{k1}.\n");
    my $back  = fx_write($fx, 'manus/backs/a_proofs.tex', "Proof holds for 10--20 steps on ResNet-50.\n");
    my $tab   = fx_write($fx, 'manus/tabs/04_main.tex', "\\begin{table}\\caption{Gain is 1.2.}\\label{tab:m}\nA & 1.2 \\\\\n\\end{table}\n");
    fx_git($fx, ['add', '--', 'manus/fronts/abstract.tex', 'manus/chaps/01_intro.tex', 'manus/backs/a_proofs.tex', 'manus/tabs/04_main.tex']);
    fx_git($fx, ['commit', '-qm', 'init']);

    write_text($front, "This thesis reports 95.4\\% accuracy.\n");
    write_text($chap,  "Our approach achieves 54.6 mIoU \\citet{k1}.\n");
    write_text($back,  "The derivation holds across 10--20 steps for ResNet-50.\n");
    my $ok_git = fx_run_pl($fx, $CONSERVATION, ['--git']);
    assert_num_eq($ok_git->{rc}, 0, $ok_git->{stdout} . $ok_git->{stderr});

    # Break table body -> caught by --git
    write_text($tab, "\\begin{table}\\caption{Gain is 1.2.}\\label{tab:m}\nB & 1.2 \\\\\n\\end{table}\n");
    my $bad_git = fx_run_pl($fx, $CONSERVATION, ['--git']);
    assert_num_eq($bad_git->{rc}, 2, $bad_git->{stdout} . $bad_git->{stderr});
    assert_in('manus/tabs/04_main.tex', $bad_git->{stdout});
}

sub cons_test_duplicate_numbers_and_fifo {
    my $fx     = new_fx();
    my $b      = fx_write($fx, 'b.tex', "Scores are 54.6 and 54.6 on ResNet-50.\n");
    my $a_drop = fx_write($fx, 'a_drop.tex', "Score is 54.6 on ResNet-50.\n");
    my $r1     = fx_run_pl($fx, $CONSERVATION, [$b, $a_drop]);
    assert_num_eq($r1->{rc}, 2, $r1->{stdout} . $r1->{stderr});
    assert_in('- 54.6', $r1->{stdout});

    my $fifo = "$fx->{thesis}/p.tex";
    mkfifo($fifo, 0600) or die "mkfifo: $!\n";
    my $a   = fx_write($fx, 'a.tex', "Clean.\n");
    my $res = fx_run_pl($fx, $CONSERVATION, [$fifo, $a], timeout => 10);
    assert_num_eq($res->{rc}, 1, $res->{stdout} . $res->{stderr});
}

# =====================================================================
# 4. StyleMetricsTests (story-copy-editor/scripts/style_metrics.pl)
# =====================================================================
sub style_test_en_metrics_default_dirs_and_never_canon {
    my $fx = new_fx();
    fx_write($fx, 'degree/profile.tex', "% degree_level: doctoral\n% dissertation_language: en\n");
    fx_write($fx, 'notes/style.md', <<'MD');
---
updated: 2026-08-01
---
## Dials
| Dial | Setting | Notes |
|---|---|---|
| sentence length | short | |
| voice | active, first-person plural | |

## Never
| Never | Use instead |
|---|---|
| Never before | rarely |
| novel | drop |
| delve into | examine |
MD
    fx_write($fx, 'notes/notation.md', <<'MD');
---
updated: 2026-08-01
---
## Terminology canon
| Use | Never | Notes |
|---|---|---|
| bounding box | bbox, bounding-box | |
MD
    my $front = fx_write($fx, 'manus/fronts/abstract.tex', "We present a concise thesis summary.\n");
    my $chap1 = fx_write($fx, 'manus/chaps/01_intro.tex', <<'TEX');
% \parahead{Commented} \begin{itemize} \begin{equation} delve into bbox Never before
\chapter{Introduction}
\parahead{Setup.} We train models fast.
\item Our loss improves recall.
The value $a + b = c$ matches \parencite{us2024_NovelNet_Lee} in \chapref{chap:novel} and \appref{app:novel}.
However, it seems this works.
TEX
    my $back1 = fx_write($fx, 'manus/backs/a_proofs.tex',
        "Never before has a bbox looked so novel.\n\\begin{equation}\nx = 1\n\\end{equation}\n");

    my $r1 = fx_run_pl($fx, $STYLE_METRICS, [$chap1]);
    assert_num_eq($r1->{rc}, 0, $r1->{stdout} . $r1->{stderr});
    assert_in('Language: en (degree/profile.tex)', $r1->{stdout});
    assert_in('Prose lines measured: 4', $r1->{stdout});
    assert_in('50.0 per 100 sentences (2/4 we/our/us)', $r1->{stdout});
    assert_in('25.0 per 100 sentences (1/4 hedged sentences)', $r1->{stdout});
    assert_in('25.0 per 100 sentences (1/4 explicit connectives', $r1->{stdout});
    assert_in('\parahead=1, lists=0', $r1->{stdout});
    assert_in('not measured per page — scoped run', $r1->{stdout});

    my $bindir = fx_make_stub_bin($fx, 'pdfinfo', "echo \"Pages:          4\"\n");
    fx_write($fx, 'wkdrs/builds/main.pdf', "%PDF-1.4\n");
    my %env = (%{ $fx->{env} }, PATH => "$bindir:" . ($fx->{env}{PATH} // ''));
    my $r_all = fx_run_pl($fx, $STYLE_METRICS, [], env => \%env);
    assert_num_eq($r_all->{rc}, 2, $r_all->{stdout} . $r_all->{stderr});
    assert_in('manus/fronts/abstract.tex, manus/chaps/01_intro.tex, manus/backs/a_proofs.tex', $r_all->{stdout});
    assert_in('"Never before"', $r_all->{stdout});
    assert_in('"novel"', $r_all->{stdout});
    assert_in('"bbox"', $r_all->{stdout});
    assert_in('0.25 per page (1 display-math env(s) / 4 page(s)', $r_all->{stdout});
    assert_not_in('"delve into"', $r_all->{stdout});
    my (undef, $never_part) = split /## Never violations/, $r_all->{stdout}, 2;
    assert_not_in('01_intro.tex', $never_part);
    assert_true(-e $front && -e $back1);
}

sub style_test_zh_mode_skips_en_dials_and_enforces_never_and_canon {
    my $fx = new_fx();
    fx_write($fx, 'degree/profile.tex', "% degree_level: master\n% dissertation_language: zh\n");
    fx_write($fx, 'notes/style.md', <<'MD');
## Never
| Never | Use instead |
|---|---|
| 深入探索 | 分析 |
| 颠覆性 | 省略 |
MD
    fx_write($fx, 'notes/notation.md', <<'MD');
## Terminology canon
| Use | Never | Notes |
|---|---|---|
| 边界框 | bbox，锚框、bounding-box | |
MD
    my $zh_clean = fx_write($fx, 'manus/chaps/01_intro.tex', <<'TEX');
\chapter{绪论}
% 深入探索 bbox
本文分析了医学图像边界框检测中的关键误差来源，见\chapref{chap:bbox}。
\begin{equation}
y = W x + b
\end{equation}
TEX
    my $bindir = fx_make_stub_bin($fx, 'pdfinfo', "echo \"Pages:          2\"\n");
    fx_write($fx, 'wkdrs/builds/main-zh.pdf', "%PDF-1.4\n");
    my %env = (%{ $fx->{env} }, PATH => "$bindir:" . ($fx->{env}{PATH} // ''));

    my $r_clean = fx_run_pl($fx, $STYLE_METRICS, [], env => \%env);
    assert_num_eq($r_clean->{rc}, 0, $r_clean->{stdout} . $r_clean->{stderr});
    assert_in('Language: zh (degree/profile.tex)', $r_clean->{stdout});
    assert_in('EN prose-length metrics', $r_clean->{stdout});
    assert_in('skipped in zh mode', $r_clean->{stdout});
    assert_not_in('median ', $r_clean->{stdout});
    assert_in('0.50 per page (1 display-math env(s) / 2 page(s) in wkdrs/builds/main-zh.pdf)', $r_clean->{stdout});

    # Now add a ZH chapter containing both Chinese and ASCII Never/Terminology violations
    my $zh_bad = fx_write($fx, 'manus/chaps/02_method.tex',
        "本文深入探索了基于bbox和锚框的检测模型。\n");
    my $r_bad = fx_run_pl($fx, $STYLE_METRICS, [$zh_bad], env => \%env);
    assert_num_eq($r_bad->{rc}, 2, $r_bad->{stdout} . $r_bad->{stderr});
    assert_in('skipped in zh mode', $r_bad->{stdout});
    assert_in('"深入探索"', $r_bad->{stdout});
    assert_in('"bbox"', $r_bad->{stdout});
    assert_in('"锚框"', $r_bad->{stdout});
    assert_true(-e $zh_clean);

    # Without degree/profile.tex, CJK content fallback detects zh automatically
    unlink "$fx->{thesis}/degree/profile.tex";
    my $r_fb = fx_run_pl($fx, $STYLE_METRICS, [$zh_clean]);
    assert_num_eq($r_fb->{rc}, 0, $r_fb->{stdout} . $r_fb->{stderr});
    assert_in('Language: zh (CJK content fallback)', $r_fb->{stdout});
    assert_in('skipped in zh mode', $r_fb->{stdout});

    # --lang override works in both directions and rejects invalid values
    my $r_ov = fx_run_pl($fx, $STYLE_METRICS, ['--lang', 'en', $zh_clean]);
    assert_num_eq($r_ov->{rc}, 0, $r_ov->{stdout} . $r_ov->{stderr});
    assert_in('Language: en (--lang)', $r_ov->{stdout});
    assert_num_eq(fx_run_pl($fx, $STYLE_METRICS, ['--lang', 'fr', $zh_clean])->{rc}, 2);
}

sub style_test_edge_cases_and_fifo {
    my $fx = new_fx();
    my $skel = fx_write($fx, 'manus/chaps/01_skel.tex', <<'TEX');
\chapter{Introduction}
\todo{Draft intro.}
\[ a + b = c \]
$$ d = e $$
\begin{itemize}\end{itemize}
\begin{enumerate}\end{enumerate}
TEX
    my $r = fx_run_pl($fx, $STYLE_METRICS, [$skel]);
    assert_num_eq($r->{rc}, 0, $r->{stdout} . $r->{stderr});
    assert_in('not measured — 0 prose lines', $r->{stdout});
    assert_in('lists=2 (itemize=1, enumerate=1)', $r->{stdout});
    assert_in('2 display-math env(s)', $r->{stdout});

    my $bad_style = fx_run_pl($fx, $STYLE_METRICS, ['--style', 'notes/missing.md', $skel]);
    assert_num_eq($bad_style->{rc}, 1);

    my $fifo = "$fx->{thesis}/manus/chaps/02_fifo.tex";
    mkfifo($fifo, 0600) or die "mkfifo: $!\n";
    my $rf = fx_run_pl($fx, $STYLE_METRICS, [$fifo], timeout => 10);
    assert_num_eq($rf->{rc}, 1, $rf->{stdout} . $rf->{stderr});
}

# =====================================================================
# 5. AuditFigsTests (story-figs-designer/scripts/audit_figs.pl)
# =====================================================================
sub seed_clean_story_figs_2digit {
    my ($fx) = @_;
    my $bindir = fx_install_poppler_stubs($fx);
    $fx->{env}{PATH} = "$bindir:" . ($fx->{env}{PATH} // '');
    my $ev      = fx_write($fx, 'mates/exp/results.md', "# Results\nmIoU: 54.6\n");
    my $ev_sha  = sha256_hex(read_bytes($ev));
    my $imp_fig = fx_write_bytes($fx, 'mates/exp/ext_plot.pdf', "%PDF-1.4 ext\n");
    my $imp_sha = sha256_hex(read_bytes($imp_fig));
    fx_write($fx, 'mates/MANIFEST.md',
        "# Manifest\n\n## exp/results.md\n- sha256: $ev_sha\n\n## exp/ext_plot.pdf\n- sha256: $imp_sha\n");

    # Front-matter figure 00_teaser (.pptx + .map.md + .render.yml + .pdf)
    my $pptx = fx_write_bytes($fx, 'manus/figs/srcs/00_teaser.pptx', 'PK-pptx-v1');
    my $pdf1 = fx_write_bytes($fx, 'manus/figs/srcs/00_teaser.pdf',  '%PDF-1.4 teaser');
    fx_write($fx, 'manus/figs/srcs/00_teaser.map.md', "- Headline bar: % src: mates/exp/results.md#main sha256: $ev_sha\n");
    fx_write($fx, 'manus/figs/srcs/00_teaser.render.yml',
        "source_sha256: " . sha256_hex(read_bytes($pptx)) . "\n"
      . "output_sha256: " . sha256_hex(read_bytes($pdf1)) . "\n");
    fx_write($fx, 'manus/figs/00_teaser.tex',
        "\\begin{figure}[htb]\n\\includegraphics{figs/srcs/00_teaser}\n% src: mates/exp/results.md#main\n\\caption{Teaser shows 54.6.}\\label{fig:teaser}\n\\end{figure}\n");

    # 2-digit chapter figure 03_curve (.py + .map.md + .render.yml + .pdf)
    my $py_src = fx_write($fx, 'manus/figs/srcs/03_curve.py', "# src: mates/exp/results.md#curve sha256: $ev_sha\nprint('plot')\n");
    my $pdf2   = fx_write_bytes($fx, 'manus/figs/srcs/03_curve.pdf', '%PDF-1.4 curve');
    fx_write($fx, 'manus/figs/srcs/03_curve.map.md', "- Curve data: % src: mates/exp/results.md#curve sha256: $ev_sha\n");
    fx_write($fx, 'manus/figs/srcs/03_curve.render.yml',
        "source_sha256: " . sha256_hex(read_bytes($py_src)) . "\n"
      . "output_sha256: " . sha256_hex(read_bytes($pdf2)) . "\n");
    fx_write($fx, 'manus/figs/03_curve.tex',
        "\\begin{figure}\\includegraphics{figs/srcs/03_curve}\\caption{Curve.}\\label{fig:curve}\\end{figure}\n");

    # Multi-file source directory 03_multi/
    fx_write($fx, 'manus/figs/srcs/03_multi/plot.py', "# src: mates/exp/results.md#multi sha256: $ev_sha\n");
    fx_write_bytes($fx, 'manus/figs/srcs/03_multi/panel.pdf', '%PDF-1.4 multi');
    fx_write($fx, 'manus/figs/srcs/03_multi/03_multi.map.md', "- Panel A: % src: mates/exp/results.md#multi sha256: $ev_sha\n");
    fx_write($fx, 'manus/figs/03_multi.tex',
        "\\begin{figure}\\includegraphics{figs/srcs/03_multi/panel.pdf}\\caption{Multi.}\\label{fig:multi}\\end{figure}\n");

    # Imported mates/ graphic 04_imported
    fx_write_bytes($fx, 'manus/figs/srcs/04_imported.pdf', "%PDF-1.4 ext\n");
    fx_write($fx, 'manus/figs/srcs/04_imported.map.md', "- External plot: % src: mates/exp/ext_plot.pdf sha256: $imp_sha\n");
    fx_write($fx, 'manus/figs/04_imported.tex',
        "\\begin{figure}\\includegraphics{figs/srcs/04_imported}\\caption{Imp.}\\label{fig:imp}\\end{figure}\n");

    # Letter back-matter appendix figure a_tree (.svg editable + graphic, no data evidence)
    fx_write($fx, 'manus/figs/srcs/a_tree.svg', "<svg></svg>\n");
    fx_write($fx, 'manus/figs/a_tree.tex',
        "\\begin{figure}\\includegraphics{figs/srcs/a_tree.svg}\\caption{Proof tree.}\\label{fig:tree}\\end{figure}\n");

    fx_write($fx, 'notes/outline.md', <<'MD');
---
updated: 2026-08-01
---
## Chapters
| Chapter | File | Purpose | Contributions | Claims | Status |
|---|---|---|---|---|---|
| 03 | `manus/chaps/03_method.tex` | Method | D001 | C001 | in-progress |
| 04 | `manus/chaps/04_experiments.tex` | Experiments | D001 | C002 | ready |
| A | `manus/backs/a_proofs.tex` | Proofs | D001 | none | ready |

## Figures
| ID | File | Purpose | Claims | Evidence | Chapter | Status |
|---|---|---|---|---|---|---|
| F001 | `manus/figs/00_teaser.tex` | Teaser | C001 | `mates/exp/results.md#main` | `manus/fronts/abstract.tex` | ready |
| F002 | `manus/figs/03_curve.tex` | Curve | C001 | `mates/exp/results.md#curve` | `manus/chaps/03_method.tex` | ready |
| F003 | `manus/figs/03_multi.tex` | Multi-panel | C001 | `mates/exp/results.md#multi` | `manus/chaps/03_method.tex` | in-progress |
| F004 | `manus/figs/04_imported.tex` | Imported | C002 | `mates/exp/ext_plot.pdf` | `manus/chaps/04_experiments.tex` | ready |
| F005 | `manus/figs/a_tree.tex` | Proof tree | none | none | `manus/backs/a_proofs.tex` | ready |
MD
    fx_write($fx, 'manus/main.tex', "\\input{fronts/abstract}\n\\input{chaps/03_method}\n\\input{chaps/04_experiments}\n\\input{backs/a_proofs}\n");
    fx_write($fx, 'manus/fronts/abstract.tex', "\\input{figs/00_teaser}\n");
    fx_write($fx, 'manus/chaps/03_method.tex', "\\input{figs/03_curve}\n\\input{figs/03_multi}\n");
    fx_write($fx, 'manus/chaps/04_experiments.tex', "\\input{figs/04_imported}\n");
    fx_write($fx, 'manus/backs/a_proofs.tex', "\\input{figs/a_tree}\n");
}

sub figs_test_clean_2digit_appendix_and_root_option {
    my $fx = new_fx();
    seed_clean_story_figs_2digit($fx);

    my $res = fx_run_pl($fx, $AUDIT_FIGS, []);
    assert_num_eq($res->{rc}, 0, $res->{stdout} . $res->{stderr});
    assert_in('0 finding(s)', $res->{stdout});

    # --root <dir> works from another working directory
    my $res_root = fx_run_pl($fx, $AUDIT_FIGS, ['--root', $fx->{thesis}], cwd => $fx->{base});
    assert_num_eq($res_root->{rc}, 0, $res_root->{stdout} . $res_root->{stderr});
    assert_in('0 finding(s)', $res_root->{stdout});
}

sub figs_test_clean_1digit_chapters_and_width_mismatch {
    my $fx = new_fx();
    my $bindir = fx_install_poppler_stubs($fx, bbox_xml => <<'XML');
<!DOCTYPE html><html><body><doc>
  <page width="412.0" height="240.0"><flow><block><line>
    <word xMin="20.0" yMin="20.0" xMax="60.0" yMax="30.5">Overview</word>
    <word xMin="66.0" yMin="20.0" xMax="76.0" yMax="30.5">1</word>
  </line></block></flow></page>
</doc></body></html>
XML
    $fx->{env}{PATH} = "$bindir:" . ($fx->{env}{PATH} // '');
    my $ev     = fx_write($fx, 'mates/exp/r.md', "val: 1\n");
    my $ev_sha = sha256_hex(read_bytes($ev));
    fx_write($fx, 'mates/MANIFEST.md', "# Manifest\n\n## exp/r.md\n- sha256: $ev_sha\n");

    fx_write($fx, 'manus/figs/srcs/0_hero.svg', "<svg/>\n");
    fx_write($fx, 'manus/figs/0_hero.tex', "\\begin{figure}\\includegraphics{figs/srcs/0_hero.svg}\\caption{Hero.}\\end{figure}\n");
    fx_write($fx, 'manus/figs/srcs/1_overview.py', "# src: mates/exp/r.md sha256: $ev_sha\n");
    fx_write_bytes($fx, 'manus/figs/srcs/1_overview.pdf', "%PDF-1.4\n");
    fx_write($fx, 'manus/figs/srcs/1_overview.map.md', "- Main: % src: mates/exp/r.md sha256: $ev_sha\n");
    fx_write($fx, 'manus/figs/1_overview.tex', "\\begin{figure}\\includegraphics{figs/srcs/1_overview}\\caption{Overview.}\\end{figure}\n");
    fx_write($fx, 'manus/figs/srcs/a_diag.drawio', "<mxfile/>\n");
    fx_write_bytes($fx, 'manus/figs/srcs/a_diag.pdf', "%PDF-1.4\n");
    fx_write($fx, 'manus/figs/a_diag.tex', "\\begin{figure}\\includegraphics{figs/srcs/a_diag}\\caption{Diag.}\\end{figure}\n");

    fx_write($fx, 'notes/outline.md', <<'MD');
## Chapters
| Chapter | File | Purpose | Contributions | Claims | Status |
|---|---|---|---|---|---|
| 1 | `manus/chaps/1_intro.tex` | Intro | D001 | C001 | ready |
| A | `manus/backs/a_proofs.tex` | Proofs | D001 | none | ready |

## Figures
| ID | File | Purpose | Claims | Evidence | Chapter | Status |
|---|---|---|---|---|---|---|
| F001 | `manus/figs/0_hero.tex` | Hero | none | none | `manus/fronts/abstract.tex` | ready |
| F002 | `manus/figs/1_overview.tex` | Overview | C001 | `mates/exp/r.md` | `manus/chaps/1_intro.tex` | ready |
| F003 | `manus/figs/a_diag.tex` | Diag | none | none | `manus/backs/a_proofs.tex` | ready |
MD
    fx_write($fx, 'manus/fronts/abstract.tex', "\\input{figs/0_hero}\n");
    fx_write($fx, 'manus/chaps/1_intro.tex', "\\input{figs/1_overview}\n");
    fx_write($fx, 'manus/backs/a_proofs.tex', "\\input{figs/a_diag}\n");

    my $ok = fx_run_pl($fx, $AUDIT_FIGS, []);
    assert_num_eq($ok->{rc}, 0, $ok->{stdout} . $ok->{stderr});
    assert_in('0 finding(s)', $ok->{stdout});

    # Using a 2-digit key `01_wrong` in a 1-digit chapter thesis is flagged
    my $outl = "$fx->{thesis}/notes/outline.md";
    write_text($outl, read_text($outl) . "| F004 | `manus/figs/01_wrong.tex` | Wrong width | none | none | `manus/chaps/1_intro.tex` | planned |\n");
    my $bad = fx_run_pl($fx, $AUDIT_FIGS, []);
    assert_num_eq($bad->{rc}, 2, $bad->{stdout} . $bad->{stderr});
    assert_in('[chapter-key-mismatch]', $bad->{stdout});
}

sub figs_test_detects_orphans_missing_map_tamper_unplanned_and_key_drift {
    my $fx = new_fx();
    seed_clean_story_figs_2digit($fx);

    # Orphan + unplanned graphic
    fx_write_bytes($fx, 'manus/figs/srcs/03_orphan.pdf', '%PDF-1.4 orphan');
    # Render source hash mismatch
    fx_write_bytes($fx, 'manus/figs/srcs/00_teaser.pptx', 'PK-pptx-v2-edited');
    # Evidence map sha mismatch & disk tamper
    fx_write($fx, 'manus/figs/srcs/03_curve.map.md', '- Curve: % src: mates/exp/results.md#curve sha256: ' . ('a' x 64) . "\n");
    fx_write($fx, 'mates/exp/results.md', "# Results\nmIoU: 99.9\n");
    # Missing .map.md on evidence-bearing figure
    unlink "$fx->{thesis}/manus/figs/srcs/04_imported.map.md";
    # Includer key mismatch + unplanned input + unplanned includegraphics
    fx_write($fx, 'manus/chaps/03_method.tex',
        "\\input{figs/03_curve}\n\\input{figs/03_multi}\n\\input{figs/a_tree}\n\\input{figs/03_ghost}\n\\includegraphics{figs/srcs/03_orphan}\n");
    # Chapter key mismatch + missing file + unregistered evidence
    my $outl = "$fx->{thesis}/notes/outline.md";
    write_text($outl, read_text($outl)
        . "| F006 | `manus/figs/03_wrong-chap.tex` | Wrong | C002 | `mates/exp/unreg.md` | `manus/chaps/04_experiments.tex` | in-progress |\n");

    my $res = fx_run_pl($fx, $AUDIT_FIGS, []);
    assert_num_eq($res->{rc}, 2, $res->{stdout} . $res->{stderr});
    for my $m (
        '[orphan-graphic]',
        '[unplanned-graphic]',
        '[render-source-hash-mismatch]',
        '[evidence-sha-mismatch]',
        '[tampered-evidence]',
        '[missing-evidence-map]',
        '[unplanned-input]',
        '[unplanned-includegraphics]',
        '[includer-key-mismatch]',
        '[chapter-key-mismatch]',
        '[unregistered-evidence]',
        '[missing-file]',
    ) {
        assert_in($m, $res->{stdout});
    }
}

sub figs_test_thesislogo_exemption {
    my $fx = new_fx();
    seed_clean_story_figs_2digit($fx);

    # Institutional emblem wired via \thesislogo in manus/main.tex or degree/profile.tex
    # has no outline row and no editable source, and must NOT be flagged as orphan/unplanned.
    fx_write_bytes($fx, 'manus/figs/srcs/00_school-logo.pdf', '%PDF-1.4 logo');
    fx_write_bytes($fx, 'manus/figs/srcs/00_dept-emblem.png', make_minimal_png(64, 64));
    fx_write($fx, 'manus/main.tex',
        "\\thesislogo[1.4cm]{00_school-logo}\n\\input{fronts/abstract}\n\\input{chaps/03_method}\n\\input{chaps/04_experiments}\n\\input{backs/a_proofs}\n");
    fx_write($fx, 'degree/profile.tex',
        "% degree_level: doctoral\n\\thesislogo{figs/srcs/00_dept-emblem.png}\n");

    my $ok = fx_run_pl($fx, $AUDIT_FIGS, []);
    assert_num_eq($ok->{rc}, 0, $ok->{stdout} . $ok->{stderr});
    assert_in('0 finding(s)', $ok->{stdout});

    # A graphic referenced only in a commented % \thesislogo{...} is NOT exempt.
    fx_write_bytes($fx, 'manus/figs/srcs/00_commented-logo.pdf', '%PDF-1.4 commented');
    fx_write($fx, 'degree/profile.tex',
        "% degree_level: doctoral\n\\thesislogo{figs/srcs/00_dept-emblem.png}\n% \\thesislogo{00_commented-logo}\n");

    my $bad = fx_run_pl($fx, $AUDIT_FIGS, []);
    assert_num_eq($bad->{rc}, 2, $bad->{stdout} . $bad->{stderr});
    assert_in('[orphan-graphic]',    $bad->{stdout});
    assert_in('[unplanned-graphic]', $bad->{stdout});
    assert_in('00_commented-logo',   $bad->{stdout});
}

sub figs_test_inactive_rows_and_fifo_escaping_symlink_fail_fast {
    my $fx = new_fx();
    seed_clean_story_figs_2digit($fx);
    my $outl = "$fx->{thesis}/notes/outline.md";
    write_text($outl, read_text($outl)
        . "| F006 | `manus/figs/03_future.tex` | Future | C001 | `mates/exp/results.md#f` | `manus/chaps/03_method.tex` | planned |\n"
        . "| F007 | `manus/figs/03_wait.tex` | Wait | C001 | `mates/exp/results.md#w` | `manus/chaps/03_method.tex` | blocked |\n"
        . "| F008 | `manus/figs/04_old.tex` | Old | none | none | `manus/chaps/04_experiments.tex` | retired |\n");
    assert_num_eq(fx_run_pl($fx, $AUDIT_FIGS, [])->{rc}, 0);

    # FIFO fail-fast
    my $fifo = "$fx->{thesis}/manus/figs/srcs/03_fifo.pdf";
    mkfifo($fifo, 0600) or die "mkfifo: $!\n";
    my $rf = fx_run_pl($fx, $AUDIT_FIGS, [], timeout => 10);
    assert_num_eq($rf->{rc}, 1, $rf->{stdout} . $rf->{stderr});
    unlink $fifo;

    # Escaping file symlink fail-fast
    my $ext = write_bytes("$fx->{base}/ext.pdf", "%PDF-1.4\n");
    my $esc = "$fx->{thesis}/manus/figs/srcs/03_esc.pdf";
    symlink($ext, $esc) or die "symlink: $!\n";
    my $re = fx_run_pl($fx, $AUDIT_FIGS, []);
    assert_num_eq($re->{rc}, 1, $re->{stdout} . $re->{stderr});
    unlink $esc;

    # Escaping directory symlink fail-fast
    my $ext_dir = "$fx->{base}/ext_dir";
    make_path($ext_dir);
    write_bytes("$ext_dir/p.pdf", "%PDF-1.4\n");
    my $esc_dir = "$fx->{thesis}/manus/figs/srcs/03_esc_dir";
    symlink($ext_dir, $esc_dir) or die "symlink: $!\n";
    my $rd = fx_run_pl($fx, $AUDIT_FIGS, []);
    assert_num_eq($rd->{rc}, 1, $rd->{stdout} . $rd->{stderr});
    unlink $esc_dir;

    # Broken symlink in manus/figs/ fail-fast
    my $brk = "$fx->{thesis}/manus/figs/03_broken.tex";
    symlink('/nonexistent/fig.tex', $brk) or die "symlink: $!\n";
    my $rb = fx_run_pl($fx, $AUDIT_FIGS, []);
    assert_num_eq($rb->{rc}, 1, $rb->{stdout} . $rb->{stderr});
    unlink $brk;
}

# =====================================================================
# 6. FigCheckTests (story-figs-designer/scripts/fig_check.pl)
# =====================================================================
sub figcheck_test_clean_and_graded_warnings {
    my $fx  = new_fx();
    my $pdf = fx_write_bytes($fx, 'manus/figs/srcs/03_arch.pdf', "%PDF-1.4 clean\n");
    my $src = fx_write($fx, 'mates/exp/res.md', "mIoU: 54.58\nRecall: 0.9421\n");

    # Clean PDF with rounded 54.6, x100 percentage 94.2%, small int 3, identifier ResNet50, halo text
    my $bindir = fx_install_poppler_stubs($fx, width => 412.0, height => 240.0, bbox_xml => <<'XML');
<!DOCTYPE html><html><body><doc>
  <page width="412.0" height="240.0">
    <flow><block>
      <line>
        <word xMin="20.0" yMin="20.0" xMax="80.0" yMax="30.2">ResNet50</word>
        <word xMin="86.0" yMin="20.0" xMax="120.0" yMax="30.2">54.6</word>
        <word xMin="126.0" yMin="20.0" xMax="165.0" yMax="30.2">94.2%</word>
        <word xMin="172.0" yMin="20.0" xMax="180.0" yMax="30.2">3</word>
        <word xMin="186.0" yMin="20.0" xMax="220.0" yMax="30.2">2026</word>
      </line>
      <line><word xMin="20.0" yMin="60.0" xMax="90.0" yMax="71.0">HaloLabel</word></line>
      <line><word xMin="20.0" yMin="60.0" xMax="90.0" yMax="71.0">HaloLabel</word></line>
    </block></flow>
  </page>
</doc></body></html>
XML
    my %env = (%{ $fx->{env} }, PATH => "$bindir:" . ($fx->{env}{PATH} // ''));
    my $ok = fx_run_pl($fx, $FIG_CHECK, [$pdf, '--width', '412', '--sources', $src, '--allow-numbers', '2026'], env => \%env);
    assert_num_eq($ok->{rc}, 0, $ok->{stdout} . $ok->{stderr});
    assert_in('0 error(s), 0 warning(s), 0 degraded', $ok->{stdout});

    # Near-floor type (8.2 pt for 9.0 floor), mild width drift (417 vs 412), and crowded touch (0.5 pt^2) -> WARN exit 0
    my $b_warn = fx_install_poppler_stubs($fx, width => 417.0, height => 240.0, bbox_xml => <<'XML');
<!DOCTYPE html><html><body><doc>
  <page width="417.0" height="240.0">
    <flow><block>
      <line><word xMin="20.0" yMin="20.0" xMax="60.0" yMax="28.2">SmallNote</word></line>
      <line><word xMin="20.0" yMin="50.0" xMax="60.0" yMax="60.0">TopWord</word></line>
      <line><word xMin="58.9" yMin="55.0" xMax="98.9" yMax="65.0">BotWord</word></line>
    </block></flow>
  </page>
</doc></body></html>
XML
    my %env_w = (%{ $fx->{env} }, PATH => "$b_warn:" . ($fx->{env}{PATH} // ''));
    my $rw = fx_run_pl($fx, $FIG_CHECK, [$pdf, '--width', '412'], env => \%env_w);
    assert_num_eq($rw->{rc}, 0, $rw->{stdout} . $rw->{stderr});
    assert_in('WARN  [pdf-width-drift]', $rw->{stdout});
    assert_in('WARN  [pdf-type-small]', $rw->{stdout});
    assert_in('WARN  [pdf-text-crowded]', $rw->{stdout});
    assert_in('0 error(s)', $rw->{stdout});

    # Defense slide floor override (--floor 14) turns 10pt text into hard [pdf-type-tiny]
    my $r_def = fx_run_pl($fx, $FIG_CHECK, [$pdf, '--floor', '14'], env => \%env_w);
    assert_num_eq($r_def->{rc}, 2, $r_def->{stdout} . $r_def->{stderr});
    assert_in('ERROR [pdf-type-tiny]', $r_def->{stdout});
}

sub figcheck_test_all_hard_findings_and_strays {
    my $fx  = new_fx();
    my $pdf = fx_write_bytes($fx, 'manus/figs/srcs/03_bad.pdf', "%PDF-1.4 bad\n");
    my $src = fx_write($fx, 'mates/exp/res.md', "mIoU: 54.6\n");

    my $fonts = join("\n",
        "Times-Roman                          Type 1            Standard         no  no  no      12  0",
        "BAAAAA+VeryLongCustomFontNameExceeding36Cols Type 3    Custom           yes yes yes      6  0",
        "[none]                               Type 3            Custom           yes no  no       9  0",
    );
    my $bindir = fx_install_poppler_stubs($fx, pages => 2, width => 250.0, height => 120.0, fonts => $fonts, bbox_xml => <<'XML');
<!DOCTYPE html><html><body><doc>
  <page width="250.0" height="120.0">
    <flow><block>
      <line><word xMin="20.0" yMin="20.0" xMax="60.0" yMax="25.5">TinyText</word></line>
      <line><word xMin="230.0" yMin="30.0" xMax="260.0" yMax="41.0">ClippedEdge</word></line>
      <line><word xMin="20.0" yMin="50.0" xMax="90.0" yMax="61.0">AlphaOne</word></line>
      <line><word xMin="30.0" yMin="52.0" xMax="100.0" yMax="63.0">BetaTwo</word></line>
      <line><word xMin="20.0" yMin="80.0" xMax="120.0" yMax="91.0">准确率99.1%</word></line>
      <line><word xMin="130.0" yMin="80.0" xMax="165.0" yMax="91.0">420</word></line>
    </block></flow>
  </page>
</doc></body></html>
XML
    my %env = (%{ $fx->{env} }, PATH => "$bindir:" . ($fx->{env}{PATH} // ''));
    my $res = fx_run_pl($fx, $FIG_CHECK, [$pdf, '--width', '412', '--sources', $src], env => \%env);
    assert_num_eq($res->{rc}, 2, $res->{stdout} . $res->{stderr});
    for my $tag (
        'ERROR [pdf-page-count]',
        'ERROR [pdf-width-severe]',
        'ERROR [pdf-font-unembedded]',
        'ERROR [pdf-font-type3]',
        'ERROR [pdf-type-tiny]',
        'ERROR [pdf-text-clipped]',
        'ERROR [pdf-text-overlap]',
        'ERROR [stray-number]',
    ) {
        assert_in($tag, $res->{stdout}, "missing $tag");
    }
    assert_in('99.1', $res->{stdout});
    assert_in('420',  $res->{stdout});

    # --no-strays suppresses [stray-number] while keeping print errors
    my $r_ns = fx_run_pl($fx, $FIG_CHECK, [$pdf, '--sources', $src, '--no-strays'], env => \%env);
    assert_num_eq($r_ns->{rc}, 2, $r_ns->{stdout} . $r_ns->{stderr});
    assert_not_in('[stray-number]', $r_ns->{stdout});
    assert_in('[pdf-font-type3]', $r_ns->{stdout});
}

sub figcheck_test_degraded_missing_poppler_zero_words_and_fifo {
    my $fx  = new_fx();
    my $pdf = fx_write_bytes($fx, 'manus/figs/srcs/03_deg.pdf', "%PDF-1.4 deg\n");

    # Empty PATH (no Poppler tools) -> exit 0 with explicit DEGRADED notes
    my %env_empty = (%{ $fx->{env} }, PATH => "$fx->{base}/emptybin");
    make_path("$fx->{base}/emptybin");
    my $r_deg = fx_run_pl($fx, $FIG_CHECK, [$pdf], env => \%env_empty);
    assert_num_eq($r_deg->{rc}, 0, $r_deg->{stdout} . $r_deg->{stderr});
    assert_in('DEGRADED pdfinfo not installed',   $r_deg->{stdout});
    assert_in('DEGRADED pdffonts not installed',  $r_deg->{stdout});
    assert_in('DEGRADED pdftotext not installed', $r_deg->{stdout});

    # 0 extracted words -> exit 0 with DEGRADED note
    my $b_zero = fx_install_poppler_stubs($fx, bbox_xml => '<html><body><doc><page width="412" height="240"></page></doc></body></html>');
    my %env_z  = (%{ $fx->{env} }, PATH => "$b_zero:" . ($fx->{env}{PATH} // ''));
    my $r_zero = fx_run_pl($fx, $FIG_CHECK, [$pdf], env => \%env_z);
    assert_num_eq($r_zero->{rc}, 0, $r_zero->{stdout} . $r_zero->{stderr});
    assert_in('DEGRADED pdftotext extracted 0 words', $r_zero->{stdout});

    # FIFO fail-fast -> exit 1
    my $fifo = "$fx->{thesis}/manus/figs/srcs/03_fifo.pdf";
    make_path(dirname($fifo));
    mkfifo($fifo, 0600) or die "mkfifo: $!\n";
    my $r_fifo = fx_run_pl($fx, $FIG_CHECK, [$fifo], timeout => 10);
    assert_num_eq($r_fifo->{rc}, 1, $r_fifo->{stdout} . $r_fifo->{stderr});
    unlink $fifo;
}

# =====================================================================
# 7. FigRenderTests (story-figs-designer/scripts/fig_render.pl)
# =====================================================================
sub figrender_test_sfnt_font_injection_html_cleanup_and_render_yml {
    my $fx = new_fx();
    my $font_dir = "$fx->{thesis}/mates/manual/fonts";
    make_path($font_dir);

    # Synthesize two minimal valid SFNT TTF binaries: UTF-16BE Bold Italic (ID 16) + MacRoman Normal (ID 1)
    write_bytes("$font_dir/MockSerif-BoldItalic.ttf", make_minimal_sfnt_ttf(
        weight       => 700,
        fs_selection => 1,
        names        => [
            [ 3, 1, 0x0409, 1,  encode('UTF-16BE', 'MockSerifBase') ],
            [ 3, 1, 0x0409, 16, encode('UTF-16BE', 'Mock Serif') ],
        ],
    ));
    write_bytes("$font_dir/MacSans-Regular.ttf", make_minimal_sfnt_ttf(
        weight       => 400,
        fs_selection => 0,
        names        => [
            [ 1, 0, 0, 1, 'MacSans' ],
        ],
    ));

    my $html = fx_write($fx, 'manus/figs/srcs/03_arch.html',
        "<!doctype html><html><head><meta charset=\"utf-8\"></head><body><svg></svg></body></html>\n");
    my $capture_html = "$fx->{base}/captured_injected.html";
    my $capture_ppm  = "$fx->{base}/captured_ppm.args";

    my $bindir = fx_install_poppler_stubs($fx, width => 412.0, height => 220.0);
    fx_make_stub_bin($fx, 'fake-chrome', <<"SH");
out_pdf=""
in_uri=""
for a in "\$@"; do
  case "\$a" in
    --print-to-pdf=*) out_pdf="\${a#--print-to-pdf=}" ;;
    file://*) in_uri="\$a" ;;
  esac
done
in_path="\${in_uri#file://}"
cp "\$in_path" "$capture_html"
printf '%%PDF-1.4 mock-rendered\\n' > "\$out_pdf"
SH
    fx_make_stub_bin($fx, 'pdftoppm', <<"SH");
printf '%s\\n' "\$*" > "$capture_ppm"
prefix="\${!#}"
printf '\\x89PNG\\r\\n\\x1a\\n' > "\${prefix}.png"
SH

    my %env = (
        %{ $fx->{env} },
        PATH   => "$bindir:" . ($fx->{env}{PATH} // ''),
        CHROME => "$bindir/fake-chrome",
    );
    my $out_pdf = "$fx->{thesis}/manus/figs/srcs/03_arch.pdf";
    my $out_yml = "$fx->{thesis}/manus/figs/srcs/03_arch.render.yml";
    my $res = fx_run_pl($fx, $FIG_RENDER,
        ['html', $html, $out_pdf, '--fonts', $font_dir, '--scale', '3', '--render-yml', $out_yml],
        env => \%env);
    assert_num_eq($res->{rc}, 0, $res->{stdout} . $res->{stderr});
    assert_true(-f $out_pdf, 'expected output PDF');
    assert_true(-f "$fx->{thesis}/manus/figs/srcs/03_arch.png", 'expected 3x PNG');
    assert_true(-f $out_yml, 'expected .render.yml');

    my $injected = read_text($capture_html);
    assert_in('@font-face{font-family:"Mock Serif";font-weight:700;font-style:italic;src:url("file://', $injected);
    assert_in('@font-face{font-family:"MacSans";font-weight:400;font-style:normal;src:url("file://', $injected);
    assert_in('-r 216', read_text($capture_ppm));

    # Temp sibling HTML must have been cleaned up
    opendir my $dh, "$fx->{thesis}/manus/figs/srcs" or die $!;
    my @leftover = grep { /^\.tmp\./ } readdir($dh);
    closedir $dh;
    assert_num_eq(scalar(@leftover), 0, "leftover temp html: @leftover");

    # Verify .render.yml hashes match source and output bytes
    my $yml = read_text($out_yml);
    assert_in('source_sha256: ' . sha256_hex(read_bytes($html)),    $yml);
    assert_in('output_sha256: ' . sha256_hex(read_bytes($out_pdf)), $yml);
    assert_in('renderer: chrome-headless', $yml);
}

sub figrender_test_measure_table_onpage_grid_and_missing_chrome {
    my $fx = new_fx();
    fx_write($fx, 'degree/profile.tex', "% dissertation_language: en\n\\title{T}\n");
    fx_write($fx, 'manus/main.tex', "% !TeX program = pdflatex\n\\documentclass{book}\n\\input{../degree/profile}\n\\begin{document}\n\\mainmatter\n\\input{chaps/01_intro}\n\\input{chaps/03_method}\n\\end{document}\n");
    fx_write($fx, 'manus/main-zh.tex', "% !TeX program = xelatex\n\\documentclass[zh]{ctexbook}\n\\input{../degree/profile}\n\\begin{document}\n\\end{document}\n");
    fx_write($fx, 'manus/chaps/01_intro.tex', "\\chapter{Intro}\n");
    fx_write($fx, 'manus/chaps/03_method.tex', "\\chapter{Method}\n\\input{figs/03_arch}\n");
    fx_write($fx, 'manus/figs/03_arch.tex', "\\begin{figure}\\includegraphics{figs/srcs/03_arch}\\caption{Arch.}\\label{fig:arch}\\end{figure}\n");
    my $tab_src = fx_write($fx, 'manus/tabs/03_res.tex',
        "\\begin{table}[t]\n\\caption{Caption with \\textbf{bold}.}\n\\label{tab:res}\n\\begin{tabular}{lc}\nA & 1 \\\\\n\\end{tabular}\n\\end{table}\n");

    my $log_capture = "$fx->{base}/latexmk.log";
    my $bindir = fx_install_poppler_stubs($fx, pages => 4, width => 320.0, height => 80.0);
    fx_make_stub_bin($fx, 'latexmk', <<"SH");
printf '%s\\n' "\$*" >> "$log_capture"
tex="\${!#}"
base="\${tex%.tex}"
if [[ "\$tex" == "__measure_probe.tex" ]]; then
  test -f ../degree/profile.tex || { echo "missing ../degree/profile.tex" >&2; exit 1; }
  if grep -q '\\[twocolumn\\]' "\$tex"; then
    echo "STORY_MEASURE: textwidth=487.82pt columnwidth=234.88pt" | tee "\${base}.log"
  else
    echo "STORY_MEASURE: textwidth=434.90pt columnwidth=434.90pt columns=1" | tee "\${base}.log"
  fi
  printf '%%PDF-1.4 measure\\n' > "\${base}.pdf"
elif [[ "\$tex" == "picture.tex" ]]; then
  grep -q '\\\\setbox0=\\\\vbox{\\\\hsize=320pt' "\$tex" || { echo "missing hsize" >&2; exit 1; }
  if grep -q '\\\\begin{table}' "\$tex" || grep -q '\\\\caption{' "\$tex"; then
    echo "table float was not unwrapped" >&2; exit 1
  fi
  printf '%%PDF-1.4 table\\n' > "picture.pdf"
else
  # onpage build: verify unrelated chapter was trimmed and physical page hook injected
  grep -q '% \\[onpage-trimmed\\] \\\\input{chaps/01_intro}' "\$tex" || { echo "chapter not trimmed" >&2; exit 1; }
  grep -q '\\\\storyOnPageMark{fig:arch}' figs/03_arch.tex || { echo "missing phys page mark" >&2; exit 1; }
  printf '\\\\newlabel{fig:arch}{{3.1}{1}}\\n\\\\storyonpage{fig:arch}{4}\\n' > "\${base}.aux"
  printf 'Output written\\n' > "\${base}.log"
  printf '%%PDF-1.4 onpage\\n' > "\${base}.pdf"
fi
SH
    my $ppm_args = "$fx->{base}/ppm.args";
    fx_make_stub_bin($fx, 'pdftoppm', <<"SH");
printf '%s\\n' "\$*" > "$ppm_args"
prefix="\${!#}"
printf '\\x89PNG\\r\\n\\x1a\\n' > "\${prefix}.png"
SH

    my %env = (%{ $fx->{env} }, PATH => "$bindir:" . ($fx->{env}{PATH} // ''));

    # 1. measure (1-col EN + ZH xelatex)
    my $m1 = fx_run_pl($fx, $FIG_RENDER, ['measure'], env => \%env);
    assert_num_eq($m1->{rc}, 0, $m1->{stdout} . $m1->{stderr});
    assert_in('textwidth_pt: 434.90',   $m1->{stdout});
    assert_in('columnwidth_pt: 434.90', $m1->{stdout});
    assert_in('columns: 1',             $m1->{stdout});
    assert_in('engine: pdflatex',       $m1->{stdout});

    my $m_zh = fx_run_pl($fx, $FIG_RENDER, ['measure', '--main', 'manus/main-zh.tex'], env => \%env);
    assert_num_eq($m_zh->{rc}, 0, $m_zh->{stdout} . $m_zh->{stderr});
    assert_in('engine: xelatex', $m_zh->{stdout});
    assert_in('-xelatex', read_text($log_capture));

    # 2. measure 2-column inference
    fx_write($fx, 'manus/main_2col.tex', "\\documentclass[twocolumn]{article}\n\\begin{document}\n\\end{document}\n");
    my $m2 = fx_run_pl($fx, $FIG_RENDER, ['measure', '--main', 'manus/main_2col.tex'], env => \%env);
    assert_num_eq($m2->{rc}, 0, $m2->{stdout} . $m2->{stderr});
    assert_in('textwidth_pt: 487.82',   $m2->{stdout});
    assert_in('columnwidth_pt: 234.88', $m2->{stdout});
    assert_in('columns: 2',             $m2->{stdout});

    # 3. table unwrapping & render
    my $tab_pdf = "$fx->{base}/tab_out.pdf";
    my $rt = fx_run_pl($fx, $FIG_RENDER, ['table', $tab_src, $tab_pdf, '--width', '320', '--main', 'manus/main-zh.tex'], env => \%env);
    assert_num_eq($rt->{rc}, 0, $rt->{stdout} . $rt->{stderr});
    assert_true(-f $tab_pdf, 'expected table PDF');
    assert_true(-f "$fx->{base}/tab_out.png", 'expected table PNG');

    # 4. onpage with --chapter trimming & physical page resolution (pdf page 4)
    my $asset_pdf = fx_write_bytes($fx, 'manus/figs/srcs/03_arch.pdf', "%PDF-1.4 new\n");
    my $onpage_png = "$fx->{base}/onpage.png";
    my $ro = fx_run_pl($fx, $FIG_RENDER,
        ['onpage', $asset_pdf, $onpage_png, '--label', 'fig:arch', '--chapter', 'manus/chaps/03_method.tex', '--dpi', '120'],
        env => \%env);
    assert_num_eq($ro->{rc}, 0, $ro->{stdout} . $ro->{stderr});
    assert_in('pdf page 4', $ro->{stdout});
    assert_in('-f 4 -l 4', read_text($ppm_args));
    assert_true(-f $onpage_png, 'expected onpage PNG');

    # 5. grid HTML assembly + pages subcommand
    my $grid_html_cap = "$fx->{base}/grid_captured.html";
    fx_make_stub_bin($fx, 'fake-chrome', <<"SH");
out_pdf=""
in_uri=""
for a in "\$@"; do
  case "\$a" in
    --print-to-pdf=*) out_pdf="\${a#--print-to-pdf=}" ;;
    file://*) in_uri="\$a" ;;
  esac
done
cp "\${in_uri#file://}" "$grid_html_cap"
printf '%%PDF-1.4 grid\\n' > "\$out_pdf"
SH
    my $img1 = write_bytes("$fx->{base}/a.png", make_minimal_png(400, 300));
    my $img2 = write_bytes("$fx->{base}/b.png", make_minimal_png(400, 200));
    my $sheet = "$fx->{base}/sheet.png";
    my %env_c = (%env, CHROME => "$bindir/fake-chrome");
    my $rg = fx_run_pl($fx, $FIG_RENDER, ['grid', $sheet, "Cand <1>=$img1", "Cand 2=$img2", '--per-row', '2', '--width', '1200'], env => \%env_c);
    assert_num_eq($rg->{rc}, 0, $rg->{stdout} . $rg->{stderr});
    assert_true(-f $sheet, 'expected grid sheet PNG');
    my $ghtml = read_text($grid_html_cap);
    assert_in('@page { size: 600.00pt', $ghtml);
    assert_in('Cand &lt;1&gt;', $ghtml);
    assert_in('Cand 2', $ghtml);

    my $pages_png = "$fx->{base}/pages.png";
    my $rp = fx_run_pl($fx, $FIG_RENDER, ['pages', $asset_pdf, $pages_png, '--range', '1-2', '--per-row', '2'], env => \%env_c);
    assert_num_eq($rp->{rc}, 0, $rp->{stdout} . $rp->{stderr});
    assert_true(-f $pages_png, 'expected pages contact sheet PNG');

    # 6. Graceful failure when Chrome is missing
    my $empty_bin = "$fx->{base}/nochrome_bin";
    make_path($empty_bin);
    my %env_nochrome = (
        %{ $fx->{env} },
        PATH                         => $empty_bin,
        FIG_RENDER_NO_DEFAULT_CHROME => '1',
    );
    delete $env_nochrome{CHROME};
    my $html_f = fx_write($fx, 'manus/figs/srcs/03_nc.html', "<html><body>hi</body></html>\n");
    my $r_nc = fx_run_pl($fx, $FIG_RENDER, ['html', $html_f, "$fx->{base}/nc.pdf"], env => \%env_nochrome);
    assert_num_eq($r_nc->{rc}, 1, $r_nc->{stdout} . $r_nc->{stderr});
    assert_in('No Chrome or Chromium found', $r_nc->{stderr});
}

# =====================================================================
# 8. AuditFigsHtmlAndPdfTests (audit_figs.pl HTML + fig_check integration)
# =====================================================================
sub auditfigs_test_html_render_yml_and_pdf_check_propagation {
    my $fx = new_fx();
    my $ev     = fx_write($fx, 'mates/exp/results.md', "# Results\nmIoU: 54.6\n");
    my $ev_sha = sha256_hex(read_bytes($ev));
    fx_write($fx, 'mates/MANIFEST.md', "# Manifest\n\n## exp/results.md\n- sha256: $ev_sha\n");

    # Visual design dials in notes/style.md (sets floor=10pt and slot width=412pt)
    fx_write($fx, 'notes/style.md', <<'MD');
---
updated: 2026-12-18
---
## Visual

### Visual dials
| Dial | Setting | Notes |
|---|---|---|
| min figure type | 10pt | thesis requirement |
| target slot widths | 1col=412pt | measured via fig_render.pl measure |
MD

    # Data figure F001 (.html + <!-- src: ... --> + .map.md + .render.yml + .pdf)
    my $html1 = fx_write($fx, 'manus/figs/srcs/03_plot.html',
        "<!-- src: mates/exp/results.md#main sha256: $ev_sha -->\n<html><body>54.6</body></html>\n");
    my $pdf1  = fx_write_bytes($fx, 'manus/figs/srcs/03_plot.pdf', "%PDF-1.4 plot\n");
    fx_write($fx, 'manus/figs/srcs/03_plot.map.md', "- Bar: % src: mates/exp/results.md#main sha256: $ev_sha\n");
    fx_write($fx, 'manus/figs/srcs/03_plot.render.yml',
        "source: 03_plot.html\noutput: 03_plot.pdf\n"
      . "source_sha256: " . sha256_hex(read_bytes($html1)) . "\n"
      . "output_sha256: " . sha256_hex(read_bytes($pdf1)) . "\n");
    fx_write($fx, 'manus/figs/03_plot.tex',
        "\\begin{figure}\\includegraphics{figs/srcs/03_plot}\\caption{Result 54.6.}\\label{fig:plot}\\end{figure}\n");

    # Pure conceptual diagram F002 (no mates/ data anchors -> must skip strays automatically!)
    my $html2 = fx_write($fx, 'manus/figs/srcs/03_concept.html', "<html><body>128 layers</body></html>\n");
    my $pdf2  = fx_write_bytes($fx, 'manus/figs/srcs/03_concept.pdf', "%PDF-1.4 concept\n");
    fx_write($fx, 'manus/figs/srcs/03_concept.render.yml',
        "source: 03_concept.html\noutput: 03_concept.pdf\n"
      . "source_sha256: " . sha256_hex(read_bytes($html2)) . "\n"
      . "output_sha256: " . sha256_hex(read_bytes($pdf2)) . "\n");
    fx_write($fx, 'manus/figs/03_concept.tex',
        "\\begin{figure}\\includegraphics{figs/srcs/03_concept}\\caption{Pipeline overview.}\\label{fig:concept}\\end{figure}\n");

    fx_write($fx, 'notes/outline.md', <<'MD');
## Chapters
| Chapter | File | Purpose | Status |
|---|---|---|---|
| 03 | `manus/chaps/03_method.tex` | Method | in-progress |

## Figures
| ID | File | Purpose | Claims | Evidence | Chapter | Status |
|---|---|---|---|---|---|---|
| F001 | `manus/figs/03_plot.tex` | Data plot | C001 | `mates/exp/results.md#main` | `manus/chaps/03_method.tex` | ready |
| F002 | `manus/figs/03_concept.tex` | Conceptual diagram | none | none | `manus/chaps/03_method.tex` | ready |
MD
    fx_write($fx, 'manus/chaps/03_method.tex', "\\input{figs/03_plot}\n\\input{figs/03_concept}\n");

    # Stub pdftotext prints "54.6" for 03_plot.pdf and "128" (unbacked number) for 03_concept.pdf
    my $bindir = fx_install_poppler_stubs($fx, width => 412.0, height => 220.0);
    fx_make_stub_bin($fx, 'pdftotext', <<'SH');
pdf="$2"
case "$pdf" in
  *03_concept.pdf)
    cat <<'EOF'
<html><body><doc><page width="412" height="220"><flow><block><line>
  <word xMin="20" yMin="20" xMax="60" yMax="31">128</word>
  <word xMin="66" yMin="20" xMax="120" yMax="31">layers</word>
</line></block></flow></page></doc></body></html>
EOF
    ;;
  *)
    cat <<'EOF'
<html><body><doc><page width="412" height="220"><flow><block><line>
  <word xMin="20" yMin="20" xMax="60" yMax="31">Ours</word>
  <word xMin="66" yMin="20" xMax="95" yMax="31">54.6</word>
</line></block></flow></page></doc></body></html>
EOF
    ;;
esac
SH
    my %env = (%{ $fx->{env} }, PATH => "$bindir:" . ($fx->{env}{PATH} // ''));

    # Clean pass: F001 passes strays (54.6 in mates/), F002 skips strays (conceptual diagram)
    my $ok = fx_run_pl($fx, $AUDIT_FIGS, [], env => \%env);
    assert_num_eq($ok->{rc}, 0, $ok->{stdout} . $ok->{stderr});
    assert_in('0 finding(s)', $ok->{stdout});

    # Mutate HTML source -> .render.yml hash mismatch caught
    write_text($html1, "<!-- src: mates/exp/results.md#main sha256: $ev_sha -->\n<html><body>edited</body></html>\n");
    my $bad_hash = fx_run_pl($fx, $AUDIT_FIGS, [], env => \%env);
    assert_num_eq($bad_hash->{rc}, 2, $bad_hash->{stdout} . $bad_hash->{stderr});
    assert_in('[render-source-hash-mismatch]', $bad_hash->{stdout});

    # Restore HTML and inject Type 3 font + stray number 99.9 into 03_plot.pdf -> hard findings propagated
    write_text($html1, "<!-- src: mates/exp/results.md#main sha256: $ev_sha -->\n<html><body>54.6</body></html>\n");
    fx_make_stub_bin($fx, 'pdffonts', <<'SH');
cat <<'EOF'
name                                 type              encoding         emb sub uni object ID
------------------------------------ ----------------- ---------------- --- --- --- ---------
BAAAAA+BadBitmap                     Type 3            Custom           yes yes yes      5  0
EOF
SH
    fx_make_stub_bin($fx, 'pdftotext', <<'SH');
cat <<'EOF'
<html><body><doc><page width="412" height="220"><flow><block><line>
  <word xMin="20" yMin="20" xMax="60" yMax="31">Ours</word>
  <word xMin="66" yMin="20" xMax="95" yMax="31">99.9</word>
</line></block></flow></page></doc></body></html>
EOF
SH
    my $bad_pdf = fx_run_pl($fx, $AUDIT_FIGS, [], env => \%env);
    assert_num_eq($bad_pdf->{rc}, 2, $bad_pdf->{stdout} . $bad_pdf->{stderr});
    assert_in('[pdf-font-type3]', $bad_pdf->{stdout});
    assert_in('[stray-number]',   $bad_pdf->{stdout});
    assert_in('99.9',             $bad_pdf->{stdout});

    # --no-pdf-check bypasses fig_check.pl cleanly
    my $skip_pdf = fx_run_pl($fx, $AUDIT_FIGS, ['--no-pdf-check'], env => \%env);
    assert_num_eq($skip_pdf->{rc}, 0, $skip_pdf->{stdout} . $skip_pdf->{stderr});
}

# =====================================================================
# 9. StyleMetricsVisualCoexistenceTests (notes/style.md ## Visual)
# =====================================================================
sub style_visual_test_coexistence {
    my $fx = new_fx();
    fx_write($fx, 'degree/profile.tex', "% degree_level: doctoral\n% dissertation_language: en\n");
    fx_write($fx, 'notes/style.md', <<'MD');
---
updated: 2026-12-18
---
## Dials
| Dial | Setting | Notes |
|---|---|---|
| sentence length | short | |

## Never
| Never | Use instead |
|---|---|
| delve into | examine |

## Visual

### Visual dials
| Dial | Setting | Notes |
|---|---|---|
| figure typefaces | Roboto Serif + Lexend | headings / body |
| min figure type | 9pt | thesis default |
| target slot widths | 1col=434.90pt | measured |

### Palette
| Role / Entity | Hex | Depth / Usage |
|---|---|---|
| Ours (primary) | #1f5561 | deep primary |
| Baseline A | #c85a32 | contrasting secondary |

### Display plan
| ID | Conclusion | Primary form | Backup form | Span / Width | Tier |
|---|---|---|---|---|---|
| F001 | Overview pipeline | architecture | block diagram | 434.90pt | flagship |
MD

    # Prose uses words appearing in ## Visual (Roboto, Baseline, #1f5561, flagship) -> zero false Never hits
    my $clean = fx_write($fx, 'manus/chaps/01_intro.tex',
        "\\chapter{Intro}\nWe compare our flagship Baseline against Roboto rendering.\n");
    my $r_ok = fx_run_pl($fx, $STYLE_METRICS, [$clean]);
    assert_num_eq($r_ok->{rc}, 0, $r_ok->{stdout} . $r_ok->{stderr});
    assert_in('Never violations', $r_ok->{stdout});
    assert_not_in('"Roboto', $r_ok->{stdout});

    # Prose using an actual ## Never phrase still triggers exit 2
    my $bad = fx_write($fx, 'manus/chaps/02_bad.tex',
        "\\chapter{Bad}\nWe delve into every detail.\n");
    my $r_bad = fx_run_pl($fx, $STYLE_METRICS, [$bad]);
    assert_num_eq($r_bad->{rc}, 2, $r_bad->{stdout} . $r_bad->{stderr});
    assert_in('"delve into"', $r_bad->{stdout});
}

# =====================================================================
# 10. DepositType3Tests (execs/scpts/lint.sh --deposit Type 3 gate)
# =====================================================================
sub deposit_test_type3_font_hard_gate {
    my $fx = new_fx();
    my $t  = $fx->{thesis};
    make_path("$t/execs/scpts", "$t/degree", "$t/manus/chaps", "$t/manus/fronts",
        "$t/manus/backs", "$t/mates/manual", "$t/notes", "$t/tasks",
        "$t/miles/def/response", "$t/wkdrs/builds", "$t/wkdrs/reports",
        "$t/.agents/skills/story-clms-auditor/scripts",
        "$t/.agents/skills/story-cite-auditor/scripts");

    write_bytes("$t/execs/scpts/lint.sh",   read_bytes($LINT_SH));
    write_bytes("$t/execs/scpts/inputs.sh", read_bytes("$ROOT/execs/scpts/inputs.sh"));
    write_bytes("$t/.agents/skills/story-clms-auditor/scripts/audit_inputs.pl", read_bytes($AUDIT_INPUTS));
    write_bytes("$t/.agents/skills/story-cite-auditor/scripts/cite_check.pl",   read_bytes($CITE_CHECK));
    write_text("$t/execs/scpts/fmt.sh", "#!/usr/bin/env bash\nexit 0\n");
    chmod 0755, "$t/execs/scpts/lint.sh", "$t/execs/scpts/fmt.sh",
        "$t/.agents/skills/story-clms-auditor/scripts/audit_inputs.pl",
        "$t/.agents/skills/story-cite-auditor/scripts/cite_check.pl";

    fx_write($fx, 'degree/profile.tex',
        "% degree_level: doctoral\n% dissertation_language: en\n"
      . "\\title{Verified Thesis}\n\\submissionstatement{Submitted for}\n\\degree{PhD}\n"
      . "\\author{Jane Doe}\n\\university{Example U}\n\\department{CS}\n"
      . "\\advisor{Prof. A}\n\\graduationdate{May 2026}\n\\copyrightyear{2026}\n");
    fx_write($fx, 'degree/committee.md', "| Role | Name | Confirmed |\n|---|---|---|\n| Advisor | Prof. A | yes |\n");
    fx_write($fx, 'degree/requirements.md', "- [x] Format confirmed\n");

    my $ev = fx_write($fx, 'mates/manual/m.csv', "score,95.2\n");
    my $ev_sha = sha256_hex(read_bytes($ev));
    fx_write($fx, 'mates/MANIFEST.md', "# Manifest\n\n## manual/m.csv\n- sha256: $ev_sha\n");

    fx_write($fx, 'manus/main.tex',
        "\\documentclass{stys/story}\n\\begin{document}\n\\input{fronts/abstract}\n\\input{chaps/01_intro}\n\\end{document}\n");
    fx_write($fx, 'manus/fronts/abstract.tex', "Verified abstract text.\n");
    fx_write($fx, 'manus/chaps/01_intro.tex', "% src: mates/manual/m.csv\n\\chapter{Intro}\nScore is 95.2.\n");
    fx_write($fx, 'notes/story.md', "---\nstatus: finalized\n---\n");
    fx_write($fx, 'notes/contributions.md', "| ID | Contribution | Status |\n|---|---|---|\n| C1 | Result | evidenced |\n");
    fx_write($fx, 'notes/outline.md', "---\nprovisional: false\n---\n| Chapter | File | Status |\n|---|---|---|\n| 1 | `manus/chaps/01_intro.tex` | ready |\n");
    fx_write($fx, 'notes/claims.md', "| ID | Evidence | Status | Notes |\n|---|---|---|---|\n| CLM-1 | `mates/manual/m.csv` | verified | ok |\n");
    fx_write($fx, 'notes/publications.md', "| ID | Venue | Status |\n|---|---|---|\n| P1 | Conf | cleared |\n");
    fx_write($fx, 'miles/def/milestone.yml', "kind: defense\nstatus: active\n");
    fx_write($fx, 'miles/def/response/ledger.md', "| ID | Disposition |\n|---|---|\n| R1 | done |\n");
    fx_write($fx, 'tasks/audits.md', "- [x] Done\n");

    fx_git($fx, ['init', '-q']);
    fx_git($fx, ['add', 'degree', 'manus', 'mates', 'notes', 'tasks', 'miles', 'execs', '.agents']);
    fx_git($fx, ['commit', '-qm', 'base']);

    my $clms_snap = fx_run_pl($fx, "$t/.agents/skills/story-clms-auditor/scripts/audit_inputs.pl", ['snapshot']);
    my $cites_snap = fx_run_pl($fx, "$t/.agents/skills/story-cite-auditor/scripts/cite_check.pl", ['snapshot']);
    fx_write($fx, 'wkdrs/reports/CLAIMS_2026-05-01.md', "---\nscope: all\n" . $clms_snap->{stdout} . "---\n");
    fx_write($fx, 'wkdrs/reports/CITES_2026-05-01.md',  "---\nscope: all\n" . $cites_snap->{stdout} . "---\n");

    fx_write($fx, 'wkdrs/builds/main.fls',
        "PWD $t/manus\nINPUT main.tex\nINPUT fronts/abstract.tex\nINPUT chaps/01_intro.tex\n");
    fx_write($fx, 'wkdrs/builds/main.log', '');
    fx_write_bytes($fx, 'wkdrs/builds/main.pdf', "%PDF-1.4 thesis\n");
    my $old_t = time() - 3600;
    my $new_t = time();
    utime($old_t, $old_t, "$t/manus/main.tex", "$t/manus/fronts/abstract.tex", "$t/manus/chaps/01_intro.tex");
    utime($new_t, $new_t, "$t/wkdrs/builds/main.pdf");

    my $bindir = fx_make_stub_bin($fx, 'pdfinfo', <<'SH');
cat <<'EOF'
Title:          Verified Thesis
Author:         Jane Doe
Pages:          10
EOF
SH
    fx_make_stub_bin($fx, 'pdffonts', <<'SH');
cat <<'EOF'
name                                 type              encoding         emb sub uni object ID
------------------------------------ ----------------- ---------------- --- --- --- ---------
AAAAAA+LMRoman12-Regular             Type 1            Custom           yes yes yes      4  0
EOF
SH
    my %env = (%{ $fx->{env} }, PATH => "$bindir:" . ($fx->{env}{PATH} // ''));
    my $ok = run_proc(cmd => ['bash', 'execs/scpts/lint.sh', '--no-build', '--deposit'], cwd => $t, env => \%env);
    assert_num_eq($ok->{rc}, 0, $ok->{stdout} . $ok->{stderr});
    assert_in('Deposit PDF check: no Type 3 fonts (pdffonts).', $ok->{stdout});

    # Now inject two Type 3 fonts -> must hard-fail under --deposit (exit 1)
    fx_make_stub_bin($fx, 'pdffonts', <<'SH');
cat <<'EOF'
name                                 type              encoding         emb sub uni object ID
------------------------------------ ----------------- ---------------- --- --- --- ---------
AAAAAA+LMRoman12-Regular             Type 1            Custom           yes yes yes      4  0
BAAAAA+VeryLongPingFangSCFontExceeding36Cols Type 3    Custom           yes yes yes      6  0
[none]                               Type 3            Custom           yes no  no       9  0
EOF
SH
    my $bad = run_proc(cmd => ['bash', 'execs/scpts/lint.sh', '--no-build', '--deposit'], cwd => $t, env => \%env);
    assert_num_eq($bad->{rc}, 1, $bad->{stdout} . $bad->{stderr});
    assert_in('Deposit Gate 1: 2 Type 3 font(s) detected', $bad->{stderr});
}

# =====================================================================
# Suite Registry & Runner
# =====================================================================
my @SUITES = (
    ['AuditInputsTests', [
        ['test_snapshot_check_and_has_current_all', \&audit_test_snapshot_check_and_has_current_all],
        ['test_story_input_sensitivity_and_stys_exclusion', \&audit_test_story_input_sensitivity_and_stys_exclusion],
        ['test_fifo_broken_symlink_escaping_and_outside_root', \&audit_test_fifo_broken_symlink_escaping_and_outside_root],
    ]],
    ['CiteCheckTests', [
        ['test_clean_scan_natbib_biblatex_and_zh', \&cite_test_clean_scan_natbib_biblatex_and_zh],
        ['test_chapter_alias_and_section_scoping', \&cite_test_chapter_alias_and_section_scoping],
        ['test_unregistered_mates_and_shallow_depth', \&cite_test_unregistered_mates_and_shallow_depth],
        ['test_bib_hygiene_en_zh_and_extra_bib', \&cite_test_bib_hygiene_en_zh_and_extra_bib],
        ['test_snapshot_check_and_fifo_fail_fast', \&cite_test_snapshot_check_and_fifo_fail_fast],
    ]],
    ['CheckConservationTests', [
        ['test_conserved_en_zh_prose_and_cite_swap', \&cons_test_conserved_en_zh_prose_and_cite_swap],
        ['test_detects_all_protected_en_zh_violations', \&cons_test_detects_all_protected_en_zh_violations],
        ['test_float_body_preservation_and_git_mode', \&cons_test_float_body_preservation_and_git_mode],
        ['test_duplicate_numbers_and_fifo', \&cons_test_duplicate_numbers_and_fifo],
    ]],
    ['StyleMetricsTests', [
        ['test_en_metrics_default_dirs_and_never_canon', \&style_test_en_metrics_default_dirs_and_never_canon],
        ['test_zh_mode_skips_en_dials_and_enforces_never_and_canon', \&style_test_zh_mode_skips_en_dials_and_enforces_never_and_canon],
        ['test_edge_cases_and_fifo', \&style_test_edge_cases_and_fifo],
    ]],
    ['AuditFigsTests', [
        ['test_clean_2digit_appendix_and_root_option', \&figs_test_clean_2digit_appendix_and_root_option],
        ['test_clean_1digit_chapters_and_width_mismatch', \&figs_test_clean_1digit_chapters_and_width_mismatch],
        ['test_detects_orphans_missing_map_tamper_unplanned_and_key_drift', \&figs_test_detects_orphans_missing_map_tamper_unplanned_and_key_drift],
        ['test_thesislogo_exemption', \&figs_test_thesislogo_exemption],
        ['test_inactive_rows_and_fifo_escaping_symlink_fail_fast', \&figs_test_inactive_rows_and_fifo_escaping_symlink_fail_fast],
    ]],
    ['FigCheckTests', [
        ['test_clean_and_graded_warnings', \&figcheck_test_clean_and_graded_warnings],
        ['test_all_hard_findings_and_strays', \&figcheck_test_all_hard_findings_and_strays],
        ['test_degraded_missing_poppler_zero_words_and_fifo', \&figcheck_test_degraded_missing_poppler_zero_words_and_fifo],
    ]],
    ['FigRenderTests', [
        ['test_sfnt_font_injection_html_cleanup_and_render_yml', \&figrender_test_sfnt_font_injection_html_cleanup_and_render_yml],
        ['test_measure_table_onpage_grid_and_missing_chrome', \&figrender_test_measure_table_onpage_grid_and_missing_chrome],
    ]],
    ['AuditFigsHtmlAndPdfTests', [
        ['test_html_render_yml_and_pdf_check_propagation', \&auditfigs_test_html_render_yml_and_pdf_check_propagation],
    ]],
    ['StyleMetricsVisualCoexistenceTests', [
        ['test_coexistence', \&style_visual_test_coexistence],
    ]],
    ['DepositType3Tests', [
        ['test_type3_font_hard_gate', \&deposit_test_type3_font_hard_gate],
    ]],
);

my %filter = map { $_ => 1 } @ARGV;
my ($ran, $passed, $skipped, $failed) = (0, 0, 0, 0);
my @failures;

for my $suite (@SUITES) {
    my ($sname, $tests) = @$suite;
    for my $t (@$tests) {
        my ($tname, $fn) = @$t;
        my $full = "$sname.$tname";
        if (%filter && !$filter{$sname} && !$filter{$tname} && !$filter{$full}) {
            next;
        }
        $ran++;
        my $ret = eval { $fn->() };
        my $err = $@;
        if ($err) {
            $failed++;
            printf "FAIL  %s\n", $full;
            push @failures, [$full, $err];
        } elsif (defined($ret) && $ret =~ /^SKIP:\s*(.*)$/) {
            $skipped++;
            printf "skip  %s (%s)\n", $full, $1;
        } else {
            $passed++;
            printf "ok    %s\n", $full;
        }
    }
}

if ($ran == 0) {
    print STDERR "error: no matching tests for filter: @ARGV\n";
    exit 1;
}

if (@failures) {
    print STDERR "\n=== FAILURES ===\n";
    for my $f (@failures) {
        print STDERR "--- $f->[0] ---\n$f->[1]\n";
    }
}

printf "\nRan %d test(s): %d passed, %d skipped, %d failed\n", $ran, $passed, $skipped, $failed;
exit($failed ? 1 : 0);
