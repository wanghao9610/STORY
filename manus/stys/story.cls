\NeedsTeXFormat{LaTeX2e}
\ProvidesClass{stys/story}[2026/12/17 v0.6 English and Chinese STORY thesis class]

\newif\ifstory@draft
\newif\ifstory@chinese
\newif\ifstory@cjk
\newif\ifstory@natbib
\newif\ifstory@authoryear
\newif\ifstory@papersize
\newif\ifstory@openopt
\story@draftfalse
\story@chinesefalse
\story@cjkfalse
\story@natbibtrue
\story@authoryearfalse
\story@papersizefalse
\story@openoptfalse
\def\story@fontset{fandol}

\def\story@split@eq#1=#2\story@nil{%
  \def\story@opt@key{#1}%
  \def\story@opt@val{#2}%
}
\def\story@strip@mark#1\story@mark#2\story@nil{#1}
\def\story@ends@paper#1paper\story@mark#2\story@nil{%
  \def\story@opt@tail{#2}%
}
\def\story@key@fontset{fontset}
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
    \fi\fi\fi\fi
  \fi
}
\ProcessOptions\relax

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

\ifstory@chinese
  \edef\story@load@base{%
    \noexpand\LoadClass[UTF8,scheme=chinese,fontset=\story@fontset,zihao=-4]{ctexbook}%
  }
  \story@load@base
\else
  \LoadClass[12pt]{book}
\fi

%% Default to A4 only when the entry point did not select another paper size
%% (such as letterpaper, b5paper, or paper=...).
\ifstory@papersize\else
  \PassOptionsToPackage{a4paper}{geometry}
\fi
\RequirePackage[margin=1in,bindingoffset=0.25in]{geometry}
%% The cjk option lets an English thesis typeset Chinese text, such as a
%% required Chinese abstract: under XeLaTeX or LuaLaTeX it loads ctex with the
%% configured fontset (default fandol) and scheme=plain, leaving English
%% headings and layout as they are. Under pdfLaTeX it stops with an error; the
%% zh branch ignores it. iftex loads first so a skipped branch still sees
%% \iftutex as a conditional.
\RequirePackage{iftex}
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
  \ifstory@cjk\else
    \iftutex\else
      \RequirePackage[T1]{fontenc}
      \RequirePackage{lmodern}
    \fi
  \fi
\fi
\RequirePackage{microtype}
\RequirePackage{setspace}
\RequirePackage{xcolor}
\RequirePackage{graphicx}
\RequirePackage{booktabs}
\RequirePackage{amsmath,amssymb}
\ifstory@natbib
  \ifstory@authoryear
    \RequirePackage[authoryear]{natbib}
  \else
    \RequirePackage[numbers,sort&compress]{natbib}
  \fi
\fi
\RequirePackage{hyperref}
\RequirePackage[nameinlink,noabbrev]{cleveref}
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

\definecolor{StoryBlue}{HTML}{173B57}
\definecolor{StoryGold}{HTML}{B58A3A}
\hypersetup{pdfencoding=auto,colorlinks=true,linkcolor=StoryBlue,citecolor=StoryBlue,urlcolor=StoryBlue}
\onehalfspacing
\setcounter{secnumdepth}{3}
\setcounter{tocdepth}{2}
\raggedbottom

\newcommand{\story@title}{}
\newcommand{\story@author}{}
\let\story@orig@title\title
\let\story@orig@author\author
\renewcommand{\title}[1]{\gdef\story@title{#1}\story@orig@title{#1}}
\renewcommand{\author}[1]{\gdef\story@author{#1}\story@orig@author{#1}}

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

\renewcommand{\maketitle}{%
  \begin{titlepage}
    \centering
    {\Large\bfseries\color{StoryBlue}\@title\par}
    \vspace{2.5cm}
    \ifstory@chinese
      {\large 作者：\@author\par}
    \else
      {\large by\par}
      \vspace{0.5cm}
      {\Large\@author\par}
    \fi
    \vfill
    \ifx\story@submissionstatement\@empty\else
      {\story@submissionstatement\par}
      \vspace{0.4cm}
    \fi
    {\large\bfseries\story@degree\par}
    \vspace{0.8cm}
    {\story@department\par}
    {\story@university\par}
    \vspace{0.8cm}
    {\story@graduationdate\par}
    \vfill
    \ifstory@chinese
      {指导教师：\story@advisor\par}
      \ifx\story@committee\@empty\else
        \vspace{0.4cm}
        {学位评定委员会：\story@committee\par}
      \fi
    \else
      {Advisor: \story@advisor\par}
      \ifx\story@committee\@empty\else
        \vspace{0.4cm}
        {Committee: \story@committee\par}
      \fi
    \fi
    \vfill
    {\copyright\ \story@copyrightyear\ \@author\par}
  \end{titlepage}
}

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
   \story@clearpage\phantomsection
   \ifstory@zhtext
     \chapter*{摘要}\addcontentsline{toc}{chapter}{摘要}%
   \else
     \chapter*{Abstract}\addcontentsline{toc}{chapter}{Abstract}%
   \fi}
  {\clearpage}

\newcommand{\storykeywords}[2][\story@language]{%
  \story@textlanguage{#1}%
  \par\medskip\noindent\textbf{\ifstory@zhtext 关键词：\else Keywords: \fi}#2}

\ifstory@chinese
  \newenvironment{storyacknowledgements}
    {\story@clearpage\phantomsection\chapter*{致谢}\addcontentsline{toc}{chapter}{致谢}}
    {\clearpage}

  \newenvironment{storydeclaration}
    {\story@clearpage\phantomsection\chapter*{声明}\addcontentsline{toc}{chapter}{声明}}
    {\clearpage}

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
  \crefname{appendix}{附录}{附录}
  \Crefname{chapter}{章}{章}
  \Crefname{section}{节}{节}
  \Crefname{figure}{图}{图}
  \Crefname{table}{表}{表}
  \Crefname{equation}{式}{式}
  \Crefname{appendix}{附录}{附录}

  \crefformat{chapter}{第~#2#1#3~章}
  \Crefformat{chapter}{第~#2#1#3~章}
  \crefrangeformat{chapter}{第~#3#1#4~章至第~#5#2#6~章}
  \Crefrangeformat{chapter}{第~#3#1#4~章至第~#5#2#6~章}
  \crefmultiformat{chapter}{第~#2#1#3~章}{和第~#2#1#3~章}{、第~#2#1#3~章}{和第~#2#1#3~章}
  \Crefmultiformat{chapter}{第~#2#1#3~章}{和第~#2#1#3~章}{、第~#2#1#3~章}{和第~#2#1#3~章}
  \crefrangemultiformat{chapter}{第~#3#1#4~章至第~#5#2#6~章}{和第~#3#1#4~章至第~#5#2#6~章}{、第~#3#1#4~章至第~#5#2#6~章}{和第~#3#1#4~章至第~#5#2#6~章}
  \Crefrangemultiformat{chapter}{第~#3#1#4~章至第~#5#2#6~章}{和第~#3#1#4~章至第~#5#2#6~章}{、第~#3#1#4~章至第~#5#2#6~章}{和第~#3#1#4~章至第~#5#2#6~章}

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

  \crefformat{appendix}{附录~#2#1#3}
  \Crefformat{appendix}{附录~#2#1#3}
  \crefrangeformat{appendix}{附录~#3#1#4~至附录~#5#2#6}
  \Crefrangeformat{appendix}{附录~#3#1#4~至附录~#5#2#6}
  \crefmultiformat{appendix}{附录~#2#1#3}{~和附录~#2#1#3}{、附录~#2#1#3}{~和附录~#2#1#3}
  \Crefmultiformat{appendix}{附录~#2#1#3}{~和附录~#2#1#3}{、附录~#2#1#3}{~和附录~#2#1#3}
  \crefrangemultiformat{appendix}{附录~#3#1#4~至附录~#5#2#6}{~和附录~#3#1#4~至附录~#5#2#6}{、附录~#3#1#4~至附录~#5#2#6}{~和附录~#3#1#4~至附录~#5#2#6}
  \Crefrangemultiformat{appendix}{附录~#3#1#4~至附录~#5#2#6}{~和附录~#3#1#4~至附录~#5#2#6}{、附录~#3#1#4~至附录~#5#2#6}{~和附录~#3#1#4~至附录~#5#2#6}
\else
  \newenvironment{storyacknowledgements}
    {\story@clearpage\phantomsection\chapter*{Acknowledgements}\addcontentsline{toc}{chapter}{Acknowledgements}}
    {\clearpage}

  \newenvironment{storydeclaration}
    {\story@clearpage\phantomsection\chapter*{Declaration}\addcontentsline{toc}{chapter}{Declaration}}
    {\clearpage}
\fi

\endinput
