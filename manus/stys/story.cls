%% manus/stys/story.cls — STORY's default document class: a minimalist,
%% all-serif bilingual (English + Simplified Chinese) editorial thesis class.
%%
%% This file owns the LOOK: page geometry, typography, editorial monograph
%% cover, running headers/footers, eyebrow chapter openers, headings, captions,
%% floats, algorithms, and bibliography styling. Institutional templates replace
%% this layer; manus/stys/story.sty carries the authoring macros that survive.
%%
%% Class options
%%   draft | final                   draft/final passthrough (default final)
%%   en | english | zh | chinese     document language (default en)
%%   cjk                             load ctex (scheme=plain) in English mode
%%   fontset=<name>                  ctex fontset (default yinshui, else fandol)
%%   zihao=<val>                     ctex Chinese base size (default -4 in zh)
%%   10pt | 11pt | 12pt              base font size (default 11pt in en)
%%   nobib | biblatex                skip natbib so biblatex/custom bib can load
%%   authoryear | numbers            natbib citation style (default numbers)
%%   openany | openright             chapter opening side (default openany)
%%   oneside | twoside               single- or double-sided layout (default oneside)
%%   a4paper | letterpaper | ...     paper size (default a4paper)
%%   paper=* | paperwidth/height=*   geometry paper size overrides
\NeedsTeXFormat{LaTeX2e}
\ProvidesClass{stys/story}[2026/12/22 v0.8 English and Chinese STORY editorial thesis class]

%% ---------------------------------------------------------------------------
%% Options
%% ---------------------------------------------------------------------------
\newif\ifstory@draft
\newif\ifstory@chinese
\newif\ifstory@cjk
\newif\ifstory@natbib
\newif\ifstory@authoryear
\newif\ifstory@papersize
\newif\ifstory@openopt
\newif\ifstory@sideopt
\newif\ifstory@fontsize
\newif\ifstory@zihao
\story@draftfalse
\story@chinesefalse
\story@cjkfalse
\story@natbibtrue
\story@authoryearfalse
\story@papersizefalse
\story@openoptfalse
\story@sideoptfalse
\story@fontsizefalse
\story@zihaofalse
\def\story@fontset{}

\def\story@split@eq#1=#2\story@nil{%
  \def\story@opt@key{#1}%
  \def\story@opt@val{#2}%
}
\def\story@strip@mark#1\story@mark#2\story@nil{#1}
\def\story@ends@paper#1paper\story@mark#2\story@nil{%
  \def\story@opt@tail{#2}%
}
\def\story@key@fontset{fontset}
\def\story@key@zihao{zihao}
\def\story@key@paper{paper}
\def\story@key@paperwidth{paperwidth}
\def\story@key@paperheight{paperheight}

\DeclareOption{draft}{\story@drafttrue}
\DeclareOption{final}{\story@draftfalse}
\DeclareOption{en}{\story@chinesefalse}
\DeclareOption{english}{\story@chinesefalse}
\DeclareOption{zh}{\story@chinesetrue}
\DeclareOption{chinese}{\story@chinesetrue}
\DeclareOption{cjk}{\story@cjktrue}
\DeclareOption{nobib}{\story@natbibfalse}
\DeclareOption{biblatex}{\story@natbibfalse}
\DeclareOption{authoryear}{\story@authoryeartrue}
\DeclareOption{numbers}{\story@authoryearfalse}
\DeclareOption{10pt}{%
  \story@fontsizetrue
  \PassOptionsToClass{10pt}{book}%
  \PassOptionsToClass{10pt}{ctexbook}%
}
\DeclareOption{11pt}{%
  \story@fontsizetrue
  \PassOptionsToClass{11pt}{book}%
  \PassOptionsToClass{11pt}{ctexbook}%
}
\DeclareOption{12pt}{%
  \story@fontsizetrue
  \PassOptionsToClass{12pt}{book}%
  \PassOptionsToClass{12pt}{ctexbook}%
}
\DeclareOption{openright}{%
  \story@openopttrue
  \PassOptionsToClass{openright}{book}%
  \PassOptionsToClass{openright}{ctexbook}%
}
\DeclareOption{openany}{%
  \story@openopttrue
  \PassOptionsToClass{openany}{book}%
  \PassOptionsToClass{openany}{ctexbook}%
}
\DeclareOption{oneside}{%
  \story@sideopttrue
  \PassOptionsToClass{oneside}{book}%
  \PassOptionsToClass{oneside}{ctexbook}%
}
\DeclareOption{twoside}{%
  \story@sideopttrue
  \PassOptionsToClass{twoside}{book}%
  \PassOptionsToClass{twoside}{ctexbook}%
}
\DeclareOption{a4paper}{%
  \story@papersizetrue
  \PassOptionsToClass{a4paper}{book}%
  \PassOptionsToClass{a4paper}{ctexbook}%
  \PassOptionsToPackage{a4paper}{geometry}%
}
\DeclareOption{a5paper}{%
  \story@papersizetrue
  \PassOptionsToClass{a5paper}{book}%
  \PassOptionsToClass{a5paper}{ctexbook}%
  \PassOptionsToPackage{a5paper}{geometry}%
}
\DeclareOption{b5paper}{%
  \story@papersizetrue
  \PassOptionsToClass{b5paper}{book}%
  \PassOptionsToClass{b5paper}{ctexbook}%
  \PassOptionsToPackage{b5paper}{geometry}%
}
\DeclareOption{letterpaper}{%
  \story@papersizetrue
  \PassOptionsToClass{letterpaper}{book}%
  \PassOptionsToClass{letterpaper}{ctexbook}%
  \PassOptionsToPackage{letterpaper}{geometry}%
}
\DeclareOption{legalpaper}{%
  \story@papersizetrue
  \PassOptionsToClass{legalpaper}{book}%
  \PassOptionsToClass{legalpaper}{ctexbook}%
  \PassOptionsToPackage{legalpaper}{geometry}%
}
\DeclareOption{executivepaper}{%
  \story@papersizetrue
  \PassOptionsToClass{executivepaper}{book}%
  \PassOptionsToClass{executivepaper}{ctexbook}%
  \PassOptionsToPackage{executivepaper}{geometry}%
}
\DeclareOption*{%
  \expandafter\story@split@eq\CurrentOption\story@mark=\story@nil
  \ifx\story@opt@val\@empty
    \expandafter\story@ends@paper\CurrentOption\story@mark paper\story@mark\story@nil
    \ifx\story@opt@tail\@empty
      \PassOptionsToClass{\CurrentOption}{book}%
      \PassOptionsToClass{\CurrentOption}{ctexbook}%
    \else
      \story@papersizetrue
      \PassOptionsToPackage{\CurrentOption}{geometry}%
    \fi
  \else
    \ifx\story@opt@key\story@key@fontset
      \edef\story@tempa{\expandafter\story@strip@mark\story@opt@val\story@nil}%
      \ifx\story@tempa\@empty\else
        \let\story@fontset\story@tempa
      \fi
    \else\ifx\story@opt@key\story@key@zihao
      \edef\story@tempa{\expandafter\story@strip@mark\story@opt@val\story@nil}%
      \ifx\story@tempa\@empty\else
        \story@zihaotrue
        \PassOptionsToClass{\CurrentOption}{ctexbook}%
      \fi
    \else\ifx\story@opt@key\story@key@paper
      \story@papersizetrue
      \PassOptionsToPackage{\CurrentOption}{geometry}%
    \else\ifx\story@opt@key\story@key@paperwidth
      \story@papersizetrue
      \PassOptionsToPackage{\CurrentOption}{geometry}%
    \else\ifx\story@opt@key\story@key@paperheight
      \story@papersizetrue
      \PassOptionsToPackage{\CurrentOption}{geometry}%
    \else
      \PassOptionsToClass{\CurrentOption}{book}%
      \PassOptionsToClass{\CurrentOption}{ctexbook}%
    \fi\fi\fi\fi\fi
  \fi
}
\ProcessOptions\relax

%% Default CJK fontset. TeX Live dropped the Fandol fonts in December 2026 and
%% newer ctex releases ship and depend on Yinshui instead, so prefer Yinshui
%% where ctex has it and keep Fandol for older TeX Live. fontset= always wins.
\ifx\story@fontset\@empty
  \IfFileExists{ctex-fontset-yinshui.def}%
    {\def\story@fontset{yinshui}}%
    {\def\story@fontset{fandol}}%
\fi

\ifstory@draft
  \PassOptionsToClass{draft}{book}
  \PassOptionsToClass{draft}{ctexbook}
\else
  \PassOptionsToClass{final}{book}
  \PassOptionsToClass{final}{ctexbook}
\fi

\ifstory@openopt\else
  \PassOptionsToClass{openany}{book}
  \PassOptionsToClass{openany}{ctexbook}
\fi

\ifstory@sideopt\else
  \PassOptionsToClass{oneside}{book}
  \PassOptionsToClass{oneside}{ctexbook}
\fi

%% Pass no-math to fontspec before ctexbook/ctex loads it so XCharter.sty
%% never triggers a fontspec option clash under XeLaTeX or LuaLaTeX.
\PassOptionsToPackage{no-math}{fontspec}

\ifstory@chinese
  \ifstory@zihao\else
    \ifstory@fontsize
      \PassOptionsToClass{zihao=false}{ctexbook}%
    \else
      \PassOptionsToClass{zihao=-4}{ctexbook}%
    \fi
  \fi
  \edef\story@load@base{%
    \noexpand\LoadClass[UTF8,scheme=chinese,fontset=\story@fontset]{ctexbook}%
  }
  \story@load@base
\else
  \ifstory@fontsize\else
    \PassOptionsToClass{11pt}{book}%
  \fi
  \LoadClass{book}
\fi

%% ---------------------------------------------------------------------------
%% Page geometry and book rhythm
%% ---------------------------------------------------------------------------
%% Default to A4 only when the entry point did not select another paper size.
\ifstory@papersize\else
  \PassOptionsToPackage{a4paper}{geometry}
\fi
\RequirePackage[
  margin=2.5cm,
  bindingoffset=0.6cm,
  headheight=15pt,
  headsep=18pt,
  footskip=24pt
]{geometry}

\RequirePackage{textcomp}
\RequirePackage{placeins}
\RequirePackage{setspace}
\RequirePackage{etoolbox}
\RequirePackage{iftex}

%% Prevent single-line widows/orphans without stretching heading gaps.
\widowpenalty=10000
\clubpenalty=10000
\displaywidowpenalty=10000
\raggedbottom

%% ---------------------------------------------------------------------------
%% All-serif editorial typography (EN, ZH, EN+CJK)
%% ---------------------------------------------------------------------------
%% Load amsmath/amsfonts/amssymb/mathtools/amsthm before font and math packages
%% so newtxmath integrates cleanly without an \openbox clash if the manuscript
%% also loads amsthm; load bm and microtype after fonts.
\RequirePackage{amsmath,amsfonts,amssymb,mathtools,amsthm}

%% The cjk option lets an English thesis typeset Chinese text (e.g., a second
%% Chinese abstract) under XeLaTeX/LuaLaTeX by loading ctex with scheme=plain
%% before Latin OpenType fonts.
\ifstory@chinese\else
  \ifstory@cjk
    \iftutex
      \edef\story@load@ctex{%
        \noexpand\RequirePackage[UTF8,scheme=plain,fontset=\story@fontset]{ctex}%
      }
      \story@load@ctex
    \else
      \ClassError{stys/story}
        {The cjk option needs XeLaTeX or LuaLaTeX, not pdfLaTeX.\MessageBreak
         Add `\@percentchar\space !TeX program = xelatex' (or lualatex)\MessageBreak
         as the entry point's first line}
        {Chinese text needs ctex, which this class loads only under XeLaTeX or LuaLaTeX.}
      \story@cjkfalse
    \fi
  \fi
\fi

\ifPDFTeX
  \RequirePackage[utf8]{inputenc}
  \IfFileExists{XCharter.sty}{%
    \RequirePackage{XCharter}%
    \IfFileExists{newtxmath.sty}{%
      \let\Bbbk\relax
      \let\openbox\relax
      \RequirePackage[xcharter,vvarbb]{newtxmath}%
    }{}%
  }{%
    \ifstory@chinese\else
      \RequirePackage[T1]{fontenc}%
      \RequirePackage{lmodern}%
    \fi
  }%
  \IfFileExists{zi4.sty}{%
    \RequirePackage[scaled=0.90]{zi4}%
  }{%
    \renewcommand*\ttdefault{cmvtt}%
  }%
\else
  \IfFileExists{XCharter.sty}{%
    \RequirePackage{XCharter}%
    \@ifpackageloaded{fontspec}{%
      \IfFontExistsTF{Inconsolatazi4-Regular.otf}{%
        \setmonofont{Inconsolatazi4}[%
          Extension=.otf,%
          UprightFont=*-Regular,%
          BoldFont=*-Bold,%
          AutoFakeSlant=0.18,%
          Scale=0.90%
        ]%
      }{}%
      %% Clear Extension=.otf left in defaultfontfeatures by XCharter.sty so
      %% user system fonts (e.g., \setCJKmainfont) resolve cleanly later.
      \defaultfontfeatures{Ligatures=TeX}%
    }{}%
  }{%
    \ifstory@chinese\else
      \ifstory@cjk\else
        \RequirePackage{lmodern}%
      \fi
    \fi
  }%
\fi

\RequirePackage{bm}
\RequirePackage{microtype}

\ifstory@chinese
  \linespread{1.38}
  \setlength{\parskip}{0pt}
\else
  \linespread{1.25}
  \setlength{\parindent}{1.5em}
  \setlength{\parskip}{0pt}
\fi

%% ---------------------------------------------------------------------------
%% Editorial ink palette and optional restrained accent themes
%% ---------------------------------------------------------------------------
%% Headings, titles, and body text remain pure editorial ink. \thesiscolor sets
%% the restrained accent applied to hyperlinks and citations:
%%   black (charcoal ink, default) | blue (calm slate blue) | green (deep pine)
\RequirePackage{xcolor}

\definecolor{inkfg}{HTML}{111111}
\definecolor{mutedfg}{HTML}{52525B}
\definecolor{headerfg}{HTML}{3F3F46}
\definecolor{rulefg}{HTML}{52525B}
\definecolor{rulelight}{HTML}{D4D4D8}

\definecolor{storyblack}{HTML}{1F2937}
\definecolor{storyblue}{HTML}{1E4B7A}
\definecolor{storygreen}{HTML}{1D5A4A}
\colorlet{accentcolor}{storyblack}

\newcommand{\story@theme@black}{\colorlet{accentcolor}{storyblack}}
\newcommand{\story@theme@blue}{\colorlet{accentcolor}{storyblue}}
\newcommand{\story@theme@green}{\colorlet{accentcolor}{storygreen}}
\newcommand{\thesiscolor}[1]{%
  \@ifundefined{story@theme@#1}{%
    \ClassError{stys/story}{Unknown thesis color `#1'}{Available colors are black, blue, and green.}%
  }{%
    \csname story@theme@#1\endcsname
    \@ifpackageloaded{hyperref}{%
      \hypersetup{linkcolor=accentcolor,citecolor=accentcolor,urlcolor=accentcolor}%
    }{}%
  }%
}
\thesiscolor{black}

%% Set default document ink color in the preamble so xcolor captures it as
%% \default@color (\normalcolor) across floats, tables, footnotes, and prose.
\color{inkfg}

%% ---------------------------------------------------------------------------
%% Floats, tables, lists, utilities
%% ---------------------------------------------------------------------------
\RequirePackage{xspace}
\RequirePackage{graphicx}
\RequirePackage{caption}
\RequirePackage{subcaption}
\RequirePackage{booktabs}
\RequirePackage{array}
\RequirePackage{tabularx}
\RequirePackage{multirow}
\RequirePackage{makecell}
\RequirePackage{colortbl}
\IfFileExists{nicematrix.sty}{\RequirePackage{nicematrix}}{}
\IfFileExists{siunitx.sty}{\RequirePackage{siunitx}}{}
\RequirePackage{enumitem}
\RequirePackage{pifont}
\RequirePackage{url}

\setlist[itemize]{
  leftmargin=1.4em,
  itemsep=2.5pt,
  topsep=4pt,
  parsep=0pt,
  label={\raisebox{0.12ex}{\scriptsize\color{mutedfg}\textbullet}}
}
\setlist[enumerate]{
  leftmargin=1.6em,
  itemsep=2.5pt,
  topsep=4pt,
  parsep=0pt
}

%% Load titlesec before hyperref in English mode (Chinese mode uses \ctexset).
\ifstory@chinese\else
  \RequirePackage{titlesec}
\fi

%% ---------------------------------------------------------------------------
%% Bibliography, footnote rule, hyperref, algorithms, and cleveref
%% ---------------------------------------------------------------------------
\ifstory@natbib
  \ifstory@authoryear
    \RequirePackage[authoryear]{natbib}
  \else
    \RequirePackage[numbers,sort&compress]{natbib}
  \fi
  \def\bibfont{\small}
  \setlength{\bibsep}{3.5pt plus 1pt minus 0.5pt}
\fi

%% Subtle footnote rule matching editorial hairlines.
\renewcommand{\footnoterule}{%
  \kern-3pt
  {\color{rulelight}\hrule width 0.30\columnwidth height 0.4pt}%
  \kern2.6pt
}

\RequirePackage{hyperref}
\hypersetup{
  pdfencoding=auto,
  colorlinks=true,
  linkcolor=accentcolor,
  citecolor=accentcolor,
  urlcolor=accentcolor
}

\RequirePackage[chapter]{algorithm}
\RequirePackage{algpseudocode}

%% Prefix algorithm line references with <algorithm>. while keeping \theALG@line
%% purely numeric so algorithmicx's \algstore/\algrestore keep working across pages.
\renewcommand{\p@ALG@line}{\thealgorithm.}
\renewcommand{\theHALG@line}{\thealgorithm.\arabic{ALG@line}}
\ifstory@chinese
  \floatname{algorithm}{算法}
  \renewcommand{\listalgorithmname}{算法目录}
  \renewcommand{\algorithmicrequire}{\textbf{输入：}}
  \renewcommand{\algorithmicensure}{\textbf{输出：}}
\else
  \renewcommand{\algorithmicrequire}{\textbf{Input:}}
  \renewcommand{\algorithmicensure}{\textbf{Output:}}
\fi

\RequirePackage[capitalise,nameinlink,noabbrev]{cleveref}
%% TeX Live 2024/2025 firstaid defines \firstaid@cref@updatelabeldata without
%% \expandafter before \endcsname, which breaks ctexbook's 1-arg \p@chapter and
%% \p@section macros with "! Extra \endcsname", and omits the appendix alias
%% for chapter counters after \appendix. Guarded so older TeX Live stays intact.
\@ifundefined{firstaid@cref@updatelabeldata}{}{%
  \renewcommand{\firstaid@cref@updatelabeldata}[1]{%
    \cref@constructprefix{#1}{\cref@result}%
    \@ifundefined{cref@#1@alias}%
      {\def\@tempa{#1}}%
      {\def\@tempa{\csname cref@#1@alias\endcsname}}%
    \protected@xdef\cref@gcurrentlabel@temp{%
      [\@tempa][\arabic{#1}][\cref@result]%
      \csname p@#1\expandafter\endcsname\csname the#1\endcsname}%
    \aftergroup\firstaid@cref@smugglelabel
  }%
}
\@ifundefined{appendix}{}{%
  \g@addto@macro\appendix{\crefalias{chapter}{appendix}}%
}
\crefalias{ALG@line}{line}
\AtBeginDocument{%
  \g@addto@macro\ALG@beginalgorithmic{%
    \def\@currentlabel{\thealgorithm.\arabic{ALG@line}}%
    \def\@currentcounter{ALG@line}%
    \def\cref@currentlabel{[line][\arabic{ALG@line}][\cref@currentprefix]\thealgorithm.\arabic{ALG@line}}%
  }%
}

\newcommand{\story@alg@target}{}
\ifstory@chinese
  \newcommand{\story@algline@ref}[1]{算法~\ref{#1}}
  \newcommand{\story@algonly@ref}{\cref{\story@alg@target}}
\else
  \newcommand{\story@algline@ref}[1]{\hyperref[#1]{Algorithm~\ref*{#1}}}
  \newcommand{\story@algonly@ref}{\cref{\story@alg@target}}
\fi
\newcommand{\story@algref@check}{%
  \ifx\story@next\bgroup
    \expandafter\story@algline@ref
  \else
    \expandafter\story@algonly@ref
  \fi
}
\DeclareRobustCommand{\algref}[1]{%
  \def\story@alg@target{#1}%
  \futurelet\story@next\story@algref@check
}

\ifstory@chinese
  \newcommand{\crefpairconjunction}{和}
  \newcommand{\crefmiddleconjunction}{、}
  \newcommand{\creflastconjunction}{和}
  \newcommand{\crefrangeconjunction}{至}
  \newcommand{\crefpairgroupconjunction}{和}
  \newcommand{\crefmiddlegroupconjunction}{、}
  \newcommand{\creflastgroupconjunction}{和}

  \crefname{chapter}{章}{章}
  \crefname{section}{节}{节}
  \crefname{figure}{图}{图}
  \crefname{table}{表}{表}
  \crefname{equation}{式}{式}
  \crefname{algorithm}{算法}{算法}
  \crefname{line}{算法}{算法}
  \crefname{appendix}{附录}{附录}
  \Crefname{chapter}{章}{章}
  \Crefname{section}{节}{节}
  \Crefname{figure}{图}{图}
  \Crefname{table}{表}{表}
  \Crefname{equation}{式}{式}
  \Crefname{algorithm}{算法}{算法}
  \Crefname{line}{算法}{算法}
  \Crefname{appendix}{附录}{附录}

  \crefformat{chapter}{第#2#1#3章}
  \Crefformat{chapter}{第#2#1#3章}
  \crefrangeformat{chapter}{第#3#1#4章至第#5#2#6章}
  \Crefrangeformat{chapter}{第#3#1#4章至第#5#2#6章}
  \crefmultiformat{chapter}{第#2#1#3章}{和第#2#1#3章}{、第#2#1#3章}{和第#2#1#3章}
  \Crefmultiformat{chapter}{第#2#1#3章}{和第#2#1#3章}{、第#2#1#3章}{和第#2#1#3章}
  \crefrangemultiformat{chapter}{第#3#1#4章至第#5#2#6章}{和第#3#1#4章至第#5#2#6章}{、第#3#1#4章至第#5#2#6章}{和第#3#1#4章至第#5#2#6章}
  \Crefrangemultiformat{chapter}{第#3#1#4章至第#5#2#6章}{和第#3#1#4章至第#5#2#6章}{、第#3#1#4章至第#5#2#6章}{和第#3#1#4章至第#5#2#6章}

  \crefformat{section}{第~#2#1#3~节}
  \Crefformat{section}{第~#2#1#3~节}
  \crefrangeformat{section}{第~#3#1#4~节至第~#5#2#6~节}
  \Crefrangeformat{section}{第~#3#1#4~节至第~#5#2#6~节}
  \crefmultiformat{section}{第~#2#1#3~节}{和第~#2#1#3~节}{、第~#2#1#3~节}{和第~#2#1#3~节}
  \Crefmultiformat{section}{第~#2#1#3~节}{和第~#2#1#3~节}{、第~#2#1#3~节}{和第~#2#1#3~节}
  \crefrangemultiformat{section}{第~#3#1#4~节至第~#5#2#6~节}{和第~#3#1#4~节至第~#5#2#6~节}{、第~#3#1#4~节至第~#5#2#6~节}{和第~#3#1#4~节至第~#5#2#6~节}
  \Crefrangemultiformat{section}{第~#3#1#4~节至第~#5#2#6~节}{和第~#3#1#4~节至第~#5#2#6~节}{、第~#3#1#4~节至第~#5#2#6~节}{和第~#3#1#4~节至第~#5#2#6~节}

  \crefformat{figure}{图~#2#1#3}
  \Crefformat{figure}{图~#2#1#3}
  \crefrangeformat{figure}{图~#3#1#4~至图~#5#2#6}
  \Crefrangeformat{figure}{图~#3#1#4~至图~#5#2#6}
  \crefmultiformat{figure}{图~#2#1#3}{~和图~#2#1#3}{、图~#2#1#3}{~和图~#2#1#3}
  \Crefmultiformat{figure}{图~#2#1#3}{~和图~#2#1#3}{、图~#2#1#3}{~和图~#2#1#3}
  \crefrangemultiformat{figure}{图~#3#1#4~至图~#5#2#6}{~和图~#3#1#4~至图~#5#2#6}{、图~#3#1#4~至图~#5#2#6}{~和图~#3#1#4~至图~#5#2#6}
  \Crefrangemultiformat{figure}{图~#3#1#4~至图~#5#2#6}{~和图~#3#1#4~至图~#5#2#6}{、图~#3#1#4~至图~#5#2#6}{~和图~#3#1#4~至图~#5#2#6}

  \crefformat{table}{表~#2#1#3}
  \Crefformat{table}{表~#2#1#3}
  \crefrangeformat{table}{表~#3#1#4~至表~#5#2#6}
  \Crefrangeformat{table}{表~#3#1#4~至表~#5#2#6}
  \crefmultiformat{table}{表~#2#1#3}{~和表~#2#1#3}{、表~#2#1#3}{~和表~#2#1#3}
  \Crefmultiformat{table}{表~#2#1#3}{~和表~#2#1#3}{、表~#2#1#3}{~和表~#2#1#3}
  \crefrangemultiformat{table}{表~#3#1#4~至表~#5#2#6}{~和表~#3#1#4~至表~#5#2#6}{、表~#3#1#4~至表~#5#2#6}{~和表~#3#1#4~至表~#5#2#6}
  \Crefrangemultiformat{table}{表~#3#1#4~至表~#5#2#6}{~和表~#3#1#4~至表~#5#2#6}{、表~#3#1#4~至表~#5#2#6}{~和表~#3#1#4~至表~#5#2#6}

  \crefformat{equation}{式~(#2#1#3)}
  \Crefformat{equation}{式~(#2#1#3)}
  \crefrangeformat{equation}{式~(#3#1#4)~至式~(#5#2#6)}
  \Crefrangeformat{equation}{式~(#3#1#4)~至式~(#5#2#6)}
  \crefmultiformat{equation}{式~(#2#1#3)}{~和式~(#2#1#3)}{、式~(#2#1#3)}{~和式~(#2#1#3)}
  \Crefmultiformat{equation}{式~(#2#1#3)}{~和式~(#2#1#3)}{、式~(#2#1#3)}{~和式~(#2#1#3)}
  \crefrangemultiformat{equation}{式~(#3#1#4)~至式~(#5#2#6)}{~和式~(#3#1#4)~至式~(#5#2#6)}{、式~(#3#1#4)~至式~(#5#2#6)}{~和式~(#3#1#4)~至式~(#5#2#6)}
  \Crefrangemultiformat{equation}{式~(#3#1#4)~至式~(#5#2#6)}{~和式~(#3#1#4)~至式~(#5#2#6)}{、式~(#3#1#4)~至式~(#5#2#6)}{~和式~(#3#1#4)~至式~(#5#2#6)}

  \crefformat{algorithm}{算法~#2#1#3}
  \Crefformat{algorithm}{算法~#2#1#3}
  \crefrangeformat{algorithm}{算法~#3#1#4~至算法~#5#2#6}
  \Crefrangeformat{algorithm}{算法~#3#1#4~至算法~#5#2#6}
  \crefmultiformat{algorithm}{算法~#2#1#3}{~和算法~#2#1#3}{、算法~#2#1#3}{~和算法~#2#1#3}
  \Crefmultiformat{algorithm}{算法~#2#1#3}{~和算法~#2#1#3}{、算法~#2#1#3}{~和算法~#2#1#3}
  \crefrangemultiformat{algorithm}{算法~#3#1#4~至算法~#5#2#6}{~和算法~#3#1#4~至算法~#5#2#6}{、算法~#3#1#4~至算法~#5#2#6}{~和算法~#3#1#4~至算法~#5#2#6}
  \Crefrangemultiformat{algorithm}{算法~#3#1#4~至算法~#5#2#6}{~和算法~#3#1#4~至算法~#5#2#6}{、算法~#3#1#4~至算法~#5#2#6}{~和算法~#3#1#4~至算法~#5#2#6}

  \crefformat{line}{算法~#2#1#3}
  \Crefformat{line}{算法~#2#1#3}
  \crefrangeformat{line}{算法~#3#1#4~至算法~#5#2#6}
  \Crefrangeformat{line}{算法~#3#1#4~至算法~#5#2#6}
  \crefmultiformat{line}{算法~#2#1#3}{~和算法~#2#1#3}{、算法~#2#1#3}{~和算法~#2#1#3}
  \Crefmultiformat{line}{算法~#2#1#3}{~和算法~#2#1#3}{、算法~#2#1#3}{~和算法~#2#1#3}
  \crefrangemultiformat{line}{算法~#3#1#4~至算法~#5#2#6}{~和算法~#3#1#4~至算法~#5#2#6}{、算法~#3#1#4~至算法~#5#2#6}{~和算法~#3#1#4~至算法~#5#2#6}
  \Crefrangemultiformat{line}{算法~#3#1#4~至算法~#5#2#6}{~和算法~#3#1#4~至算法~#5#2#6}{、算法~#3#1#4~至算法~#5#2#6}{~和算法~#3#1#4~至算法~#5#2#6}

  \crefformat{appendix}{附录~#2#1#3}
  \Crefformat{appendix}{附录~#2#1#3}
  \crefrangeformat{appendix}{附录~#3#1#4~至附录~#5#2#6}
  \Crefrangeformat{appendix}{附录~#3#1#4~至附录~#5#2#6}
  \crefmultiformat{appendix}{附录~#2#1#3}{~和附录~#2#1#3}{、附录~#2#1#3}{~和附录~#2#1#3}
  \Crefmultiformat{appendix}{附录~#2#1#3}{~和附录~#2#1#3}{、附录~#2#1#3}{~和附录~#2#1#3}
  \crefrangemultiformat{appendix}{附录~#3#1#4~至附录~#5#2#6}{~和附录~#3#1#4~至附录~#5#2#6}{、附录~#3#1#4~至附录~#5#2#6}{~和附录~#3#1#4~至附录~#5#2#6}
  \Crefrangemultiformat{appendix}{附录~#3#1#4~至附录~#5#2#6}{~和附录~#3#1#4~至附录~#5#2#6}{、附录~#3#1#4~至附录~#5#2#6}{~和附录~#3#1#4~至附录~#5#2#6}
\fi

%% ---------------------------------------------------------------------------
%% Document metadata hooks and PDF properties
%% ---------------------------------------------------------------------------
\newcommand{\story@title}{}
\newcommand{\story@shorttitle}{}
\newcommand{\story@author}{}
\newcommand{\story@logo}{}
\let\story@orig@title\title
\let\story@orig@author\author
\renewcommand{\title}[1]{\gdef\story@title{#1}\story@orig@title{#1}}
\newcommand{\shorttitle}[1]{\gdef\story@shorttitle{#1}}
\renewcommand{\author}[1]{\gdef\story@author{#1}\story@orig@author{#1}}
\newcommand{\thesislogo}[2][1.4cm]{%
  \ifblank{#2}{\gdef\story@logo{}}{\gdef\story@logo{\includegraphics[height=#1]{#2}}}%
}

\newcommand{\story@runningtitle}{%
  \begingroup
    \def\\{ }%
    \ifdefempty{\story@shorttitle}{\story@title}{\story@shorttitle}%
  \endgroup
}

\pdfstringdefDisableCommands{%
  \def\\{ }%
  \def\and{, }%
  \def\newline{ }%
  \def\thanks#1{}%
  \def\footnote#1{}%
}
\AtBeginDocument{%
  \ifx\@pdftitle\@empty
    \ifx\story@title\@empty\else
      \hypersetup{pdftitle={\story@title}}%
    \fi
  \fi
  \ifx\@pdfauthor\@empty
    \ifx\story@author\@empty\else
      \hypersetup{pdfauthor={\story@author}}%
    \fi
  \fi
}

%% ---------------------------------------------------------------------------
%% Classic monograph single-top-hairline running headers and footers
%% ---------------------------------------------------------------------------
\RequirePackage{fancyhdr}

\newcommand{\story@setheadrule}{%
  \renewcommand{\headrulewidth}{0.45pt}%
  \renewcommand{\footrulewidth}{0pt}%
  \renewcommand{\headrule}{%
    {\color{rulefg}\hrule\@height\headrulewidth\@width\headwidth\vskip-\headrulewidth}%
  }%
}

\newsavebox{\story@headleftbox}
\newsavebox{\story@headrightbox}
\newcommand{\story@oneside@header}{%
  \sbox\story@headleftbox{\footnotesize\textcolor{headerfg}{\story@runningtitle}}%
  \sbox\story@headrightbox{\footnotesize\textcolor{headerfg}{\nouppercase{\leftmark}}}%
  \ifdim\dimexpr\wd\story@headleftbox+\wd\story@headrightbox+1.5em\relax>\headwidth
    \hfill\box\story@headrightbox
  \else
    \box\story@headleftbox\hfill\box\story@headrightbox
  \fi
}

\fancypagestyle{story@body}{%
  \fancyhf{}%
  \if@twoside
    \fancyhead[LE]{\footnotesize\textcolor{headerfg}{\nouppercase{\leftmark}}}%
    \fancyhead[RO]{\footnotesize\textcolor{headerfg}{\nouppercase{\rightmark}}}%
    \fancyfoot[LE,RO]{\footnotesize\textcolor{headerfg}{\thepage}}%
  \else
    \fancyhead[C]{\makebox[\headwidth][s]{\story@oneside@header}}%
    \fancyfoot[C]{\footnotesize\textcolor{headerfg}{\thepage}}%
  \fi
  \story@setheadrule
}

\fancypagestyle{plain}{%
  \fancyhf{}%
  \if@twoside
    \fancyfoot[LE,RO]{\footnotesize\textcolor{headerfg}{\thepage}}%
  \else
    \fancyfoot[C]{\footnotesize\textcolor{headerfg}{\thepage}}%
  \fi
  \renewcommand{\headrulewidth}{0pt}%
  \renewcommand{\footrulewidth}{0pt}%
}

\pagestyle{story@body}

%% Redefine \chaptermark and \sectionmark after fancyhdr initializes so running
%% headers stay mixed-case (no forced uppercase) and match monograph style.
\ifstory@chinese
  \renewcommand{\chaptermark}[1]{%
    \markboth{%
      \ifnum\c@secnumdepth>\m@ne
        \if@mainmatter
          \CTEXthechapter\quad
        \fi
      \fi
      #1%
    }{%
      \ifnum\c@secnumdepth>\m@ne
        \if@mainmatter
          \CTEXthechapter\quad
        \fi
      \fi
      #1%
    }%
  }
  \renewcommand{\sectionmark}[1]{%
    \markright{%
      \ifnum\c@secnumdepth>\z@
        \thesection\quad
      \fi
      #1%
    }%
  }
\else
  \renewcommand{\chaptermark}[1]{%
    \markboth{%
      \ifnum\c@secnumdepth>\m@ne
        \if@mainmatter
          \@chapapp\ \thechapter.\ %
        \fi
      \fi
      #1%
    }{%
      \ifnum\c@secnumdepth>\m@ne
        \if@mainmatter
          \@chapapp\ \thechapter.\ %
        \fi
      \fi
      #1%
    }%
  }
  \renewcommand{\sectionmark}[1]{%
    \markright{%
      \ifnum\c@secnumdepth>\z@
        \thesection.\ %
      \fi
      #1%
    }%
  }
\fi

%% Keep blank verso pages inserted by twoside+openright truly blank and
%% avoid duplicate page anchors on the blank verso after \maketitle.
\def\cleardoublepage{%
  \clearpage
  \if@twoside
    \ifodd\c@page\else
      \begingroup
        \hypersetup{pageanchor=false}%
        \hbox{}\thispagestyle{empty}\newpage
        \if@twocolumn\hbox{}\newpage\fi
      \endgroup
    \fi
  \fi
}

%% ---------------------------------------------------------------------------
%% Minimalist eyebrow chapter openers and all-serif headings
%% ---------------------------------------------------------------------------
\ifstory@chinese
  \ctexset{
    chapter = {
      name        = {第,章},
      number      = \chinese{chapter},
      hang        = false,
      format      = \raggedright\bfseries\fontsize{19}{25}\selectfont\color{inkfg},
      nameformat  = \fontsize{9.5}{12}\selectfont\normalfont\color{mutedfg},
      titleformat = \bfseries\fontsize{19}{25}\selectfont\color{inkfg},
      aftername   = \par\nobreak\vspace{4pt},
      aftertitle  = {\par\nobreak\vspace{8pt}{\color{rulelight}\hrule height 0.45pt}\par},
      beforeskip  = 18pt,
      afterskip   = 22pt,
      fixskip     = true,
    },
    section = {
      format      = \raggedright\bfseries\fontsize{13.5}{17}\selectfont\color{inkfg},
      aftername   = \hspace{0.55em},
      beforeskip  = 3.5ex plus 0.6ex minus 0.3ex,
      afterskip   = 2.0ex plus 0.3ex minus 0.15ex,
      fixskip     = true,
    },
    subsection = {
      format      = \raggedright\bfseries\fontsize{11.5}{15}\selectfont\color{inkfg},
      aftername   = \hspace{0.50em},
      beforeskip  = 2.9ex plus 0.5ex minus 0.25ex,
      afterskip   = 1.9ex plus 0.25ex minus 0.1ex,
      fixskip     = true,
    },
    subsubsection = {
      format      = \raggedright\bfseries\fontsize{10.5}{14}\selectfont\color{inkfg},
      aftername   = \hspace{0.45em},
      beforeskip  = 2.4ex plus 0.4ex minus 0.2ex,
      afterskip   = 1.85ex plus 0.2ex minus 0.1ex,
      fixskip     = true,
    }
  }
\else
  \titleformat{\chapter}[display]
    {\raggedright\normalfont\color{inkfg}}
    {\fontsize{9.5}{12}\selectfont\normalfont\color{mutedfg}\@chapapp~\thechapter}
    {4pt}
    {\fontsize{20}{25}\selectfont\bfseries\color{inkfg}}
    [\vspace{8pt}{\color{rulelight}\hrule height 0.45pt}]

  \titleformat{name=\chapter,numberless}[block]
    {\raggedright\fontsize{20}{25}\selectfont\bfseries\color{inkfg}}
    {}
    {0pt}
    {}
    [\vspace{8pt}{\color{rulelight}\hrule height 0.45pt}]

  \titlespacing*{\chapter}{0pt}{18pt}{22pt}
  \titlespacing*{name=\chapter,numberless}{0pt}{18pt}{22pt}

  \titleformat{\section}
    {\raggedright\fontsize{13.5}{16.5}\selectfont\bfseries\color{inkfg}}
    {\thesection.}
    {0.55em}
    {}
  \titleformat{\subsection}
    {\raggedright\fontsize{11.5}{14.5}\selectfont\bfseries\color{inkfg}}
    {\thesubsection.}
    {0.50em}
    {}
  \titleformat{\subsubsection}
    {\raggedright\fontsize{10.5}{13.5}\selectfont\bfseries\color{inkfg}}
    {\thesubsubsection.}
    {0.45em}
    {}

  \titlespacing*{\section}{0pt}{2.3ex plus 0.4ex minus 0.2ex}{0.95ex plus 0.15ex}
  \titlespacing*{\subsection}{0pt}{1.75ex plus 0.3ex minus 0.15ex}{0.65ex plus 0.12ex}
  \titlespacing*{\subsubsection}{0pt}{1.35ex plus 0.25ex minus 0.1ex}{0.45ex plus 0.1ex}
\fi

%% ---------------------------------------------------------------------------
%% Captions, float spacing, and numbering depth
%% ---------------------------------------------------------------------------
\DeclareCaptionLabelSeparator{bar}{\enspace\textcolor{mutedfg}{|}\enspace}
\captionsetup{
  format=plain,
  labelfont={rm,bf,color=inkfg},
  textfont={rm,color=inkfg},
  labelsep=bar,
  font=small,
  skip=7pt,
  singlelinecheck=true
}
\captionsetup[table]{position=top,skip=7pt}
\captionsetup[algorithm]{
  labelfont={rm,bf,color=inkfg},
  textfont={rm,color=inkfg},
  labelsep=bar,
  font=small
}

%% Balanced float spacing so pages breathe without excess gaps.
\setlength{\floatsep}{12pt plus 2pt minus 2pt}
\setlength{\textfloatsep}{15pt plus 2pt minus 3pt}
\setlength{\intextsep}{12pt plus 2pt minus 2pt}
\setlength{\dblfloatsep}{12pt plus 2pt minus 2pt}
\setlength{\dbltextfloatsep}{15pt plus 2pt minus 3pt}

\setcounter{secnumdepth}{3}
\setcounter{tocdepth}{2}

%% ---------------------------------------------------------------------------
%% Degree profile fields and centered minimalist monograph cover
%% ---------------------------------------------------------------------------
\ifstory@chinese
  \newcommand{\story@university}{学校名称}
  \newcommand{\story@department}{院系或培养单位}
  \newcommand{\story@degree}{学位名称}
  \newcommand{\story@advisor}{导师姓名}
  \newcommand{\story@committee}{}
  \newcommand{\story@graduationdate}{完成日期}
  \newcommand{\story@submissionstatement}{提交说明}
\else
  \newcommand{\story@university}{University Name}
  \newcommand{\story@department}{Department or Program}
  \newcommand{\story@degree}{Degree Name}
  \newcommand{\story@advisor}{Advisor Name}
  \newcommand{\story@committee}{}
  \newcommand{\story@graduationdate}{Graduation Date}
  \newcommand{\story@submissionstatement}{Submission Statement}
\fi
\newcommand{\story@copyrightyear}{\the\year}

\newcommand{\university}[1]{\gdef\story@university{#1}}
\newcommand{\department}[1]{\gdef\story@department{#1}}
\newcommand{\degree}[1]{\gdef\story@degree{#1}}
\newcommand{\advisor}[1]{\gdef\story@advisor{#1}}
\newcommand{\committee}[1]{\gdef\story@committee{#1}}
\newcommand{\graduationdate}[1]{\gdef\story@graduationdate{#1}}
\newcommand{\submissionstatement}[1]{\gdef\story@submissionstatement{#1}}
\newcommand{\copyrightyear}[1]{\gdef\story@copyrightyear{#1}}
\newcommand{\storylocalized}[2]{%
  \ifstory@chinese#2\else#1\fi}

\newsavebox{\story@titlebox}
\newlength{\story@titleheightlimit}
\newcommand{\story@titlefont}{\fontsize{21}{27}\selectfont\bfseries\color{inkfg}}
\newcommand{\story@compacttitlefont}{\fontsize{18.5}{24}\selectfont\bfseries\color{inkfg}}

\newcommand{\story@settitlebox}[1]{%
  \setbox\story@titlebox=\vbox{%
    \hsize=\linewidth
    \parindent=0pt
    \parskip=0pt
    \hyphenpenalty=10000
    \exhyphenpenalty=10000
    #1%
    \global\story@titleheightlimit=2.75\baselineskip
    \centering
    \strut\ifdefempty{\story@title}{\@title}{\story@title}\strut\par
  }%
}
\newcommand{\story@printtitle}{%
  \begingroup
    \story@settitlebox{\story@titlefont}%
    \ifdim\dimexpr\ht\story@titlebox+\dp\story@titlebox\relax>\story@titleheightlimit
      \story@settitlebox{\story@compacttitlefont}%
    \fi
    \box\story@titlebox
  \endgroup
}

\renewcommand{\maketitle}{%
  \begin{titlepage}
    \begingroup
    \linespread{1.0}\selectfont
    \setlength{\parindent}{0pt}%
    \setlength{\parskip}{0pt}%
    \centering
    \vspace*{0.6cm}%
    \ifdefempty{\story@logo}{}{%
      {\story@logo\par}%
      \vspace{1.2cm}%
    }%
    {\color{rulefg}\hrule height 0.45pt}%
    \vspace{1.1cm}%
    \story@printtitle
    \par\vspace{1.1cm}%
    {\color{rulelight}\hrule height 0.45pt}%
    \vspace{1.4cm}%
    \ifstory@chinese
      {\fontsize{13}{19}\selectfont\color{inkfg}%
        {\fontsize{11}{16}\selectfont\color{mutedfg}作者：}%
        {\bfseries\ifdefempty{\story@author}{\@author}{\story@author}}\par}%
    \else
      {\fontsize{10.5}{14}\selectfont\itshape\color{mutedfg}by\par}%
      \vspace{0.35cm}%
      {\fontsize{14}{19}\selectfont\bfseries\color{inkfg}%
        \ifdefempty{\story@author}{\@author}{\story@author}\par}%
    \fi
    \vfill
    \ifdefempty{\story@submissionstatement}{}{%
      {\fontsize{10.5}{15}\selectfont\color{mutedfg}\story@submissionstatement\par}%
      \vspace{0.45cm}%
    }%
    {\fontsize{13}{18}\selectfont\bfseries\color{inkfg}\story@degree\par}%
    \vspace{0.65cm}%
    {\fontsize{11}{16}\selectfont\color{inkfg}\story@department\par}%
    \vspace{0.15cm}%
    {\fontsize{11}{16}\selectfont\color{inkfg}\story@university\par}%
    \vspace{0.65cm}%
    {\fontsize{10.5}{15}\selectfont\color{mutedfg}\story@graduationdate\par}%
    \vfill
    \ifstory@chinese
      {\fontsize{10.5}{16}\selectfont\color{inkfg}%
        {\color{mutedfg}指导教师：}\story@advisor\par}%
      \ifdefempty{\story@committee}{}{%
        \vspace{0.3cm}%
        {\fontsize{10.5}{16}\selectfont\color{inkfg}%
          {\color{mutedfg}学位评定委员会：}\story@committee\par}%
      }%
    \else
      {\fontsize{10.5}{16}\selectfont\color{inkfg}%
        {\color{mutedfg}Advisor: }\story@advisor\par}%
      \ifdefempty{\story@committee}{}{%
        \vspace{0.3cm}%
        {\fontsize{10.5}{16}\selectfont\color{inkfg}%
          {\color{mutedfg}Committee: }\story@committee\par}%
      }%
    \fi
    \vfill
    {\color{rulelight}\hrule height 0.45pt}%
    \vspace{0.45cm}%
    {\fontsize{9.5}{13}\selectfont\color{mutedfg}%
      \copyright~\story@copyrightyear~\ifdefempty{\story@author}{\@author}{\story@author}\par}%
    \endgroup
  \end{titlepage}
}

%% ---------------------------------------------------------------------------
%% Bilingual front-matter environments
%% ---------------------------------------------------------------------------
%% storyabstract and \storykeywords take an optional language, en or zh, that
%% defaults to the class language, so a thesis can also carry an abstract in
%% its other language. Chinese text in an English thesis needs the cjk option.
\newcommand{\story@language}{\ifstory@chinese zh\else en\fi}
\newif\ifstory@zhtext
\newcommand{\story@textlanguage}[1]{%
  \edef\story@tempa{#1}\def\story@tempb{zh}%
  \ifx\story@tempa\story@tempb
    \story@zhtexttrue
  \else
    \story@zhtextfalse
    \def\story@tempb{en}%
    \ifx\story@tempa\story@tempb\else
      \ClassError{stys/story}{Unknown language `\story@tempa'}
        {The optional language of storyabstract and \string\storykeywords\space is en or zh.}%
    \fi
  \fi}

\newcommand{\story@clearpage}{%
  \if@openright\cleardoublepage\else\clearpage\fi}

\newenvironment{storyabstract}[1][\story@language]
  {\story@textlanguage{#1}%
   \edef\story@language{\ifstory@zhtext zh\else en\fi}%
   \story@clearpage\phantomsection
   \ifstory@zhtext
     \chapter*{摘要}\markboth{摘要}{摘要}\addcontentsline{toc}{chapter}{摘要}%
   \else
     \chapter*{Abstract}\markboth{Abstract}{Abstract}\addcontentsline{toc}{chapter}{Abstract}%
   \fi}
  {\clearpage}

\newcommand{\storykeywords}[2][\story@language]{%
  \story@textlanguage{#1}%
  \par\addvspace{0.85\baselineskip}\noindent
  {\bfseries\color{mutedfg}\ifstory@zhtext 关键词：\else Keywords:\hspace{0.45em}\fi}%
  {\color{inkfg}#2}\par}

\ifstory@chinese
  \newenvironment{storyacknowledgements}
    {\story@clearpage\phantomsection\chapter*{致谢}\markboth{致谢}{致谢}\addcontentsline{toc}{chapter}{致谢}}
    {\clearpage}

  \newenvironment{storydeclaration}
    {\story@clearpage\phantomsection\chapter*{声明}\markboth{声明}{声明}\addcontentsline{toc}{chapter}{声明}}
    {\clearpage}
\else
  \newenvironment{storyacknowledgements}
    {\story@clearpage\phantomsection\chapter*{Acknowledgements}\markboth{Acknowledgements}{Acknowledgements}\addcontentsline{toc}{chapter}{Acknowledgements}}
    {\clearpage}

  \newenvironment{storydeclaration}
    {\story@clearpage\phantomsection\chapter*{Declaration}\markboth{Declaration}{Declaration}\addcontentsline{toc}{chapter}{Declaration}}
    {\clearpage}
\fi

\endinput
