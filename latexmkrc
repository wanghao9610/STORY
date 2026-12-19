# Loaded by `bash execs/run.sh` (via -r from any working directory) and read
# automatically by latexmk when started from the repository root.
# An engine run without -synctex deletes an existing .synctex.gz, so every
# build writes one and editor <-> PDF jumps survive command-line builds.
if (defined &set_tex_cmds) {
    set_tex_cmds('-synctex=1 %O %S');
} else {
    $pdflatex = 'pdflatex -synctex=1 %O %S';
    $xelatex  = 'xelatex -synctex=1 %O %S';
    $lualatex = 'lualatex -synctex=1 %O %S';
}
# Embed Base-14 PostScript fonts (e.g. Times-Bold in TeX Live's pkulogo.eps)
# when xdvipdfmx converts EPS assets to PDF.
$xdvipdfmx = 'xdvipdfmx -E -D "rungs -q -dSAFER -dNOPAUSE -dBATCH -dEPSCrop -sPAPERSIZE=a0 -sDEVICE=pdfwrite -dPDFSETTINGS=/prepress -dCompatibilityLevel=%v -dAutoFilterGrayImages=false -dGrayImageFilter=/FlateEncode -dAutoFilterColorImages=false -dColorImageFilter=/FlateEncode -dAutoRotatePages=/None -sOutputFile=\'%o\' \'%i\' -c quit" -o %D %O %S';
