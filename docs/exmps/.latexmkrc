# Allow running latexmk directly inside docs/exmps/ without an out-of-tree
# symlink under docs/ by appending ../../manus and ../../manus/stys// after '.'.
# (Calling ensure_path directly would prepend ../../manus ahead of an existing
# '.' set by execs/run.sh, shadowing docs/exmps/fronts/* with manus/fronts/*.)
for my $var ('TEXINPUTS', 'BSTINPUTS') {
    my $cur = defined $ENV{$var} ? $ENV{$var} : '';
    my @parts = grep { $_ ne '' } split(/\Q$search_path_separator\E/, $cur);
    my %seen = map { $_ => 1 } @parts;
    unshift @parts, '.' unless $seen{'.'}++;
    for my $dir ('../../manus', '../../manus/stys//') {
        push @parts, $dir unless $seen{$dir}++;
    }
    $ENV{$var} = join($search_path_separator, @parts) . $search_path_separator;
}
