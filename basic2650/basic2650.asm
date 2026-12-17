*  basic2650 : small floating point BASIC for the 2650 + PIPBUG
*  An original interpreter, written for as2650.
*
*  Machine dependent code : see MACHINE INTERFACE below.
*  Assemble : as2650 -x -p basic2650.pip basic2650.asm
*  Load     : L  (then send basic2650.pip)
*  G440 = cold start (program erased)   G443 = warm start (program kept)
*
*  Commands   : NEW (N), LIST (L) [n[-m]], RUN (R), BYE (to PIPBUG)
*               SAVE (send the program as text), LOAD (receive it)
*  Break      : Ctrl-C stops a program, a listing or an INPUT
*  Statements : LET, PRINT (PR, ?), INPUT, IF..THEN, GOTO, GOSUB,
*               RETURN, ON..GOTO/GOSUB, FOR..TO..STEP, NEXT, REM,
*               END, STOP
*               ':' between statements
*  Numbers    : BCD floating point, 6 digits
*  Operators  : + - * / ^
*  Variables  : A, A0..Z9, and 24 longer names (2 characters count)
*  Strings    : A$, A0$..Z9$, 127 characters, + and comparisons
*               LEN ASC VAL CHR$ STR$ LEFT$ RIGHT$ MID$
*  Functions  : ABS INT ROUND SGN SQR RND TAB FRE
*               SIN COS TAN ATN LOG EXP
*  Arrays     : DIM A(n[,m]), A$(n[,m]) ; 10 elements without DIM
*  Data       : READ, DATA, RESTORE
*  Booleans   : = <> < > <= >= NOT AND OR ; true is -1, false is 0
*               (AND, OR, NOT are logical, not bit by bit)
*  User       : DEF FNA(X)=expression
*
*  Memory : the first 8K page holds the interpreter and its variables,
*  the second one (from PAGE2) more code. Branches reach any page, but
*  a data instruction only reaches its own page : the code of the
*  second page reads the variables of the first one through pointers.
*
*  Program line in memory : number (2), record length (1), text, 0
*  The program ends with a byte H'FF'. In the text each keyword is one
*  byte (token, H'81' and up) ; spaces, strings, REM and DATA are kept
*  as typed. LIST and SAVE write the keywords back.
*
R0       EQU     0
R1       EQU     1
R2       EQU     2
R3       EQU     3
EQ       EQU     0
GT       EQU     1
LT       EQU     2
UN       EQU     3
*
*  PSL bits
RS       EQU     H'10'
WC       EQU     H'08'
COM      EQU     H'02'
*
*======================================================================
*  MACHINE INTERFACE : everything which depends on the computer and on
*  its monitor is in this page. Adapt it and assemble again.
*
*  CHIN : wait for a character, return it in R0 (7 bits), NO echo,
*         the interpreter does the echo itself.
*  COUT : send the character in R0.
*
*  Both routines, those of PIPBUG or yours, must
*    - keep R1, R2 and R3 (register bank 0),
*    - return with RS = 0 and WC = 0, and leave COM unchanged,
*    - use at most 4 levels of the hardware stack, the call included
*      in the 8 levels : the interpreter may already use 4.
*  The interpreter starts above the PIPBUG RAM (H'0400'-H'043F').
*======================================================================
CHIN     EQU     H'0286'           PIPBUG : read a character
COUT     EQU     H'02B4'           PIPBUG : write a character
MONITOR  EQU     H'0000'           BYE jumps there
BASORG   EQU     H'0440'           start of the interpreter
PGEND    EQU     H'7F00'           first address after the RAM used
CTRLC    EQU     3
*
*  2651 UART, used only by CHKBRK to see a Ctrl-C while running
UDATA    EQU     H'7FFC'
USTAT    EQU     H'7FFD'
RXRDY    EQU     H'02'             status : a character has arrived
*
         ORG     BASORG
*
START    BCTA,UN COLD              G440 (cold start)
         BCTA,UN WARM              G443 (program kept)
*
*  CHKBRK : called between statements and during LIST. Return if the
*  user does not ask to stop, else BCTA,UN ERBRK. R0 and the condition
*  code may be changed, R1, R2 and R3 must be kept.
CHKBRK   LODA,R0 *AUSTAT
         ANDI,R0 RXRDY
         RETC,EQ                   nothing received
         LODA,R0 *AUDATA
         ANDI,R0 H'7F'
         COMI,R0 CTRLC
         BCTA,EQ ERBRK
         RETC,UN
AUSTAT   ACON    USTAT
AUDATA   ACON    UDATA
*
*  Without a 2651 (original PIPBUG, serial line on SENSE and FLAG) :
*  replace CHKBRK, from its label to AUDATA, by one of these.
*
*  1) no break at all :
*  CHKBRK   RETC,UN
*
*  2) break when the SENSE input is busy (BREAK key, or a key held
*     down). Not tested ; SENSE is taken as 1 when the line is idle.
*  CHKBRK   SPSU                      bit 7 = SENSE
*           ANDI,R0 H'80'
*           RETC,LT                   idle
*  BRKW     SPSU                      wait for the end
*           ANDI,R0 H'80'
*           BCTR,EQ BRKW
*           BCTA,UN ERBRK
*======================================================================
*
*
LINMAX   EQU     127               longest input line
VSMAX    EQU     80                value stack : 16 values of 5 bytes
SSIZE    EQU     768               string stack (temporary strings)
STRMAX   EQU     127               longest string
*  function codes, on the operator stack
FLEN     EQU     H'81'
FASC     EQU     H'82'
FVAL     EQU     H'83'
FCHR     EQU     H'84'
FSTR     EQU     H'85'
FLEFT    EQU     H'86'             the codes from here take 2 arguments
FRIGHT   EQU     H'87'
FMID     EQU     H'88'
FABS     EQU     H'89'             the codes from here are in PAGE2
FINT     EQU     H'8A'
FSGN     EQU     H'8B'
FSQR     EQU     H'8C'
FRND     EQU     H'8D'
FROUND   EQU     H'8E'
FTAB     EQU     H'8F'
FFRE     EQU     H'90'
*  other tokens of the program text (functions use their codes)
TKTO     EQU     H'91'
TKSTEP   EQU     H'92'
TKTHEN   EQU     H'93'
TKAND    EQU     H'94'
TKOR     EQU     H'95'
TKFN     EQU     H'96'
TKNOT    EQU     H'97'
FSIN     EQU     H'98'             the codes from here are in MATHFN
FCOS     EQU     H'99'
FTAN     EQU     H'9A'
FATN     EQU     H'9B'
FLOG     EQU     H'9C'
FEXP     EQU     H'9D'
*  statements and commands, in the order of STTAB
TKSTMT   EQU     H'A0'
TKDIM    EQU     H'A0'
TKREAD   EQU     H'A1'
TKDATA   EQU     H'A2'
TKREST   EQU     H'A3'
TKFOR    EQU     H'A4'
TKNEXT   EQU     H'A5'
TKPRINT  EQU     H'A6'
TKPR     EQU     H'A7'
TKLET    EQU     H'A8'
TKIF     EQU     H'A9'
TKGOTO   EQU     H'AA'
TKGOSUB  EQU     H'AB'
TKRET    EQU     H'AC'
TKINPUT  EQU     H'AD'
TKREM    EQU     H'AE'
TKEND    EQU     H'AF'
TKSTOP   EQU     H'B0'
TKRUN    EQU     H'B1'
TKSAVE   EQU     H'B2'
TKLOAD   EQU     H'B3'
TKLIST   EQU     H'B4'
TKNEW    EQU     H'B5'
TKBYE    EQU     H'B6'
TKON     EQU     H'B7'
TKDEF    EQU     H'B8'
TKMAX    EQU     H'B8'
OPFN     EQU     H'E0'             + letter : call of FNx
FANUM    EQU     H'A0'             + letter : numeric array
FASTR    EQU     H'C0'             + letter : string array
PAGE2    EQU     H'2000'
OSMAX    EQU     24                operator stack
GSMAX    EQU     48                GOSUB stack : 8 levels of 6 bytes
FRLEN    EQU     15                one FOR entry
FSMAX    EQU     120               FOR stack : 8 loops
CR       EQU     13
LF       EQU     10
*
*----------------------------------------------------------------------
*  Start
*----------------------------------------------------------------------
COLD     CPSL    RS+WC
         PPSL    COM               unsigned compares
*        print the sum of the code bytes, to detect a bad load
         LODI,R0 START/256
         STRA,R0 PTR
         LODI,R0 START-START/256*256
         STRA,R0 PTR+1
         LODI,R0 0
         STRA,R0 CKHI
         STRA,R0 CKLO
CKLOOP   LODA,R0 CKLO
         ADDA,R0 *PTR              CK = CK + byte
         STRA,R0 CKLO
         TPSL    H'01'             carry ?
         BCFR,EQ CKNEXT
         LODA,R0 CKHI
         ADDI,R0 1
         STRA,R0 CKHI
CKNEXT   LODA,R0 PTR+1
         ADDI,R0 1
         STRA,R0 PTR+1
         BCFR,EQ CKTEST
         LODA,R0 PTR
         ADDI,R0 1
         STRA,R0 PTR
CKTEST   LODA,R0 PTR               end of the first block ?
         COMI,R0 CODEND/256
         BCFR,EQ CKSECND
         LODA,R0 PTR+1
         COMI,R0 CODEND-CODEND/256*256
         BCFR,EQ CKSECND
         LODI,R0 PAGE2/256         go on with the second block
         STRA,R0 PTR
         LODI,R0 PAGE2-PAGE2/256*256
         STRA,R0 PTR+1
         BCTA,UN CKLOOP
CKSECND  LODA,R0 PTR
         COMI,R0 CODE2END/256
         BCFA,EQ CKLOOP
         LODA,R0 PTR+1
         COMI,R0 CODE2END-CODE2END/256*256
         BCFA,EQ CKLOOP
         LODA,R2 CKHI
         BSTA,UN PRHEX
         LODA,R2 CKLO
         BSTA,UN PRHEX
         BSTA,UN CRLF
         BSTA,UN DONEW
         BCTR,UN BANNER
*
WARM     CPSL    RS+WC
         PPSL    COM
BANNER   LODI,R0 0
         STRA,R0 LOADFL
         LODI,R2 MSGHI-MSGS
         BSTA,UN PRMSG
         BSTA,UN CRLF
*
*----------------------------------------------------------------------
*  Editor : read a line, store it or execute it
*----------------------------------------------------------------------
MAIN     LODA,R0 LOADFL            no prompt during a LOAD
         COMI,R0 0
         BCFR,EQ MREAD
         LODI,R0 A'>'
         BSTA,UN PUTC
MREAD    LODI,R0 1                 for a Ctrl-C while typing
         STRA,R0 DIRECT
         LODI,R0 LINE/256
         STRA,R0 BUFP
         LODI,R0 LINE-LINE/256*256
         STRA,R0 BUFP+1
         LODI,R0 0
         STRA,R0 RAWFL
         STRA,R0 TOSTR
         STRA,R0 SAVFL
         BSTA,UN GETLINE
         BSTA,UN TOKLIN            keywords become tokens
         LODI,R0 LINE/256
         STRA,R0 TP
         LODI,R0 LINE-LINE/256*256
         STRA,R0 TP+1
         LODI,R0 1
         STRA,R0 DIRECT
         LODI,R0 0
         STRA,R0 ERRFL
         LODA,R0 LOADFL
         COMI,R0 0
         BCFA,EQ LDLINE
MFIRST   BSTA,UN PEEKC
         COMI,R0 A'>'              a prompt captured with a SAVE
         BCFR,EQ MGOT
         BSTA,UN SKIPC
         BCTR,UN MFIRST
MGOT     COMI,R0 0
         BCTA,EQ MAIN
         SUBI,R0 A'0'
         COMI,R0 10
         BCFA,LT STMT              no line number : execute now
         BCTA,UN EDIT
*
*----------------------------------------------------------------------
*  SAVE and LOAD : the program travels as plain text
*  LOADFL : 1 = waiting for the first line, 2 = lines received
*----------------------------------------------------------------------
STSAVE   LODI,R0 1
         STRA,R0 SAVFL
         LODI,R0 0
         STRA,R0 NUM
         STRA,R0 NUM+1
         LODI,R0 H'FE'
         STRA,R0 LAST
         STRA,R0 LAST+1
         BCTA,UN LSGO
*
STLOAD   LODI,R0 1
         STRA,R0 LOADFL
         BCTA,UN MAIN
*
*  one received line : only the numbered lines are kept
LDLINE   BSTA,UN PEEKC
         COMI,R0 0
         BCTR,EQ LDEMPTY
         SUBI,R0 A'0'
         COMI,R0 10
         BCFA,LT MAIN
         LODA,R0 LOADFL
         COMI,R0 1
         BCFR,EQ LDSTORE
         BSTA,UN DONEW             the old program goes now
         LODI,R0 2
         STRA,R0 LOADFL
LDSTORE  LODI,R0 A'.'
         BSTA,UN PUTC
         BCTA,UN EDIT
*        an empty line ends the LOAD, once something was received
LDEMPTY  LODA,R0 LOADFL
         COMI,R0 2
         BCFA,EQ MAIN
LDQUIT   LODI,R0 0
         STRA,R0 LOADFL
         BSTA,UN CRLF
         BCTA,UN MAIN
*
*----------------------------------------------------------------------
*  Insert, replace or delete a program line
*----------------------------------------------------------------------
EDIT     LODI,R0 0                 the stacks point in the old text
         STRA,R0 GSP
         STRA,R0 FSP
         BSTA,UN CLRARR            the arrays are lost
         BSTA,UN GETNUM
         BSTA,UN PEEKC             skip the blanks before the text
         BSTA,UN FINDLN            FP = first line >= NUM
         BCFR,EQ EDNEW             not found
*        delete the old line : move everything after it down
         BSTA,UN FPNEXT            SRC = FP + length
         LODA,R0 FP
         STRA,R0 DST
         LODA,R0 FP+1
         STRA,R0 DST+1
EDDEL    LODA,R0 *SRC
         STRA,R0 *DST
         LODA,R0 SRC               was it the end marker ?
         COMA,R0 PEND
         BCFR,EQ EDDNXT
         LODA,R0 SRC+1
         COMA,R0 PEND+1
         BCTR,EQ EDDEND
EDDNXT   BSTA,UN INCSRC
         BSTA,UN INCDST
         BCTR,UN EDDEL
EDDEND   LODA,R0 DST
         STRA,R0 PEND
         LODA,R0 DST+1
         STRA,R0 PEND+1
*        add the new line, if there is some text
EDNEW    LODA,R0 *TP
         COMI,R0 0
         BCTA,EQ MAIN
         LODI,R3 0                 R3 = length of the text
EDLEN    LODA,R0 *TP,R3
         COMI,R0 0
         BCTR,EQ EDLEND
         ADDI,R3 1
         BCTR,UN EDLEN
EDLEND   ADDI,R3 4                 number, length, text, 0
         STRA,R3 RLEN
         LODA,R0 PEND+1            DST = PEND + RLEN
         ADDZ    R3
         STRA,R0 DST+1
         LODA,R0 PEND
         TPSL    H'01'
         BCFR,EQ EDNOC
         ADDI,R0 1
EDNOC    STRA,R0 DST
         COMI,R0 PGEND/256         room enough ?
         BCFA,LT ERMEM
         LODA,R0 PEND
         STRA,R0 SRC
         LODA,R0 PEND+1
         STRA,R0 SRC+1
         LODA,R0 DST
         STRA,R0 PEND
         LODA,R0 DST+1
         STRA,R0 PEND+1
EDUP     LODA,R0 *SRC              move up, from the end to FP
         STRA,R0 *DST
         LODA,R0 SRC
         COMA,R0 FP
         BCFR,EQ EDUNXT
         LODA,R0 SRC+1
         COMA,R0 FP+1
         BCTR,EQ EDPUT
EDUNXT   BSTA,UN DECSRC
         BSTA,UN DECDST
         BCTR,UN EDUP
EDPUT    LODA,R0 NUM               write the new record at FP
         STRA,R0 *FP
         LODI,R3 1
         LODA,R0 NUM+1
         STRA,R0 *FP,R3
         LODI,R3 2
         LODA,R0 RLEN
         STRA,R0 *FP,R3
         LODA,R0 FP+1              DST = FP + 3
         ADDI,R0 3
         STRA,R0 DST+1
         LODA,R0 FP
         TPSL    H'01'
         BCFR,EQ EDNOC2
         ADDI,R0 1
EDNOC2   STRA,R0 DST
         LODI,R3 0
EDCPY    LODA,R0 *TP,R3
         STRA,R0 *DST,R3
         COMI,R0 0
         BCTA,EQ MAIN
         ADDI,R3 1
         BCTR,UN EDCPY
*
*----------------------------------------------------------------------
*  Statements
*----------------------------------------------------------------------
STMT     BSTA,UN PEEKC
         COMI,R0 0
         BCTA,EQ NEXTST
         COMI,R0 A':'
         BCTA,EQ NEXTST
         COMI,R0 A'?'
         BCFR,EQ STNOTQ
         BSTA,UN SKIPC
         BCTA,UN DOPRINT
STNOTQ   COMI,R0 TKSTMT
         BCTR,LT STASG
         COMI,R0 TKMAX
         BCTA,GT ERSYN
         SUBI,R0 TKSTMT            jump through STTAB
         STRZ    R1
         ADDZ    R1
         STRZ    R1
         LODA,R0 STTAB,R1
         STRA,R0 JMPV
         LODA,R0 STTAB+1,R1
         STRA,R0 JMPV+1
         BSTA,UN SKIPC
         BCTA,UN *JMPV
*        assignment without LET ?  letter [digit] [$] = or (
STASG    BSTA,UN ISLET
         BCFA,LT ERSYN
         BSTA,UN SAVETP
         BSTA,UN GETVAR
         BSTA,UN PEEKC
         COMI,R0 A'='
         BCTR,EQ STLET
         COMI,R0 A'('
         BCTR,EQ STLET
*        short commands : L (LIST), R (RUN), N (NEW)
         BSTA,UN RESTTP
         BSTA,UN PEEKC
         BSTA,UN SKIPC             R0 is kept
         COMI,R0 A'L'
         BCTA,EQ STLIST
         COMI,R0 A'R'
         BCTA,EQ STRUN
         COMI,R0 A'N'
         BCTA,EQ STNEW
         BCTA,UN ERSYN
STLET    BSTA,UN RESTTP
         BCTA,UN DOLET
*
STTAB    ACON    DODIM
         ACON    DOREAD
         ACON    DOREM             DATA
         ACON    DOREST
         ACON    DOFOR
         ACON    DONEXT
         ACON    DOPRINT
         ACON    DOPRINT           PR
         ACON    DOLET
         ACON    DOIF
         ACON    DOGOTO
         ACON    DOGOSUB
         ACON    DORET
         ACON    DOINPUT
         ACON    DOREM
         ACON    DOEND
         ACON    DOEND             STOP
         ACON    STRUN
         ACON    STSAVE
         ACON    STLOAD
         ACON    STLIST
         ACON    STNEW
         ACON    DOBYE
         ACON    DOON
         ACON    DODEF
*
*----------------------------------------------------------------------
*  end of a statement
NEXTST   BSTA,UN CHKBRK
         BSTA,UN PEEKC
         COMI,R0 A':'
         BCFR,EQ NSEND
         BSTA,UN SKIPC
         BCTA,UN STMT
NSEND    COMI,R0 0
         BCFA,EQ ERSYN
NEXTLN   LODA,R0 DIRECT
         COMI,R0 0
         BCFA,EQ MAIN
         LODA,R0 CUR               CUR = CUR + length
         STRA,R0 FP
         LODA,R0 CUR+1
         STRA,R0 FP+1
         BSTA,UN FPNEXT
         LODA,R0 SRC
         STRA,R0 CUR
         LODA,R0 SRC+1
         STRA,R0 CUR+1
RUNLINE  LODA,R0 *CUR
         COMI,R0 H'FF'
         BCTA,EQ MAIN              end of the program
         BSTA,UN CHKBRK
         LODA,R0 CUR+1             TP = CUR + 3
         ADDI,R0 3
         STRA,R0 TP+1
         LODA,R0 CUR
         TPSL    H'01'
         BCFR,EQ RLNOC
         ADDI,R0 1
RLNOC    STRA,R0 TP
         BCTA,UN STMT
*
DONEW    LODI,R0 PROG/256
         STRA,R0 PEND
         LODI,R0 PROG-PROG/256*256
         STRA,R0 PEND+1
         LODI,R0 H'FF'
         STRA,R0 *PEND
CLRRUN   LODI,R1 48                forget the long names
         LODI,R0 0
CVNAM    STRA,R0 XNAMES,R1,-
         BRNR,R1 CVNAM
         LODI,R0 0                 clear variables and stacks
         STRA,R0 FSP
         STRA,R0 GSP
         STRA,R0 COL
         LODI,R0 SVARS/256
         STRA,R0 DST
         LODI,R0 SVARS-SVARS/256*256
         STRA,R0 DST+1
CVLOOP   LODI,R0 0
         STRA,R0 *DST
         BSTA,UN INCDST
         LODA,R0 DST
         COMI,R0 VEND/256
         BCFR,EQ CVLOOP
         LODA,R0 DST+1
         COMI,R0 VEND-VEND/256*256
         BCFR,EQ CVLOOP
         BCTA,UN CLRARR
*
STNEW    BSTA,UN DONEW
         BCTA,UN MAIN
*
STRUN    BSTA,UN CLRRUN
         LODI,R0 0
         STRA,R0 DIRECT
         LODI,R0 PROG/256
         STRA,R0 CUR
         LODI,R0 PROG-PROG/256*256
         STRA,R0 CUR+1
         BCTA,UN RUNLINE
*
DOEND    BCTA,UN MAIN
*
*  back to PIPBUG, the program stays in memory (G443 to return)
DOBYE    BCTA,UN MONITOR
*
DOREM    BCTA,UN NEXTLN
*
*----------------------------------------------------------------------
*  LIST [n[-m]]
*----------------------------------------------------------------------
STLIST   LODI,R0 0
         STRA,R0 NUM
         STRA,R0 NUM+1
         LODI,R0 H'FE'             last line to list
         STRA,R0 LAST
         STRA,R0 LAST+1
         BSTA,UN PEEKC
         COMI,R0 0
         BCTA,EQ LSGO
         BSTA,UN GETNUM
         LODA,R0 NUM
         STRA,R0 LAST
         LODA,R0 NUM+1
         STRA,R0 LAST+1
         BSTA,UN PEEKC
         COMI,R0 A'-'
         BCFR,EQ LSGO
         BSTA,UN SKIPC
         LODA,R0 NUM
         STRA,R0 FIRST
         LODA,R0 NUM+1
         STRA,R0 FIRST+1
         BSTA,UN GETNUM
         LODA,R0 NUM
         STRA,R0 LAST
         LODA,R0 NUM+1
         STRA,R0 LAST+1
         LODA,R0 FIRST
         STRA,R0 NUM
         LODA,R0 FIRST+1
         STRA,R0 NUM+1
LSGO     BSTA,UN FINDLN
LSLINE   LODA,R0 *FP
         COMI,R0 H'FF'
         BCTA,EQ LSEND
         BSTA,UN CHKBRK
         LODA,R0 *FP
         STRA,R0 NUM
         LODI,R3 1
         LODA,R0 *FP,R3
         STRA,R0 NUM+1
         LODA,R0 LAST              NUM > LAST : finished
         COMA,R0 NUM
         BCTA,LT MAIN
         BCTR,GT LSSHOW
         LODA,R0 LAST+1
         COMA,R0 NUM+1
         BCTA,LT MAIN
LSSHOW   BSTA,UN PRNUM16
         LODI,R0 A' '
         BSTA,UN PUTC
         LODI,R0 0                 not 0 : no token in what follows
         STRA,R0 QUOTE
         LODI,R3 3
LSTEXT   LODA,R0 *FP,R3
         COMI,R0 0
         BCTR,EQ LSEOL
         COMI,R0 A'"'
         BCFR,EQ LSNQ
         LODA,R2 QUOTE
         EORI,R2 1
         STRA,R2 QUOTE
         BCTR,UN LSCH
LSNQ     COMI,R0 H'80'
         BCTR,LT LSCH
         LODA,R2 QUOTE
         COMI,R2 0
         BCFR,EQ LSCH
         BSTA,UN PRTOK             write the keyword
         LODA,R0 *FP,R3
         COMI,R0 TKREM
         BCTR,EQ LSRAW
         COMI,R0 TKDATA
         BCFR,EQ LSNEXT
LSRAW    LODI,R0 2
         STRA,R0 QUOTE
         BCTR,UN LSNEXT
LSCH     BSTA,UN PUTC
LSNEXT   ADDI,R3 1
         BCTR,UN LSTEXT
LSEOL    BSTA,UN CRLF
         BSTA,UN FPNEXT
         LODA,R0 SRC
         STRA,R0 FP
         LODA,R0 SRC+1
         STRA,R0 FP+1
         BCTA,UN LSLINE
*
*  after SAVE, the empty line which ends a LOAD
LSEND    LODA,R0 SAVFL
         COMI,R0 0
         BCTA,EQ MAIN
         BSTA,UN CRLF
         BCTA,UN MAIN
*
*----------------------------------------------------------------------
*  GOTO, GOSUB, RETURN
*----------------------------------------------------------------------
DOGOTO   BSTA,UN GETNUM
GOLINE   BSTA,UN FINDLN
         BCFA,EQ ERNOGO
         LODA,R0 FP
         STRA,R0 CUR
         LODA,R0 FP+1
         STRA,R0 CUR+1
         LODI,R0 0
         STRA,R0 DIRECT
         BCTA,UN RUNLINE
*
DOGOSUB  BSTA,UN GETNUM
GSPUSH   LODA,R1 GSP               NUM = line, TP = where to return
         COMI,R1 GSMAX
         BCFA,LT ERMEM
         LODA,R0 TP                push TP, CUR, DIRECT
         STRA,R0 *AGSTK,R1
         ADDI,R1 1
         LODA,R0 TP+1
         STRA,R0 *AGSTK,R1
         ADDI,R1 1
         LODA,R0 CUR
         STRA,R0 *AGSTK,R1
         ADDI,R1 1
         LODA,R0 CUR+1
         STRA,R0 *AGSTK,R1
         ADDI,R1 1
         LODA,R0 DIRECT
         STRA,R0 *AGSTK,R1
         ADDI,R1 1
         LODA,R0 FSP
         STRA,R0 *AGSTK,R1
         ADDI,R1 1
         STRA,R1 GSP
         BCTA,UN GOLINE
*
*  the whole list is read first, so that RETURN resumes after it
DOON     BSTA,UN EXPR
         BSTA,UN CHKNUM
         BSTA,UN TOBYTE
         STRA,R0 ONCNT             items still to skip, + 1
         BSTA,UN PEEKC
         COMI,R0 TKGOTO
         BCTR,EQ ONKEEP
         COMI,R0 TKGOSUB
         BCFA,EQ ERSYN
ONKEEP   STRA,R0 ONKIND
         BSTA,UN SKIPC
         LODI,R0 0
         STRA,R0 ONHIT
ONLIST   BSTA,UN GETNUM
         LODA,R0 ONCNT
         COMI,R0 0
         BCTR,EQ ONSEP
         SUBI,R0 1
         STRA,R0 ONCNT
         COMI,R0 0
         BCFR,EQ ONSEP
         LODA,R0 NUM               this is the one
         STRA,R0 ONNUM
         LODA,R0 NUM+1
         STRA,R0 ONNUM+1
         LODI,R0 1
         STRA,R0 ONHIT
ONSEP    BSTA,UN PEEKC
         COMI,R0 A','
         BCFR,EQ ONEND
         BSTA,UN SKIPC
         BCTR,UN ONLIST
ONEND    LODA,R0 ONHIT
         COMI,R0 0
         BCTA,EQ NEXTST            out of range : next statement
         LODA,R0 ONNUM
         STRA,R0 NUM
         LODA,R0 ONNUM+1
         STRA,R0 NUM+1
         LODA,R0 ONKIND
         COMI,R0 TKGOTO
         BCTA,EQ GOLINE
         BCTA,UN GSPUSH
*
DORET    LODA,R1 GSP
         COMI,R1 0
         BCTA,EQ ERRET
         SUBI,R1 1
         LODA,R0 *AGSTK,R1
         STRA,R0 FSP               drop the loops of the subroutine
         SUBI,R1 1
         LODA,R0 *AGSTK,R1
         STRA,R0 DIRECT
         SUBI,R1 1
         LODA,R0 *AGSTK,R1
         STRA,R0 CUR+1
         SUBI,R1 1
         LODA,R0 *AGSTK,R1
         STRA,R0 CUR
         SUBI,R1 1
         LODA,R0 *AGSTK,R1
         STRA,R0 TP+1
         SUBI,R1 1
         LODA,R0 *AGSTK,R1
         STRA,R0 TP
         STRA,R1 GSP
         BCTA,UN NEXTST
*
*----------------------------------------------------------------------
*----------------------------------------------------------------------
*  FOR var = start TO limit [STEP step]
*  NEXT [var [,var]]
*
*  One entry of the FOR stack (FRLEN bytes) :
*     0 variable address   2 limit      6 step
*    10 text pointer      12 line      14 direct mode flag
*  As in most BASICs the loop is run once, the test is done by NEXT.
*----------------------------------------------------------------------
DOFOR    BSTA,UN PEEKC
         BSTA,UN ISLET
         BCFA,LT ERSYN
         BSTA,UN GETVAR
         BSTA,UN CHKVAR
         LODA,R0 VPTR
         STRA,R0 LPTR
         LODA,R0 VPTR+1
         STRA,R0 LPTR+1
         BSTA,UN PEEKC
         COMI,R0 A'='
         BCFA,EQ ERSYN
         BSTA,UN SKIPC
         BSTA,UN EXPR              start value
         BSTA,UN CHKNUM
         BSTA,UN STORE
*        a loop on the same variable is replaced, with the inner ones
         LODA,R0 LPTR
         STRA,R0 VPTR
         LODA,R0 LPTR+1
         STRA,R0 VPTR+1
         BSTA,UN FINDFOR
         BCFR,EQ FORTO
         STRA,R1 FSP
FORTO    BSTA,UN PEEKC
         COMI,R0 TKTO
         BCFA,EQ ERSYN
         BSTA,UN SKIPC
         BSTA,UN EXPR              limit
         BSTA,UN CHKNUM
         BSTA,UN PACK
         LODI,R1 4
FORLIM   LODA,R0 PNUM,R1,-
         STRA,R0 FLIM,R1
         BRNR,R1 FORLIM
         LODI,R0 H'40'             default step : 1
         STRA,R0 FSTEP
         LODI,R0 H'10'
         STRA,R0 FSTEP+1
         LODI,R0 0
         STRA,R0 FSTEP+2
         STRA,R0 FSTEP+3
         BSTA,UN PEEKC
         COMI,R0 TKSTEP
         BCFA,EQ FORPSH
         BSTA,UN SKIPC
         BSTA,UN EXPR
         BSTA,UN CHKNUM
         BSTA,UN PACK
         LODI,R1 4
FORSTP   LODA,R0 PNUM,R1,-
         STRA,R0 FSTEP,R1
         BRNR,R1 FORSTP
FORPSH   LODA,R1 FSP               push the entry
         COMI,R1 FSMAX
         BCFA,LT ERMEM
         LODA,R0 LPTR
         STRA,R0 *AFSTK,R1
         LODA,R0 LPTR+1
         STRA,R0 *AFSTK1,R1
         LODI,R2 0
FORCPL   LODA,R0 FLIM,R2           limit and step, 8 bytes
         STRA,R0 *AFSTK2,R1
         ADDI,R1 1
         ADDI,R2 1
         COMI,R2 8
         BCFR,EQ FORCPL
         SUBI,R1 8                 back to the start of the entry
         LODA,R0 TP
         STRA,R0 *AFSTK10,R1
         LODA,R0 TP+1
         STRA,R0 *AFSTK11,R1
         LODA,R0 CUR
         STRA,R0 *AFSTK12,R1
         LODA,R0 CUR+1
         STRA,R0 *AFSTK13,R1
         LODA,R0 DIRECT
         STRA,R0 *AFSTK14,R1
         ADDI,R1 FRLEN
         STRA,R1 FSP
         BCTA,UN NEXTST
*
DONEXT   LODA,R0 FSP
         COMI,R0 0
         BCTA,EQ ERNEXT            NEXT without FOR
         BSTA,UN PEEKC
         BSTA,UN ISLET
         BCFR,LT NXTOP             no name : the innermost loop
         BSTA,UN GETVAR
         BSTA,UN CHKVAR
         BSTA,UN FINDFOR
         BCFA,EQ ERNEXT
         ADDI,R1 FRLEN             forget the inner loops
         STRA,R1 FSP
NXTOP    LODA,R1 FSP
         SUBI,R1 FRLEN
         STRA,R1 FBASE
         LODA,R0 *AFSTK,R1
         STRA,R0 LPTR
         LODA,R0 *AFSTK1,R1
         STRA,R0 LPTR+1
         ADDI,R1 6                 B = step
         BSTA,UN FORNUM
         BSTA,UN ATOB
         LODI,R1 4                 A = variable
NXVAR    LODA,R0 *LPTR,R1,-
         STRA,R0 PNUM,R1
         BRNR,R1 NXVAR
         BSTA,UN UNPACK
         BSTA,UN FADD
         LODA,R0 ERRFL
         COMI,R0 0
         BCFA,EQ EROVF
         BSTA,UN STORE
         LODA,R1 FBASE             B = limit
         ADDI,R1 2
         BSTA,UN FORNUM
         BSTA,UN ATOB
         LODI,R1 4                 A = variable again
NXVAR2   LODA,R0 *LPTR,R1,-
         STRA,R0 PNUM,R1
         BRNR,R1 NXVAR2
         BSTA,UN UNPACK
         BSTA,UN NEGB
         BSTA,UN FADD              A = variable - limit
         LODA,R0 AD+1
         COMI,R0 0
         BCTR,EQ NXLOOP            on the limit : one more turn
         LODA,R1 FBASE
         LODA,R0 *AFSTK6,R1         sign of the step
         ANDI,R0 H'80'
         EORA,R0 ASIGN
         COMI,R0 0
         BCTR,EQ NXEXIT            beyond the limit
NXLOOP   LODA,R1 FBASE             go back after the FOR
         LODA,R0 *AFSTK10,R1
         STRA,R0 TP
         LODA,R0 *AFSTK11,R1
         STRA,R0 TP+1
         LODA,R0 *AFSTK12,R1
         STRA,R0 CUR
         LODA,R0 *AFSTK13,R1
         STRA,R0 CUR+1
         LODA,R0 *AFSTK14,R1
         STRA,R0 DIRECT
         BCTA,UN NEXTST
NXEXIT   LODA,R0 FBASE             pop the loop
         STRA,R0 FSP
         BSTA,UN PEEKC
         COMI,R0 A','
         BCFA,EQ NEXTST
         BSTA,UN SKIPC
         BCTA,UN DONEXT
*
*  A = the packed number at FSTK + R1
FORNUM   LODI,R2 0
FNLOOP   LODA,R0 *AFSTK,R1
         STRA,R0 PNUM,R2
         ADDI,R1 1
         ADDI,R2 1
         COMI,R2 4
         BCFR,EQ FNLOOP
         BCTA,UN UNPACK
*
*  search the loop of the variable at VPTR, from the top
*  condition EQ : found, R1 = start of the entry
FINDFOR  LODA,R1 FSP
FFLOOP   COMI,R1 0
         BCTR,EQ FFNONE
         SUBI,R1 FRLEN
         LODA,R0 *AFSTK,R1
         COMA,R0 VPTR
         BCFR,EQ FFLOOP
         LODA,R0 *AFSTK1,R1
         COMA,R0 VPTR+1
         BCFR,EQ FFLOOP
         RETC,UN                   EQ
FFNONE   LODI,R0 1
         COMI,R0 0                 GT
         RETC,UN
*
*----------------------------------------------------------------------
*  LET
*----------------------------------------------------------------------
DOLET    BSTA,UN LVALUE            variable or array element
         BSTA,UN PEEKC
         COMI,R0 A'='
         BCFA,EQ ERSYN
         BSTA,UN SKIPC
         BSTA,UN EXPR
         BSTA,UN ASSIGN
         BCTA,UN NEXTST
*
*  *LPTR = A
STORE    BSTA,UN PACK
         LODI,R1 4
STLOOP   LODA,R0 PNUM,R1,-
         STRA,R0 *LPTR,R1
         BRNR,R1 STLOOP
         RETC,UN
*
*----------------------------------------------------------------------
*  PRINT items separated by ; or ,
*----------------------------------------------------------------------
DOPRINT  BSTA,UN PEEKC
         COMI,R0 0
         BCTA,EQ PRNL
         COMI,R0 A':'
         BCTA,EQ PRNL
PRITEM   BSTA,UN PEEKC
         COMI,R0 A','              PRINT ,x  or  x,,y
         BCTA,EQ PRCOMMA
         COMI,R0 A';'
         BCTA,EQ PRSEMI
         BSTA,UN EXPR
         LODA,R0 VTYP
         COMI,R0 0
         BCFR,EQ PRSTR
         BSTA,UN PRNUM
         LODI,R0 A' '
         BSTA,UN PUTC
         BCTR,UN PRSEP
PRSTR    LODA,R0 *SPTR
         STRA,R0 SLEN
         LODI,R3 0
PRSLOOP  COMA,R3 SLEN
         BCTR,EQ PRSEP
         ADDI,R3 1
         LODA,R0 *SPTR,R3
         BSTA,UN PUTC
         BCTR,UN PRSLOOP
PRSEP    BSTA,UN PEEKC
         COMI,R0 A';'
         BCTR,EQ PRSEMI
         COMI,R0 A','
         BCTR,EQ PRCOMMA
         COMI,R0 A':'
         BCTR,EQ PRNL
         COMI,R0 0
         BCFA,EQ PRITEM            next item without separator
PRNL     BSTA,UN CRLF
         BCTA,UN NEXTST
PRCOMMA  LODI,R0 A' '              next zone of 13 columns
         BSTA,UN PUTC
         LODA,R0 COL
PRZONE   COMI,R0 13
         BCTR,LT PRZEND
         SUBI,R0 13
         BCTR,UN PRZONE
PRZEND   COMI,R0 0
         BCFR,EQ PRCOMMA
PRSEMI   BSTA,UN SKIPC
         BSTA,UN PEEKC
         COMI,R0 0                 ; or , at the end : no new line
         BCTA,EQ NEXTST
         COMI,R0 A':'
         BCTA,EQ NEXTST
         BCTA,UN PRITEM
*
*----------------------------------------------------------------------
*  INPUT ["text";] var [,var]
*----------------------------------------------------------------------
DOINPUT  LODI,R0 0                 nothing typed yet
         STRA,R0 IHAVE
         BSTA,UN PEEKC
         COMI,R0 A'"'
         BCFR,EQ INVAR
         BSTA,UN SKIPC
INPMT    LODA,R0 *TP
         COMI,R0 0
         BCTA,EQ ERSYN
         BSTA,UN SKIPC
         COMI,R0 A'"'
         BCTR,EQ INPEND
         BSTA,UN PUTC
         BCTR,UN INPMT
INPEND   BSTA,UN PEEKC
         COMI,R0 A';'
         BCFA,EQ ERSYN
         BSTA,UN SKIPC
INVAR    BSTA,UN LVALUE
         LODA,R0 IHAVE             values left on the last line ?
         COMI,R0 0
         BCFA,EQ INITEM            in the second page
INASK    LODI,R0 A'?'
         BSTA,UN PUTC
         LODI,R0 A' '
         BSTA,UN PUTC
         LODI,R0 INBUF/256
         STRA,R0 BUFP
         LODI,R0 INBUF-INBUF/256*256
         STRA,R0 BUFP+1
         LODI,R0 1                 keep the lower case
         STRA,R0 RAWFL
         BSTA,UN GETLINE
         LODI,R0 0
         STRA,R0 RAWFL
         STRA,R0 IPOS
         BCTA,UN INITEM
INMORE   BSTA,UN PEEKC
         COMI,R0 A','
         BCFA,EQ NEXTST
         BSTA,UN SKIPC
         BCTA,UN INVAR
*
*----------------------------------------------------------------------
*  IF expr relation expr [THEN] line or statement
*  relation mask : 1 = less, 2 = equal, 4 = greater
*----------------------------------------------------------------------
DOIF     BSTA,UN EXPR              0 is false
         BSTA,UN CHKNUM
         LODA,R0 AD+1
         COMI,R0 0
         BCTA,EQ NEXTLN            false : skip the rest of the line
IFTHEN   BSTA,UN PEEKC
         COMI,R0 TKTHEN
         BCFR,EQ IFDO
         BSTA,UN SKIPC
IFDO     BSTA,UN PEEKC
         SUBI,R0 A'0'
         COMI,R0 10
         BCTA,LT DOGOTO
         BCTA,UN STMT
*
*----------------------------------------------------------------------
*  EXPR : evaluate the expression at TP into A
*  No recursion : a stack of values and a stack of operators, because
*  the hardware stack of the 2650 has only 8 levels.
*----------------------------------------------------------------------
*  The result is a number in A (VTYP = 0) or a string at SPTR
*  (VTYP = 1). EXPR2 keeps the strings already on the string stack.
EXPR     LODI,R0 SSTK/256
         STRA,R0 SSP
         LODI,R0 SSTK-SSTK/256*256
         STRA,R0 SSP+1
EXPR2    LODI,R0 0
         STRA,R0 FNSP
         STRA,R0 VSP
         STRA,R0 OSP
         STRA,R0 FDEPTH
EXOPND   BSTA,UN PEEKC             an operand is expected
         COMI,R0 A'-'
         BCFR,EQ EXNPLUS
         LODI,R2 A'N'              unary minus
         BSTA,UN OPUSH
         BSTA,UN SKIPC
         BCTR,UN EXOPND
EXNPLUS  COMI,R0 A'+'
         BCFR,EQ EXNPAR
         BSTA,UN SKIPC
         BCTR,UN EXOPND
EXNPAR   COMI,R0 A'('
         BCFR,EQ EXNLIT
         LODI,R2 A'('
         BSTA,UN OPUSH
         BSTA,UN SKIPC
         BCTA,UN EXOPND
EXNLIT   COMI,R0 TKNOT
         BCFR,EQ EXNFN
         LODI,R2 A'!'
         BSTA,UN OPUSH
         BSTA,UN SKIPC
         BCTA,UN EXOPND
EXNFN    COMI,R0 TKFN
         BCTA,EQ EXFN              in the second page
         COMI,R0 A'"'
         BCFR,EQ EXNUMV
*        "literal"
         BSTA,UN SKIPC
         BSTA,UN SNEW
         LODI,R3 0
EXLCH    LODA,R0 *TP
         COMI,R0 0
         BCTR,EQ EXLEND
         BSTA,UN SKIPC
         COMI,R0 A'"'
         BCTR,EQ EXLEND
         ADDI,R3 1
         STRA,R0 *SPTR,R3
         BCTR,UN EXLCH
EXLEND   LODZ    R3
         BSTA,UN SSEAL
         BCTA,UN EXOPER
EXNUMV   BSTA,UN FNFIND            a function ?
         BCTR,EQ EXFUNC
         LODA,R0 *TP
         BSTA,UN ISLET
         BCFA,LT EXNUM
         BSTA,UN ISARR             an array ?
         BCFR,EQ EXVARI
EXFUNC   BSTA,UN OPUSH             its code is in R2
         BSTA,UN PEEKC
         COMI,R0 A'('
         BCFA,EQ ERSYN
         BSTA,UN SKIPC
         LODA,R0 FDEPTH
         ADDI,R0 1
         STRA,R0 FDEPTH
         BCTA,UN EXOPND
EXVARI   BSTA,UN GETVAR
         LODA,R0 VTYPE
         COMI,R0 0
         BCTR,EQ EXNVAR
         BCTA,UN VARSTR
EXNVAR   LODI,R1 4
EXVAR    LODA,R0 *VPTR,R1,-
         STRA,R0 PNUM,R1
         BRNR,R1 EXVAR
         BSTA,UN UNPACK
         BCTR,UN EXPUSH
EXNUM    BSTA,UN PARSE
         LODA,R0 ERRFL
         COMI,R0 0
         BCFA,EQ ERSYN
EXPUSH   BSTA,UN VPUSH
EXOPER   BSTA,UN PEEKC             an operator is expected
         COMI,R0 A')'
         BCTA,EQ EXCLOSE
         COMI,R0 A','
         BCTA,EQ EXCOMMA
         LODI,R2 5
         COMI,R0 A'+'
         BCTR,EQ EXBIN
         COMI,R0 A'-'
         BCTR,EQ EXBIN
         LODI,R2 6
         COMI,R0 A'*'
         BCTR,EQ EXBIN
         COMI,R0 A'/'
         BCTR,EQ EXBIN
         LODI,R2 8
         COMI,R0 A'^'
         BCTR,EQ EXBIN
         COMI,R0 TKAND
         BCTA,EQ EXAND
         COMI,R0 TKOR
         BCTA,EQ EXOR
         COMI,R0 A'<'
         BCTA,EQ EXREL
         COMI,R0 A'='
         BCTA,EQ EXREL
         COMI,R0 A'>'
         BCTA,EQ EXREL
         BCTA,UN EXLAST
*        binary operator of precedence R2
EXBIN    STRA,R2 NPREC
         STRA,R0 NEWOP
EXRED    BSTA,UN TOPPREC           R0 = precedence of the top
         COMA,R0 NPREC
         BCTR,LT EXBPUSH
         BSTA,UN REDUCE
         BCTR,UN EXRED
EXBPUSH  LODA,R2 NEWOP
         BSTA,UN OPUSH
         BSTA,UN SKIPC
         BCTA,UN EXOPND
*
EXAND    LODI,R2 2
         LODI,R0 A'a'
         BCTA,UN EXBIN
EXOR     LODI,R2 1
         LODI,R0 A'o'
         BCTA,UN EXBIN
*        relation : code H'10' + 1 (<) + 2 (=) + 4 (>)
EXREL    LODI,R0 H'10'
         STRA,R0 NEWOP
EXRCH    BSTA,UN PEEKC
         LODI,R2 1
         COMI,R0 A'<'
         BCTR,EQ EXRBIT
         LODI,R2 2
         COMI,R0 A'='
         BCTR,EQ EXRBIT
         LODI,R2 4
         COMI,R0 A'>'
         BCTR,EQ EXRBIT
         LODI,R0 4                 precedence
         STRA,R0 NPREC
EXRRED   BSTA,UN TOPPREC
         COMA,R0 NPREC
         BCTR,LT EXRPSH
         BSTA,UN REDUCE
         BCTR,UN EXRRED
EXRPSH   LODA,R2 NEWOP
         BSTA,UN OPUSH
         BCTA,UN EXOPND
EXRBIT   LODA,R0 NEWOP
         IORZ    R2
         STRA,R0 NEWOP
         BSTA,UN SKIPC
         BCTR,UN EXRCH
*
*  ',' separates the arguments of a function, else it ends here
EXCOMMA  LODA,R0 FDEPTH
         COMI,R0 0
         BCTA,EQ EXLAST
EXCRED   BSTA,UN TOPPREC
         COMI,R0 0
         BCTR,EQ EXCPUSH
         BSTA,UN REDUCE
         BCTR,UN EXCRED
EXCPUSH  LODI,R2 A','
         BSTA,UN OPUSH
         BSTA,UN SKIPC
         BCTA,UN EXOPND
*
EXCLOSE  BSTA,UN TOPPREC           reduce down to the '('
         COMI,R0 0
         BCTR,EQ EXCPAR
         BSTA,UN REDUCE
         BCTR,UN EXCLOSE
EXCPAR   LODI,R2 1                 R2 = number of arguments
EXCARG   LODA,R1 OSP
         COMI,R1 0
         BCTA,EQ EXDONE            ')' ends a subscript
         SUBI,R1 1
         STRA,R1 OSP
         LODA,R0 *AOSTK,R1
         COMI,R0 A','
         BCFR,EQ EXCTOP
         ADDI,R2 1
         BCTR,UN EXCARG
EXCTOP   COMI,R0 A'F'              ')' too many in a DEF
         BCTA,EQ ERSYN
         STRA,R2 ARGC
         STRA,R0 FCODE
         BSTA,UN SKIPC
         COMI,R0 A'('
         BCFR,EQ EXCFN
         COMI,R2 1
         BCFA,EQ ERSYN
         BCTA,UN EXOPER
EXCFN    LODA,R0 FDEPTH
         SUBI,R0 1
         STRA,R0 FDEPTH
         BCTA,UN APPLY
*
EXLAST   LODA,R0 OSP
         COMI,R0 0
         BCTR,EQ EXDONE
         BSTA,UN TOPPREC
         COMI,R0 0
         BCTR,EQ EXLBOD
         BSTA,UN REDUCE
         BCTR,UN EXLAST
EXLBOD   LODA,R1 OSP               end of the body of a DEF ?
         LODA,R0 *AOSTK1,R1
         COMI,R0 A'F'
         BCFA,EQ ERSYN             '(' without ')'
         SUBI,R1 1
         STRA,R1 OSP
         BCTA,UN FNRET
EXDONE   BCTA,UN VPOP              result in A
*
*  R0 = precedence of the operator on top, 0 if empty or '('
TOPPREC  LODA,R1 OSP
         COMI,R1 0
         BCTA,EQ TPZERO
         LODA,R0 *AOSTK1,R1
         COMI,R0 H'80'             a function
         BCFA,LT TPZERO
         COMI,R0 A','
         BCTA,EQ TPZERO
         COMI,R0 A'('
         BCTA,EQ TPZERO
         COMI,R0 A'F'
         BCTA,EQ TPZERO
         COMI,R0 H'20'             a relation
         BCTR,LT TPREL
         COMI,R0 A'N'
         BCTR,EQ TPNEG
         COMI,R0 A'*'
         BCTR,EQ TPMUL
         COMI,R0 A'/'
         BCTR,EQ TPMUL
         COMI,R0 A'^'
         BCTR,EQ TPPOW
         COMI,R0 A'!'
         BCTR,EQ TPNOT
         COMI,R0 A'a'
         BCTR,EQ TPAND
         COMI,R0 A'o'
         BCTR,EQ TPOR
         LODI,R0 5                 + -
         RETC,UN
TPPOW    LODI,R0 8                 above the unary minus : -2^2 = -4
         RETC,UN
TPNEG    LODI,R0 7
         RETC,UN
TPMUL    LODI,R0 6
         RETC,UN
TPREL    LODI,R0 4
         RETC,UN
TPNOT    LODI,R0 3
         RETC,UN
TPAND    LODI,R0 2
         RETC,UN
TPOR     LODI,R0 1
         RETC,UN
TPZERO   LODI,R0 0
         RETC,UN
*
*  push the operator in R2
OPUSH    LODA,R1 OSP
         COMI,R1 OSMAX
         BCFA,LT ERMEM
         LODZ    R2
         STRA,R0 *AOSTK,R1
         ADDI,R1 1
         STRA,R1 OSP
         RETC,UN
*
*  apply the operator on top of the stack
REDUCE   LODA,R1 OSP
         SUBI,R1 1
         STRA,R1 OSP
         LODA,R0 *AOSTK,R1
         STRA,R0 CUROP
         COMI,R0 A'!'
         BCTA,EQ RNOT              in the second page
         COMI,R0 A'N'
         BCFR,EQ REBIN
         BSTA,UN VPOP
         BSTA,UN CHKNUM
         LODA,R0 AD+1
         COMI,R0 0
         BCTA,EQ REPUSH
         LODA,R0 ASIGN
         EORI,R0 H'80'
         STRA,R0 ASIGN
         BCTA,UN REPUSH
REBIN    BSTA,UN VPOP              right operand
         LODA,R0 VTYP
         COMI,R0 0
         BCFA,EQ RSTR              strings
         BSTA,UN ATOB
         BSTA,UN VPOP              A = left operand
         BSTA,UN CHKNUM
         LODA,R0 CUROP
         COMI,R0 H'20'
         BCTA,LT RREL              comparison
         COMI,R0 A'a'
         BCTA,EQ RLOGIC
         COMI,R0 A'o'
         BCTA,EQ RLOGIC
         COMI,R0 A'^'
         BCTA,EQ RPOW              in the second page
         COMI,R0 A'*'
         BCTR,EQ REMUL
         COMI,R0 A'/'
         BCTR,EQ REDIV
         COMI,R0 A'-'
         BCFR,EQ READD
         BSTA,UN NEGB
READD    BSTA,UN FADD
         BCTR,UN RECHK
REMUL    BSTA,UN FMUL
         BCTR,UN RECHK
REDIV    BSTA,UN FDIV
RECHK    LODA,R0 ERRFL
         COMI,R0 0
         BCFA,EQ EROVF
REPUSH   BCTA,UN VPUSH
*
NEGB     LODA,R0 BSIGN
         EORI,R0 H'80'
         STRA,R0 BSIGN
         RETC,UN
*
*  A value is 5 bytes : type, then a packed number or a string address
VPUSH    BSTA,UN PACK
         LODA,R1 VSP
         COMI,R1 VSMAX
         BCFA,LT ERMEM
         LODI,R0 0
         STRA,R0 *AVSTK,R1
         ADDI,R1 1
         LODI,R2 0
VPULP    LODA,R0 PNUM,R2
         STRA,R0 *AVSTK,R1
         ADDI,R1 1
         ADDI,R2 1
         COMI,R2 4
         BCFR,EQ VPULP
         STRA,R1 VSP
         RETC,UN
*  push the string at SPTR
SPUSH    LODA,R1 VSP
         COMI,R1 VSMAX
         BCFA,LT ERMEM
         LODI,R0 1
         STRA,R0 *AVSTK,R1
         LODA,R0 SPTR
         STRA,R0 *AVSTK1,R1
         LODA,R0 SPTR+1
         STRA,R0 *AVSTK2,R1
         ADDI,R1 5
         STRA,R1 VSP
         RETC,UN
*
VPOP     LODA,R1 VSP
         SUBI,R1 5
         STRA,R1 VSP
         LODA,R0 *AVSTK,R1
         STRA,R0 VTYP
         COMI,R0 0
         BCTR,EQ VPNUM
         LODA,R0 *AVSTK1,R1
         STRA,R0 SPTR
         LODA,R0 *AVSTK2,R1
         STRA,R0 SPTR+1
         RETC,UN
VPNUM    ADDI,R1 1
         LODI,R2 0
VPOLP    LODA,R0 *AVSTK,R1
         STRA,R0 PNUM,R2
         ADDI,R1 1
         ADDI,R2 1
         COMI,R2 4
         BCFR,EQ VPOLP
         BCTA,UN UNPACK
*
*  type checks : last result, variable
CHKNUM   LODA,R0 VTYP
         COMI,R0 0
         BCFA,EQ ERTYPE
         RETC,UN
CHKVAR   LODA,R0 VTYPE
         COMI,R0 0
         BCFA,EQ ERTYPE
         RETC,UN
*
*----------------------------------------------------------------------
*  Strings : a length byte followed by the characters.
*  The temporary strings are stacked in SSTK, in the same order as the
*  values, so a concatenation only has to close the gap between two.
*----------------------------------------------------------------------
*  SPTR = a new string on top of the stack, room for STRMAX checked
SNEW     LODA,R0 SSP
         STRA,R0 SPTR
         COMI,R0 SLIM/256
         BCTA,GT ERMEM
         BCTR,LT SNOK
         LODA,R0 SSP+1
         COMI,R0 SLIM-SLIM/256*256
         BCTA,GT ERMEM
SNOK     LODA,R0 SSP+1
         STRA,R0 SPTR+1
         RETC,UN
*  close the string at SPTR with the length R0, and push it
SSEAL    STRA,R0 *SPTR
         ADDI,R0 1
         ADDA,R0 SPTR+1
         STRA,R0 SSP+1
         LODA,R0 SPTR
         TPSL    H'01'
         BCFR,EQ SSNC
         ADDI,R0 1
SSNC     STRA,R0 SSP
         BCTA,UN SPUSH
*  push a copy of the string at SRC
PUSHSTR  BSTA,UN SNEW
         LODA,R0 *SRC
         STRA,R0 SLEN
         LODI,R3 0
PSCPY    COMA,R3 SLEN
         BCTR,EQ PSEND
         ADDI,R3 1
         LODA,R0 *SRC,R3
         STRA,R0 *SPTR,R3
         BCTR,UN PSCPY
PSEND    LODA,R0 SLEN
         BCTA,UN SSEAL
*  left (on the value stack) + right (SPTR)
CONCAT   LODA,R0 CUROP
         COMI,R0 A'+'
         BCFA,EQ ERTYPE
         LODA,R0 SPTR
         STRA,R0 SRC
         LODA,R0 SPTR+1
         STRA,R0 SRC+1
         BSTA,UN VPOP
         LODA,R0 VTYP
         COMI,R0 0
         BCTA,EQ ERTYPE
         LODA,R0 *SRC
         STRA,R0 SLEN              length of the right one
         ADDA,R0 *SPTR
         COMI,R0 STRMAX
         BCTA,GT ERSTR
         STRA,R0 CNT               total
         LODA,R0 SPTR+1            DST = SPTR + length of the left one
         ADDA,R0 *SPTR
         STRA,R0 DST+1
         LODA,R0 SPTR
         TPSL    H'01'
         BCFR,EQ CCNC
         ADDI,R0 1
CCNC     STRA,R0 DST
         LODI,R3 0
CCCPY    COMA,R3 SLEN
         BCTR,EQ CCEND
         ADDI,R3 1
         LODA,R0 *SRC,R3
         STRA,R0 *DST,R3
         BCTR,UN CCCPY
CCEND    LODA,R0 CNT
         BCTA,UN SSEAL
*
*----------------------------------------------------------------------
*  Functions : FCODE, ARGC arguments on the value stack
*----------------------------------------------------------------------
APPLY    LODA,R0 FCODE
         COMI,R0 OPFN
         BCFA,LT FNCALL            a function of the program
         COMI,R0 FANUM
         BCFA,LT APARR             an array element
         COMI,R0 FABS
         BCFA,LT NUMFN             a numeric function
         COMI,R0 FMID
         BCTA,EQ FNMID
         LODI,R2 1
         COMI,R0 FLEFT
         BCTR,LT APARGS
         LODI,R2 2
APARGS   COMA,R2 ARGC
         BCFA,EQ ERSYN
         COMI,R0 FLEN
         BCTA,EQ FNLEN
         COMI,R0 FASC
         BCTA,EQ FNASC
         COMI,R0 FVAL
         BCTA,EQ FNVAL
         COMI,R0 FCHR
         BCTA,EQ FNCHR
         COMI,R0 FSTR
         BCTA,EQ FNSTR
         COMI,R0 FLEFT
         BCTA,EQ FNLEFT
*        RIGHT$(s,n)
         BSTA,UN NARG
         STRA,R0 CNT
         BSTA,UN SARG
         LODA,R0 *SPTR
         SUBA,R0 CNT
         TPSL    H'01'
         BCTR,EQ RIPOS
         LODI,R0 0                 n longer than the string
RIPOS    STRA,R0 SKIPN
         BCTA,UN SUBSTR
*
FNLEFT   BSTA,UN NARG
         STRA,R0 CNT
         BSTA,UN SARG
         LODI,R0 0
         STRA,R0 SKIPN
         BCTA,UN SUBSTR
*
*  MID$(s,p[,n])
FNMID    LODA,R0 ARGC
         LODI,R2 255
         STRA,R2 CNT
         COMI,R0 2
         BCTR,EQ MIDPOS
         COMI,R0 3
         BCFA,EQ ERSYN
         BSTA,UN NARG
         STRA,R0 CNT
MIDPOS   BSTA,UN NARG
         COMI,R0 0
         BCTA,EQ ERVAL
         SUBI,R0 1
         STRA,R0 SKIPN
         BSTA,UN SARG
*
*  keep CNT characters of the string at SPTR after the SKIPN first ones
SUBSTR   LODA,R0 *SPTR
         COMA,R0 SKIPN
         BCTR,GT SUBIN
         LODI,R0 0                 nothing left
         STRA,R0 CNT
         STRA,R0 SKIPN
         BCTR,UN SUBMOV
SUBIN    SUBA,R0 SKIPN             R0 = characters available
         COMA,R0 CNT
         BCTR,GT SUBMOV
         STRA,R0 CNT
SUBMOV   LODA,R0 SPTR+1
         ADDA,R0 SKIPN
         STRA,R0 SRC+1
         LODA,R0 SPTR
         TPSL    H'01'
         BCFR,EQ SUBNC
         ADDI,R0 1
SUBNC    STRA,R0 SRC
         LODI,R3 0
SUBCPY   COMA,R3 CNT
         BCTR,EQ SUBEND
         ADDI,R3 1
         LODA,R0 *SRC,R3
         STRA,R0 *SPTR,R3
         BCTR,UN SUBCPY
SUBEND   LODA,R0 CNT
         BSTA,UN SSEAL
         BCTA,UN EXOPER
*
FNLEN    BSTA,UN SARG
         LODA,R0 *SPTR
         BCTR,UN FNBYTE
FNASC    BSTA,UN SARG
         LODA,R0 *SPTR
         COMI,R0 0
         BCTA,EQ ERVAL             empty string
         LODI,R3 1
         LODA,R0 *SPTR,R3
FNBYTE   STRA,R0 TBV               the string is dropped
         LODA,R0 SPTR
         STRA,R0 SSP
         LODA,R0 SPTR+1
         STRA,R0 SSP+1
         BSTA,UN PUSHB
         BCTA,UN EXOPER
*
FNVAL    BSTA,UN SARG
         LODA,R3 *SPTR             zero after the last character
         ADDI,R3 1
         LODI,R0 0
         STRA,R0 *SPTR,R3
         LODA,R0 TP
         STRA,R0 VTP
         LODA,R0 TP+1
         STRA,R0 VTP+1
         LODA,R0 SPTR+1
         ADDI,R0 1
         STRA,R0 TP+1
         LODA,R0 SPTR
         TPSL    H'01'
         BCFR,EQ VALNC
         ADDI,R0 1
VALNC    STRA,R0 TP
         BSTA,UN PARSE
         LODA,R0 VTP
         STRA,R0 TP
         LODA,R0 VTP+1
         STRA,R0 TP+1
         LODA,R0 SPTR
         STRA,R0 SSP
         LODA,R0 SPTR+1
         STRA,R0 SSP+1
         LODA,R0 ERRFL             no number gives 0
         COMI,R0 0
         BCTR,EQ VALOK
         LODI,R0 0
         STRA,R0 ERRFL
         BSTA,UN CLRA
VALOK    BSTA,UN VPUSH
         BCTA,UN EXOPER
*
FNCHR    BSTA,UN NARG
         STRA,R0 TBV
         BSTA,UN SNEW
         LODI,R3 1
         LODA,R0 TBV
         STRA,R0 *SPTR,R3
         LODI,R0 1
         BSTA,UN SSEAL
         BCTA,UN EXOPER
*
*  STR$ : PUTC writes into the string, the blanks are skipped
FNSTR    BSTA,UN VPOP
         BSTA,UN CHKNUM
         BSTA,UN SNEW
         LODA,R0 SPTR+1
         ADDI,R0 1
         STRA,R0 SWP+1
         LODA,R0 SPTR
         TPSL    H'01'
         BCFR,EQ STRNC
         ADDI,R0 1
STRNC    STRA,R0 SWP
         LODI,R0 0
         STRA,R0 SLEN
         LODI,R0 1
         STRA,R0 TOSTR
         BSTA,UN PRNUM
         LODI,R0 0
         STRA,R0 TOSTR
         LODA,R0 SLEN
         BSTA,UN SSEAL
         BCTA,UN EXOPER
*
*  numeric argument as a byte in R0, string argument in SPTR
NARG     BSTA,UN VPOP
         BSTA,UN CHKNUM
         BCTA,UN TOBYTE
SARG     BSTA,UN VPOP
         LODA,R0 VTYP
         COMI,R0 0
         BCTA,EQ ERTYPE
         RETC,UN
*
*  R0 = integer part of A, 255 at most, negative is an error
TOBYTE   LODA,R0 AD+1
         COMI,R0 0
         BCTA,EQ TBZERO
         LODA,R0 ASIGN
         COMI,R0 0
         BCFA,EQ ERVAL
         LODA,R0 AEXP
         COMI,R0 64
         BCTR,LT TBZERO
         COMI,R0 66
         BCTR,GT TBMAX
         SUBI,R0 63                number of integer digits
         STRZ    R2
         LODI,R0 0
         STRA,R0 TBV
         LODI,R1 1
TBLOOP   LODA,R0 TBV               TBV = TBV * 10 + digit
         COMI,R0 25
         BCTR,GT TBMAX
         BCTR,LT TBMUL
         LODA,R0 AD,R1
         COMI,R0 5
         BCTR,GT TBMAX
TBMUL    LODA,R0 TBV
         STRZ    R3
         ADDZ    R3                x2
         STRZ    R3
         ADDZ    R3                x4
         ADDA,R0 TBV               x5
         STRZ    R3
         ADDZ    R3                x10
         ADDA,R0 AD,R1
         STRA,R0 TBV
         ADDI,R1 1
         BDRR,R2 TBLOOP
         LODA,R0 TBV
         RETC,UN
TBZERO   LODI,R0 0
         RETC,UN
TBMAX    LODI,R0 255
         RETC,UN
*
*  push the byte TBV as a number
PUSHB    BSTA,UN CLRA
         LODI,R2 0
PBHUN    LODA,R0 TBV
         COMI,R0 100
         BCTR,LT PBHEND
         SUBI,R0 100
         STRA,R0 TBV
         ADDI,R2 1
         BCTR,UN PBHUN
PBHEND   STRA,R2 AD+1
         LODI,R2 0
PBTEN    LODA,R0 TBV
         COMI,R0 10
         BCTR,LT PBTEND
         SUBI,R0 10
         STRA,R0 TBV
         ADDI,R2 1
         BCTR,UN PBTEN
PBTEND   STRA,R2 AD+2
         STRA,R0 AD+3
         LODI,R0 66
         STRA,R0 AEXP
         BSTA,UN NORM
         BCTA,UN VPUSH
*
*  function token at TP ? condition EQ : found, code in R2
FNFIND   LODA,R0 *TP
         COMI,R0 FSIN
         BCTR,LT FFLOW
         COMI,R0 FEXP
         BCFR,GT FFYES
FFLOW    COMI,R0 FLEN
         BCTR,LT FFNOT
         COMI,R0 FFRE
         BCTR,GT FFNOT
FFYES    STRZ    R2
         BSTA,UN SKIPC
         LODI,R0 0                 EQ
         RETC,UN
FFNOT    LODI,R0 1                 GT
         COMI,R0 0
         RETC,UN
*
*
*----------------------------------------------------------------------
*  Variables
*----------------------------------------------------------------------
*  condition LT when R0 is a letter (R0 is kept, R2 is used)
ISLET    COMI,R0 A'A'
         BCTR,LT ISNO
         COMI,R0 A'Z'
         BCTR,GT ISNO
         LODI,R2 0
         COMI,R2 1                 LT
         RETC,UN
ISNO     LODI,R2 0                 EQ : not a letter
         RETC,UN
*
*  TP is on a letter : n = 11 * letter (+ digit + 1)
*  VPTR = VARS + 4 * n, or SVARS + 2 * n for a string
GETVAR   LODA,R0 *TP
         SUBI,R0 A'A'
         STRZ    R2
         BSTA,UN SKIPC
         LODI,R0 0
         STRA,R0 VPTR
         STRA,R0 VPTR+1
         STRA,R0 VTYPE
         LODA,R0 *TP               a second letter : long name
         SUBI,R0 A'A'
         COMI,R0 26
         BCTA,LT GVLONG
         COMI,R2 0
         BCTR,EQ GVDIG
GVLET    LODI,R1 11                11 names for each letter
         BSTA,UN ADDVP
         BDRR,R2 GVLET
GVDIG    LODA,R0 *TP
         SUBI,R0 A'0'
         COMI,R0 10
         BCFR,LT GVTYPE            no digit : the letter alone
         ADDI,R0 1
         STRZ    R1
         BSTA,UN ADDVP
         BSTA,UN SKIPC
         BSTA,UN SKALN             A1X is A1
GVTYPE   LODA,R0 *TP
         COMI,R0 A'$'
         BCFR,EQ GVNUM
         BSTA,UN SKIPC
         LODI,R0 1
         STRA,R0 VTYPE
         BSTA,UN DBLVP             2 bytes each
         LODI,R1 SVARS-SVARS/256*256
         BSTA,UN ADDVP
         LODA,R0 VPTR
         ADDI,R0 SVARS/256
         STRA,R0 VPTR
         RETC,UN
GVNUM    BSTA,UN DBLVP             4 bytes each
         BSTA,UN DBLVP
         LODI,R1 VARS-VARS/256*256
         BSTA,UN ADDVP
         LODA,R0 VPTR
         ADDI,R0 VARS/256
         STRA,R0 VPTR
         RETC,UN
*        the long names are numbers 286 and up
GVLONG   BSTA,UN XNAME
         STRA,R0 VPTR+1
         LODI,R0 1
         STRA,R0 VPTR
         BCTA,UN GVTYPE
*
*  R2 = letter, TP on the second letter of a name. As in Microsoft
*  BASIC only two characters count. R0 = 30 + slot of the name, so that
*  256 + R0 is its variable number.
XNAME    LODZ    R2
         ADDI,R0 1
         STRA,R0 XKEY
         LODA,R0 *TP
         STRA,R0 XKEY+1
         BSTA,UN SKALN
         LODI,R1 0
XNFIND   LODA,R0 XNAMES,R1
         COMI,R0 0
         BCTR,EQ XNNEW
         COMA,R0 XKEY
         BCFR,EQ XNNEXT
         LODA,R0 XNAMES+1,R1
         COMA,R0 XKEY+1
         BCTR,EQ XNGOT
XNNEXT   ADDI,R1 2
         COMI,R1 48
         BCTR,LT XNFIND
         BCTA,UN ERMEM             24 long names at most
XNNEW    LODA,R0 XKEY
         STRA,R0 XNAMES,R1
         LODA,R0 XKEY+1
         STRA,R0 XNAMES+1,R1
XNGOT    LODZ    R1
         RRR,R0
         ADDI,R0 30
         RETC,UN
*
*  skip the letters and digits left in a name
SKALN    LODA,R0 *TP
         SUBI,R0 A'0'
         COMI,R0 10
         BCTR,LT SKALN1
         SUBI,R0 A'A'-A'0'
         COMI,R0 26
         RETC,GT
         RETC,EQ
SKALN1   BSTA,UN SKIPC
         BCTR,UN SKALN
*
*  VPTR = VPTR * 2
DBLVP    LODA,R0 VPTR+1
         ADDA,R0 VPTR+1
         STRA,R0 VPTR+1
         LODA,R0 VPTR
         TPSL    H'01'
         BCTR,EQ DBLC
         ADDA,R0 VPTR
         STRA,R0 VPTR
         RETC,UN
DBLC     ADDA,R0 VPTR
         ADDI,R0 1
         STRA,R0 VPTR
         RETC,UN
*  VPTR = VPTR + R1
ADDVP    LODA,R0 VPTR+1
         ADDZ    R1
         STRA,R0 VPTR+1
         TPSL    H'01'
         RETC,LT
         LODA,R0 VPTR
         ADDI,R0 1
         STRA,R0 VPTR
         RETC,UN
*
*----------------------------------------------------------------------
*  Line numbers
*----------------------------------------------------------------------
*  NUM = decimal number at TP (1 to 9999)
GETNUM   BSTA,UN PEEKC
         SUBI,R0 A'0'
         COMI,R0 10
         BCFA,LT ERSYN
         LODI,R0 0
         STRA,R0 NUM
         STRA,R0 NUM+1
GNLOOP   LODA,R0 *TP
         SUBI,R0 A'0'
         COMI,R0 10
         RETC,GT
         RETC,EQ
         STRA,R0 DIGIT
         BSTA,UN SKIPC
         LODA,R0 NUM               NUM < 1000 before * 10
         COMI,R0 3
         BCTA,GT ERSYN
         BCTR,LT GNMUL
         LODA,R0 NUM+1
         COMI,R0 231
         BCTA,GT ERSYN
GNMUL    LODA,R0 NUM               keep the old value
         STRA,R0 OLD
         LODA,R0 NUM+1
         STRA,R0 OLD+1
         LODI,R2 9                 NUM = NUM + 9 * old
GNADD    LODA,R0 NUM+1
         ADDA,R0 OLD+1
         STRA,R0 NUM+1
         LODA,R0 NUM
         TPSL    H'01'
         BCFR,EQ GNNC
         ADDI,R0 1
GNNC     ADDA,R0 OLD
         STRA,R0 NUM
         BDRR,R2 GNADD
         LODA,R0 NUM+1
         ADDA,R0 DIGIT
         STRA,R0 NUM+1
         TPSL    H'01'
         BCFA,EQ GNLOOP
         LODA,R0 NUM
         ADDI,R0 1
         STRA,R0 NUM
         BCTA,UN GNLOOP
*
*  print NUM in decimal
PRNUM16  LODA,R0 NUM
         STRA,R0 OLD
         LODA,R0 NUM+1
         STRA,R0 OLD+1
         LODI,R0 0
         STRA,R0 LEAD
         LODI,R3 0                 index in the powers of ten
PNPOW    LODI,R2 A'0'
PNSUB    LODA,R0 OLD+1             OLD - power
         SUBA,R0 POW+1,R3
         STRA,R0 DIGIT
         LODA,R0 OLD
         TPSL    H'01'
         BCTR,EQ PNNB              no borrow
         SUBI,R0 1
         COMI,R0 H'FF'
         BCTR,EQ PNOUT
PNNB     COMA,R0 POW,R3
         BCTR,LT PNOUT
         SUBA,R0 POW,R3
         STRA,R0 OLD
         LODA,R0 DIGIT
         STRA,R0 OLD+1
         ADDI,R2 1
         BCTR,UN PNSUB
PNOUT    COMI,R2 A'0'
         BCFR,EQ PNSHOW
         LODA,R0 LEAD
         COMI,R0 0
         BCTR,EQ PNSKIP
PNSHOW   LODI,R0 1
         STRA,R0 LEAD
         LODZ    R2
         BSTA,UN PUTC
PNSKIP   ADDI,R3 2
         COMI,R3 6
         BCFA,EQ PNPOW
         LODA,R0 OLD+1             the units
         ADDI,R0 A'0'
         BCTA,UN PUTC
POW      ACON    1000,100,10
*
*  FP = first line with a number >= NUM ; condition EQ when equal
FINDLN   LODI,R0 PROG/256
         STRA,R0 FP
         LODI,R0 PROG-PROG/256*256
         STRA,R0 FP+1
FLLOOP   LODA,R0 *FP
         COMI,R0 H'FF'
         BCTR,EQ FLNOT
         COMA,R0 NUM
         BCTR,GT FLNOT
         BCTR,LT FLNEXT
         LODI,R3 1
         LODA,R0 *FP,R3
         COMA,R0 NUM+1
         BCTR,LT FLNEXT
         RETC,UN                   EQ or GT
FLNEXT   BSTA,UN FPNEXT
         LODA,R0 SRC
         STRA,R0 FP
         LODA,R0 SRC+1
         STRA,R0 FP+1
         BCTR,UN FLLOOP
FLNOT    LODI,R0 1
         COMI,R0 0                 GT
         RETC,UN
*  SRC = FP + length of the line
FPNEXT   LODI,R3 2
         LODA,R0 *FP,R3
         ADDA,R0 FP+1
         STRA,R0 SRC+1
         LODA,R0 FP
         TPSL    H'01'
         BCFR,EQ FPNC
         ADDI,R0 1
FPNC     STRA,R0 SRC
         RETC,UN
*
*----------------------------------------------------------------------
*  16 bit pointers
*----------------------------------------------------------------------
SKIPC    EQU     $                 SKIPC : TP = TP + 1, R0 is kept
         STRA,R0 KEEP
         LODA,R0 TP+1
         ADDI,R0 1
         STRA,R0 TP+1
         BCFR,EQ SKEND
         LODA,R0 TP
         ADDI,R0 1
         STRA,R0 TP
SKEND    LODA,R0 KEEP
         RETC,UN
*
INCSRC   LODA,R0 SRC+1
         ADDI,R0 1
         STRA,R0 SRC+1
         RETC,GT
         RETC,LT
         LODA,R0 SRC
         ADDI,R0 1
         STRA,R0 SRC
         RETC,UN
INCDST   LODA,R0 DST+1
         ADDI,R0 1
         STRA,R0 DST+1
         RETC,GT
         RETC,LT
         LODA,R0 DST
         ADDI,R0 1
         STRA,R0 DST
         RETC,UN
INCKP    LODA,R0 KP+1
         ADDI,R0 1
         STRA,R0 KP+1
         RETC,GT
         RETC,LT
         LODA,R0 KP
         ADDI,R0 1
         STRA,R0 KP
         RETC,UN
DECSRC   LODA,R0 SRC+1
         SUBI,R0 1
         STRA,R0 SRC+1
         COMI,R0 H'FF'
         RETC,LT
         LODA,R0 SRC
         SUBI,R0 1
         STRA,R0 SRC
         RETC,UN
DECDST   LODA,R0 DST+1
         SUBI,R0 1
         STRA,R0 DST+1
         COMI,R0 H'FF'
         RETC,LT
         LODA,R0 DST
         SUBI,R0 1
         STRA,R0 DST
         RETC,UN
*
SAVETP   LODA,R0 TP
         STRA,R0 STP
         LODA,R0 TP+1
         STRA,R0 STP+1
         RETC,UN
RESTTP   LODA,R0 STP
         STRA,R0 TP
         LODA,R0 STP+1
         STRA,R0 TP+1
         RETC,UN
*
*  R0 = next non blank character at TP
PEEKC    LODA,R0 *TP
         COMI,R0 A' '
         BCFR,EQ PKEND
         BSTA,UN SKIPC
         BCTR,UN PEEKC
PKEND    COMI,R0 0                 set the condition code
         RETC,UN
*
*----------------------------------------------------------------------
*  Errors : the hardware stack is circular, jumping to MAIN from any
*  depth is harmless.
*----------------------------------------------------------------------
ERSYN    LODI,R2 MSGSN-MSGS
         BCTR,UN ERROR
ERNOGO   LODI,R2 MSGNG-MSGS
         BCTR,UN ERROR
ERNEXT   LODI,R2 MSGNX-MSGS
         BCTR,UN ERROR
ERRET    LODI,R2 MSGRT-MSGS
         BCTR,UN ERROR
ERMEM    LODI,R2 MSGMM-MSGS
         BCTR,UN ERROR
EROVF    LODI,R2 MSGOV-MSGS
         BCTR,UN ERROR
ERBRK    LODI,R2 MSGBK-MSGS
         BCTR,UN ERROR
ERTYPE   LODI,R2 MSGTY-MSGS
         BCTR,UN ERROR
ERVAL    LODI,R2 MSGVA-MSGS
         BCTR,UN ERROR
ERSTR    LODI,R2 MSGST-MSGS
ERROR    STRA,R2 ERMSG
         LODI,R0 0
         STRA,R0 TOSTR
         STRA,R0 LOADFL
         LODA,R0 COL
         COMI,R0 0
         BCTR,EQ ERNONL
         BSTA,UN CRLF
ERNONL   LODA,R2 ERMSG
         BSTA,UN PRMSG
         LODA,R0 ERMSG             a break is not an error
         COMI,R0 MSGBK-MSGS
         BCTR,EQ ERWHERE
         LODI,R2 MSGER-MSGS
         BSTA,UN PRMSG
ERWHERE  EQU     $
         LODA,R0 DIRECT
         COMI,R0 0
         BCFR,EQ ERDONE
         LODI,R2 MSGIN-MSGS
         BSTA,UN PRMSG
         LODA,R0 *CUR
         STRA,R0 NUM
         LODI,R3 1
         LODA,R0 *CUR,R3
         STRA,R0 NUM+1
         BSTA,UN PRNUM16
ERDONE   BSTA,UN CRLF
         BCTA,UN MAIN
*
AMSGS    ACON    MSGS
*  print the message at MSGS + R2
PRMSG    STRA,R2 MSGX
PMLOOP   LODA,R2 MSGX
         LODA,R0 *AMSGS,R2
         COMI,R0 0
         RETC,EQ
         ADDI,R2 1
         STRA,R2 MSGX
         BSTA,UN PUTC
         BCTR,UN PMLOOP
*
*
*  R0 = character at TP, for the second page
CURCH    LODA,R0 *TP
         RETC,UN
*
*----------------------------------------------------------------------
*  Console
*----------------------------------------------------------------------
*
*  The buffers may be anywhere : they are reached through pointers,
*  which leaves the first 8K page to the code and the variables.
AVSTK    ACON    VSTK
AVSTK1   ACON    VSTK+1
AVSTK2   ACON    VSTK+2
AOSTK    ACON    OSTK
AOSTK1   ACON    OSTK-1
AGSTK    ACON    GSTK
AFSTK    ACON    FSTK
AFSTK1   ACON    FSTK+1
AFSTK2   ACON    FSTK+2
AFSTK6   ACON    FSTK+6
AFSTK10  ACON    FSTK+10
AFSTK11  ACON    FSTK+11
AFSTK12  ACON    FSTK+12
AFSTK13  ACON    FSTK+13
AFSTK14  ACON    FSTK+14
AINBUF   ACON    INBUF
*
*  print R0 and count the column, or add it to a string (STR$)
PUTC     STRA,R0 CHSAV
         LODA,R0 TOSTR
         COMI,R0 0
         BCTR,EQ PCCON
         LODA,R0 CHSAV
         COMI,R0 A' '
         RETC,EQ
         STRA,R0 *SWP
         LODA,R0 SLEN
         ADDI,R0 1
         STRA,R0 SLEN
         LODA,R0 SWP+1
         ADDI,R0 1
         STRA,R0 SWP+1
         RETC,GT
         RETC,LT
         LODA,R0 SWP
         ADDI,R0 1
         STRA,R0 SWP
         RETC,UN
PCCON    LODA,R0 CHSAV
         COMI,R0 CR
         BCTR,EQ PCCR
         LODA,R0 COL
         ADDI,R0 1
         BCTR,UN PCPUT
PCCR     LODI,R0 0
PCPUT    STRA,R0 COL
         LODA,R0 CHSAV
         BCTA,UN COUT
*
CRLF     LODI,R0 CR
         BSTA,UN PUTC
         LODI,R0 LF
         BSTA,UN COUT
         RETC,UN
*
*  read a line into *BUFP, zero terminated, upper case outside quotes
GETLINE  LODI,R3 0
         LODI,R0 0
         STRA,R0 QUOTE
GLNEXT   BSTA,UN CHIN
         COMI,R0 CTRLC
         BCTA,EQ ERBRK
         LODA,R2 LOADFL
         COMI,R2 0
         BCTR,EQ GLCR
*        LOAD : ESC gives up, LF ends a line too, except after CR
         COMI,R0 27
         BCTA,EQ LDQUIT
         COMI,R0 LF
         BCFR,EQ GLCR
         LODA,R2 WASCR
         COMI,R2 0
         BCTA,EQ GLEND
         LODI,R2 0
         STRA,R2 WASCR
         BCTR,UN GLNEXT
GLCR     LODI,R2 0
         STRA,R2 WASCR
         COMI,R0 CR
         BCFR,EQ GLCHAR
         LODI,R2 1
         STRA,R2 WASCR
         BCTA,UN GLEND
GLCHAR   EQU     $
         COMI,R0 8
         BCTA,EQ GLBACK
         COMI,R0 127
         BCTR,EQ GLBACK
         COMI,R0 32
         BCTA,LT GLNEXT            other control characters
         COMI,R3 LINMAX
         BCTA,EQ GLNEXT
         COMI,R0 A'"'
         BCFR,EQ GLCASE
         LODA,R2 QUOTE
         EORI,R2 1
         STRA,R2 QUOTE
GLCASE   LODA,R2 QUOTE
         IORA,R2 RAWFL             INPUT of a string : no change
         COMI,R2 0
         BCFR,EQ GLSTORE
         COMI,R0 A'a'
         BCTR,LT GLSTORE
         COMI,R0 A'z'
         BCTR,GT GLSTORE
         SUBI,R0 32
GLSTORE  STRA,R0 *BUFP,R3
         ADDI,R3 1
         LODA,R2 LOADFL            no echo during a LOAD
         COMI,R2 0
         BCFA,EQ GLNEXT
         BSTA,UN PUTC
         BCTA,UN GLNEXT
GLBACK   COMI,R3 0
         BCTA,EQ GLNEXT
         SUBI,R3 1
         LODA,R0 *BUFP,R3
         COMI,R0 A'"'
         BCFR,EQ GLERAS
         LODA,R2 QUOTE
         EORI,R2 1
         STRA,R2 QUOTE
GLERAS   LODI,R0 8
         BSTA,UN COUT
         LODI,R0 A' '
         BSTA,UN COUT
         LODI,R0 8
         BSTA,UN COUT
         BCTA,UN GLNEXT
GLEND    LODI,R0 0
         STRA,R0 *BUFP,R3
         LODA,R0 LOADFL
         COMI,R0 0
         RETC,GT
         BCTA,UN CRLF
*
PRHEX    LODZ    R2
         RRR,R0
         RRR,R0
         RRR,R0
         RRR,R0
         BSTA,UN PRNIB
         LODZ    R2
PRNIB    ANDI,R0 H'0F'
         COMI,R0 10
         BCTR,LT PRNDEC
         ADDI,R0 7                 A..F
PRNDEC   ADDI,R0 A'0'
         BCTA,UN PUTC
*
*----------------------------------------------------------------------
*  PARSE : text at POS -> A     [-]123[.456][E[+-]12]
*----------------------------------------------------------------------
PARSE    BSTA,UN CLRA
         LODI,R0 63
         STRA,R0 AEXP
         LODI,R0 0
         STRA,R0 NSIG
         STRA,R0 POINT
         STRA,R0 SEEN
         BSTA,UN PEEKC
         COMI,R0 A'-'
         BCFR,EQ PALOOP
         LODI,R0 H'80'
         STRA,R0 ASIGN
         BSTA,UN SKIPC
         BSTA,UN PEEKC
PALOOP   LODA,R0 *TP
         COMI,R0 A'.'
         BCTA,EQ PADOT
         COMI,R0 A'E'
         BCTA,EQ PAEXP
         SUBI,R0 A'0'
         COMI,R0 10
         BCFA,LT PAEND             not a digit
         STRZ    R2                R2 = digit
         LODI,R0 1
         STRA,R0 SEEN
         LODA,R0 NSIG
         COMI,R0 0
         BCFR,EQ PASIG
         COMI,R2 0
         BCFR,EQ PASIG
         LODA,R0 POINT             leading zero
         COMI,R0 0
         BCTR,EQ PANEXT
         LODA,R0 AEXP              0.000x : exponent goes down
         SUBI,R0 1
         STRA,R0 AEXP
         BCTR,UN PANEXT
PASIG    LODA,R0 POINT
         COMI,R0 0
         BCFR,EQ PASTOR
         LODA,R0 AEXP              integer digit : exponent goes up
         ADDI,R0 1
         STRA,R0 AEXP
PASTOR   LODA,R1 NSIG
         COMI,R1 8
         BCFR,LT PANEXT            more than 8 digits : dropped
         ADDI,R1 1
         STRA,R1 NSIG
         LODZ    R2
         STRA,R0 AD,R1
PANEXT   BSTA,UN SKIPC
         BCTA,UN PALOOP
*
PADOT    LODA,R0 POINT
         COMI,R0 0
         BCFA,EQ PAEND             second point
         LODI,R0 1
         STRA,R0 POINT
         BCTR,UN PANEXT
*
PAEXP    BSTA,UN SKIPC
         LODI,R0 0
         STRA,R0 ESIGN
         STRA,R0 EVAL
         LODA,R0 *TP
         COMI,R0 A'+'
         BCTR,EQ PAESGN
         COMI,R0 A'-'
         BCFR,EQ PAEDIG
         STRA,R0 ESIGN
PAESGN   BSTA,UN SKIPC
PAEDIG   LODA,R0 *TP
         SUBI,R0 A'0'
         COMI,R0 10
         BCFR,LT PAEAPP
         STRZ    R2
         LODA,R1 EVAL              EVAL = EVAL * 10 + digit
         COMI,R1 7                 7x would not fit : error
         BCTR,LT PAEMUL
         LODI,R1 7
PAEMUL   LODZ    R1
         ADDZ    R1                x2
         STRZ    R1
         ADDZ    R1                x4
         ADDA,R0 EVAL              x5
         STRZ    R1
         ADDZ    R1                x10
         ADDZ    R2
         STRA,R0 EVAL
         COMI,R0 65
         BCTR,LT PAENXT
         LODI,R0 1                 exponent too big
         STRA,R0 ERRFL
         LODI,R0 0
         STRA,R0 EVAL
PAENXT   BSTA,UN SKIPC
         BCTR,UN PAEDIG
PAEAPP   LODA,R2 EVAL
         LODA,R0 ESIGN
         COMI,R0 A'-'
         BCTR,EQ PAENEG
         LODA,R0 AEXP
         ADDZ    R2
         BCTR,UN PAEPUT
PAENEG   LODA,R0 AEXP
         SUBZ    R2
PAEPUT   STRA,R0 AEXP
*
PAEND    LODA,R0 SEEN
         COMI,R0 0
         BCFA,EQ NORM
         LODI,R0 1                 no digit at all
         STRA,R0 ERRFL
         BCTA,UN CLRA
*
*----------------------------------------------------------------------
*  Record moves
*----------------------------------------------------------------------
CLRA     LODI,R1 11
         LODI,R0 0
CALOOP   STRA,R0 ASIGN,R1,-
         BRNR,R1 CALOOP
         RETC,UN
*
ATOB     LODI,R1 11
ABLOOP   LODA,R0 ASIGN,R1,-
         STRA,R0 BSIGN,R1
         BRNR,R1 ABLOOP
         RETC,UN
*
BTOA     LODI,R1 11
BALOOP   LODA,R0 BSIGN,R1,-
         STRA,R0 ASIGN,R1
         BRNR,R1 BALOOP
         RETC,UN
*
SWAPAB   LODI,R1 11
SWLOOP   SUBI,R1 1
         LODA,R0 ASIGN,R1
         STRZ    R2
         LODA,R0 BSIGN,R1
         STRA,R0 ASIGN,R1
         LODZ    R2
         STRA,R0 BSIGN,R1
         COMI,R1 0
         BCFR,EQ SWLOOP
         RETC,UN
*
*  A digits : one place right (divide by 10)
SHRA     LODI,R1 9
SRALP    SUBI,R1 1
         LODA,R0 AD-1,R1
         STRA,R0 AD,R1
         COMI,R1 1
         BCFR,EQ SRALP
         LODI,R0 0
         STRA,R0 AD
         RETC,UN
*
SHRB     LODI,R1 9
SRBLP    SUBI,R1 1
         LODA,R0 BD-1,R1
         STRA,R0 BD,R1
         COMI,R1 1
         BCFR,EQ SRBLP
         LODI,R0 0
         STRA,R0 BD
         RETC,UN
*
*  A digits : one place left (multiply by 10)
SHLA     LODI,R1 0
SLALP    LODA,R0 AD+1,R1
         STRA,R0 AD,R1
         ADDI,R1 1
         COMI,R1 8
         BCFR,EQ SLALP
         LODI,R0 0
         STRA,R0 AD+8
         RETC,UN
*
*----------------------------------------------------------------------
*  NORM : normalise A, round to 6 digits, check the exponent
*----------------------------------------------------------------------
NORM     LODA,R0 AD
         COMI,R0 0
         BCTR,EQ NOZERO
         BSTA,UN SHRA
         BSTA,UN INCEXP
         BCTR,UN ROUND
NOZERO   LODI,R1 9                 is the mantissa null ?
NZLOOP   LODA,R0 AD,R1,-
         COMI,R0 0
         BCFR,EQ NOLEFT
         BRNR,R1 NZLOOP
         BCTA,UN CLRA              A = 0
NOLEFT   LODA,R0 AD+1
         COMI,R0 0
         BCFR,EQ ROUND
         BSTA,UN SHLA
         LODA,R0 AEXP
         SUBI,R0 1
         STRA,R0 AEXP
         BCTR,UN NOLEFT
*
ROUND    LODA,R0 AD+7
         COMI,R0 5
         BCTR,LT CHKEXP
         LODI,R1 6                 add 1 to the last digit
RNDLP    LODA,R0 AD,R1
         ADDI,R0 1
         COMI,R0 10
         BCTR,LT RNDPUT
         LODI,R0 0
         STRA,R0 AD,R1
         SUBI,R1 1                 D0 is 0, the carry stops there
         BCTR,UN RNDLP
RNDPUT   STRA,R0 AD,R1
         LODA,R0 AD
         COMI,R0 0
         BCTR,EQ CHKEXP
         BSTA,UN SHRA              9.99999 -> 10.0000
         BSTA,UN INCEXP
CHKEXP   LODI,R0 0
         STRA,R0 AD+7
         STRA,R0 AD+8
*        0..127 : good, 128..191 : overflow, 192..255 : underflow
         LODA,R0 AEXP
         COMI,R0 128
         RETC,LT
         COMI,R0 192
         BCFA,LT CLRA              underflow gives 0
         LODI,R0 1
         STRA,R0 ERRFL
         BCTA,UN CLRA
*
INCEXP   LODA,R0 AEXP
         ADDI,R0 1
         STRA,R0 AEXP
         RETC,UN
*
*----------------------------------------------------------------------
*  FADD : A = A + B
*----------------------------------------------------------------------
FADD     LODA,R0 BD+1
         COMI,R0 0
         RETC,EQ                   B = 0
         LODA,R0 AD+1
         COMI,R0 0
         BCTA,EQ BTOA              A = 0
*        put the biggest magnitude in A
         LODA,R0 AEXP
         COMA,R0 BEXP
         BCTR,GT ALIGN
         BCTR,LT DOSWAP
         LODI,R1 1
CMPLP    LODA,R0 AD,R1
         COMA,R0 BD,R1
         BCTR,GT ALIGN
         BCTR,LT DOSWAP
         ADDI,R1 1
         COMI,R1 7
         BCFR,EQ CMPLP
         BCTR,UN ALIGN
DOSWAP   BSTA,UN SWAPAB
ALIGN    LODI,R0 0
         STRA,R0 STICKY            a non zero digit was lost
         LODA,R0 AEXP
         SUBA,R0 BEXP
         COMI,R0 9
         RETC,GT                   B is too small to matter
         RETC,EQ
         STRA,R0 COUNT
ALLOOP   LODA,R0 COUNT
         COMI,R0 0
         BCTR,EQ ALDONE
         SUBI,R0 1
         STRA,R0 COUNT
         LODA,R0 BD+8              digit about to be lost
         COMI,R0 0
         BCTR,EQ ALSHFT
         LODI,R0 1
         STRA,R0 STICKY
ALSHFT   BSTA,UN SHRB
         BCTR,UN ALLOOP
ALDONE   LODI,R1 9                 digit index, from D8 to D0
         LODI,R2 0                 carry or borrow
         LODA,R0 ASIGN
         COMA,R0 BSIGN
         BCFR,EQ DOSUB
ADDLP    SUBI,R1 1
         LODA,R0 AD,R1
         ADDA,R0 BD,R1
         ADDZ    R2
         LODI,R2 0
         COMI,R0 10
         BCTR,LT ADDPUT
         SUBI,R0 10
         LODI,R2 1
ADDPUT   STRA,R0 AD,R1
         COMI,R1 0
         BCFR,EQ ADDLP
         BCTA,UN NORM
DOSUB    LODA,R2 STICKY            then the true value is lower
SUBLP    SUBI,R1 1
         LODA,R0 AD,R1
         SUBZ    R2
         SUBA,R0 BD,R1
         LODI,R2 0
         COMI,R0 10
         BCTR,LT SUBPUT
         ADDI,R0 10                the result was negative
         LODI,R2 1
SUBPUT   STRA,R0 AD,R1
         COMI,R1 0
         BCFR,EQ SUBLP
         BCTA,UN NORM
*
*----------------------------------------------------------------------
*  FMUL : A = A * B
*----------------------------------------------------------------------
FMUL     LODA,R0 AD+1
         COMI,R0 0
         BCTA,EQ CLRA
         LODA,R0 BD+1
         COMI,R0 0
         BCTA,EQ CLRA
         LODA,R0 ASIGN
         EORA,R0 BSIGN
         STRA,R0 ASIGN
         LODA,R0 AEXP
         ADDA,R0 BEXP
         SUBI,R0 64
         STRA,R0 AEXP
         LODI,R1 14
         LODI,R0 0
MCLR     STRA,R0 PD,R1,-
         BRNR,R1 MCLR
         LODI,R3 6                 multiplier digit, from D6 to D1
MDIGIT   LODI,R1 13                product = product / 10
MSHIFT   SUBI,R1 1
         LODA,R0 PD-1,R1
         STRA,R0 PD,R1
         COMI,R1 1
         BCFR,EQ MSHIFT
         LODI,R0 0
         STRA,R0 PD
         LODA,R0 BD,R3
         STRA,R0 COUNT
MREP     LODA,R0 COUNT             add A, COUNT times
         COMI,R0 0
         BCTR,EQ MNEXT
         SUBI,R0 1
         STRA,R0 COUNT
         LODI,R1 7
         LODI,R2 0
MADD     SUBI,R1 1
         LODA,R0 PD,R1
         ADDA,R0 AD,R1
         ADDZ    R2
         LODI,R2 0
         COMI,R0 10
         BCTR,LT MPUT
         SUBI,R0 10
         LODI,R2 1
MPUT     STRA,R0 PD,R1
         COMI,R1 1
         BCFR,EQ MADD
         LODA,R0 PD
         ADDZ    R2
         STRA,R0 PD
         BCTR,UN MREP
MNEXT    BDRA,R3 MDIGIT
PTOA     LODI,R1 9
PALP     LODA,R0 PD,R1,-
         STRA,R0 AD,R1
         BRNR,R1 PALP
         BCTA,UN NORM
*
*----------------------------------------------------------------------
*  FDIV : A = A / B     (A holds the remainder, PD the quotient)
*----------------------------------------------------------------------
FDIV     LODA,R0 BD+1
         COMI,R0 0
         BCFR,EQ DVOK
         LODI,R0 1                 division by zero
         STRA,R0 ERRFL
         BCTA,UN CLRA
DVOK     LODA,R0 AD+1
         COMI,R0 0
         RETC,EQ                   0 / x = 0
         LODA,R0 ASIGN
         EORA,R0 BSIGN
         STRA,R0 ASIGN
         LODA,R0 AEXP
         SUBA,R0 BEXP
         ADDI,R0 64
         STRA,R0 AEXP
         LODI,R0 0
         STRA,R0 PD
         LODI,R3 1                 quotient digit, from 1 to 8
DVDIG    LODI,R0 0
         STRA,R0 COUNT
DVCMP    LODI,R1 0                 remainder >= B ?
DVCLP    LODA,R0 AD,R1
         COMA,R0 BD,R1
         BCTR,GT DVSUB
         BCTR,LT DVSTOP
         ADDI,R1 1
         COMI,R1 7
         BCFR,EQ DVCLP
DVSUB    LODI,R1 7                 remainder = remainder - B
         LODI,R2 0
DVSLP    SUBI,R1 1
         LODA,R0 AD,R1
         SUBZ    R2
         SUBA,R0 BD,R1
         LODI,R2 0
         COMI,R0 10
         BCTR,LT DVSPUT
         ADDI,R0 10
         LODI,R2 1
DVSPUT   STRA,R0 AD,R1
         COMI,R1 0
         BCFR,EQ DVSLP
         LODA,R0 COUNT
         ADDI,R0 1
         STRA,R0 COUNT
         BCTR,UN DVCMP
DVSTOP   LODA,R0 COUNT
         STRA,R0 PD,R3
         BSTA,UN SHLA
         ADDI,R3 1
         COMI,R3 9
         BCFA,EQ DVDIG
         BCTA,UN PTOA
*
*----------------------------------------------------------------------
*  PACK : A -> PNUM          UNPACK : PNUM -> A
*----------------------------------------------------------------------
PACK     LODA,R0 AEXP
         IORA,R0 ASIGN
         STRA,R0 PNUM
         LODI,R1 1                 digit index
         LODI,R2 1                 byte index
PKDIG    LODA,R0 AD,R1
         RRL,R0
         RRL,R0
         RRL,R0
         RRL,R0
         STRZ    R3
         ADDI,R1 1
         LODA,R0 AD,R1
         IORZ    R3
         STRA,R0 PNUM-1,R2,+
         ADDI,R1 1
         COMI,R1 7
         BCFR,EQ PKDIG
         RETC,UN
*
UNPACK   BSTA,UN CLRA
         LODA,R0 PNUM
         ANDI,R0 H'80'
         STRA,R0 ASIGN
         LODA,R0 PNUM
         ANDI,R0 H'7F'
         STRA,R0 AEXP
         LODI,R1 1                 digit index
         LODI,R2 1                 byte index
UPDIG    LODA,R0 PNUM,R2
         ANDI,R0 H'F0'
         RRR,R0
         RRR,R0
         RRR,R0
         RRR,R0
         STRA,R0 AD,R1
         ADDI,R1 1
         LODA,R0 PNUM,R2
         ANDI,R0 H'0F'
         STRA,R0 AD,R1
         ADDI,R1 1
         ADDI,R2 1
         COMI,R2 4
         BCFR,EQ UPDIG
         RETC,UN
*
*----------------------------------------------------------------------
*  PRNUM : print A
*     0.1 <= |A| < 1E6 : plain, else d.dddddE+nn
*----------------------------------------------------------------------
PRNUM    LODA,R0 AD+1
         COMI,R0 0
         BCFR,EQ PRNZ
         LODI,R0 A' '
         BSTA,UN PUTC
         LODI,R0 A'0'
         BCTA,UN PUTC
PRNZ     LODA,R0 ASIGN
         COMI,R0 0
         BCTR,EQ PRBLANK
         LODI,R0 A'-'
         BSTA,UN PUTC
         BCTR,UN PRPOS
PRBLANK  LODI,R0 A' '
         BSTA,UN PUTC
PRPOS    LODI,R2 6                 R2 = last non zero digit
PRLAST   LODA,R0 AD,R2
         COMI,R0 0
         BCFR,EQ PRSEL
         SUBI,R2 1
         BCTR,UN PRLAST
PRSEL    LODA,R0 AEXP
         COMI,R0 63
         BCTA,LT PRSCI
         COMI,R0 69
         BCTA,GT PRSCI
         COMI,R0 63
         BCFR,EQ PRINT
         LODI,R0 A'0'              0.ddd
         BSTA,UN PUTC
         LODI,R0 A'.'
         BSTA,UN PUTC
         LODI,R1 1
         STRA,R2 PRTMP
PRFRAC   BSTA,UN PRDIG
         ADDI,R1 1
         COMA,R1 PRTMP
         BCFR,GT PRFRAC
         RETC,UN
PRINT    SUBI,R0 63                R3 = number of integer digits
         STRZ    R3
         LODI,R1 1
PRILP    BSTA,UN PRDIG
         ADDI,R1 1
         SUBI,R3 1
         BRNR,R3 PRILP
         STRA,R2 PRTMP             something after the point ?
         COMA,R1 PRTMP
         RETC,GT
         LODI,R0 A'.'
         BSTA,UN PUTC
PRDEC    BSTA,UN PRDIG
         ADDI,R1 1
         COMA,R1 PRTMP
         BCFR,GT PRDEC
         RETC,UN
*
PRSCI    LODI,R1 1
         BSTA,UN PRDIG
         COMI,R2 1
         BCTR,EQ PRE
         STRA,R2 PRTMP
         LODI,R0 A'.'
         BSTA,UN PUTC
         LODI,R1 2
PRSLP    BSTA,UN PRDIG
         ADDI,R1 1
         COMA,R1 PRTMP
         BCFR,GT PRSLP
PRE      LODI,R0 A'E'
         BSTA,UN PUTC
         LODA,R0 AEXP
         COMI,R0 64
         BCTR,LT PRENEG
         SUBI,R0 64
         STRA,R0 PRTMP
         LODI,R0 A'+'
         BCTR,UN PRESGN
PRENEG   LODI,R0 64
         SUBA,R0 AEXP
         STRA,R0 PRTMP
         LODI,R0 A'-'
PRESGN   BSTA,UN PUTC
         LODA,R0 PRTMP             two digits
         LODI,R3 A'0'
PRTENS   COMI,R0 10
         BCTR,LT PRUNIT
         SUBI,R0 10
         ADDI,R3 1
         BCTR,UN PRTENS
PRUNIT   STRA,R0 PRTMP
         LODZ    R3
         BSTA,UN PUTC
         LODA,R0 PRTMP
         ADDI,R0 A'0'
         BCTA,UN PUTC
*
*  print the digit of index R1
PRDIG    LODA,R0 AD,R1
         ADDI,R0 A'0'
         BCTA,UN PUTC
*
*----------------------------------------------------------------------
CODEND   EQU     $
*
*----------------------------------------------------------------------
*  Variables
*----------------------------------------------------------------------
ASIGN    RES     1
AEXP     RES     1
AD       RES     9
BSIGN    RES     1
BEXP     RES     1
BD       RES     9
PD       RES     14
PNUM     RES     4
ERRFL    RES     1
NSIG     RES     1
POINT    RES     1
SEEN     RES     1
ESIGN    RES     1
EVAL     RES     1
COUNT    RES     1
STICKY   RES     1
PRTMP    RES     1
CKHI     RES     1
CKLO     RES     1
PTR      RES     2
TP       RES     2                 text pointer
STP      RES     2
ITP      RES     2
FP       RES     2                 line being searched
CUR      RES     2                 line being executed
PEND     RES     2                 end marker of the program
SRC      RES     2
DST      RES     2
KP       RES     2
JMPV     RES     2
BUFP     RES     2
VPTR     RES     2
LPTR     RES     2
NUM      RES     2
OLD      RES     2
FIRST    RES     2
LAST     RES     2
DIGIT    RES     1
LEAD     RES     1
RLEN     RES     1
DIRECT   RES     1
MASK     RES     1
NPREC    RES     1
NEWOP    RES     1
CUROP    RES     1
VSP      RES     1
OSP      RES     1
GSP      RES     1
COL      RES     1
CHSAV    RES     1
KEEP     RES     1
QUOTE    RES     1
MSGX     RES     1
ERMSG    RES     1
VTYP     RES     1                 type of the last value popped
VTYPE    RES     1                 type of the last variable
LTYPE    RES     1
IHAVE    RES     1                 INPUT : values left in INBUF
IPOS     RES     1                 position of the next one
ONCNT    RES     1                 ON
ONKIND   RES     1
ONHIT    RES     1
ONNUM    RES     2
FDEPTH   RES     1
FCODE    RES     1
ARGC     RES     1
CNT      RES     1
SKIPN    RES     1
SLEN     RES     1
TBV      RES     1
TOSTR    RES     1
RAWFL    RES     1
SAVFL    RES     1
LOADFL   RES     1
WASCR    RES     1
SSP      RES     2                 first free byte of the string stack
SPTR     RES     2                 current string
SWP      RES     2
VTP      RES     2
LEFTP    RES     2
FNSP     RES     1                 DEF calls in progress
FSP      RES     1
FBASE    RES     1
FLIM     RES     4                 FLIM and FSTEP stay together
FSTEP    RES     4
XKEY     RES     2                 long name searched
XNAMES   RES     48                24 long names : letter + 1, character
*
*----------------------------------------------------------------------
*  Second page : numeric functions
*----------------------------------------------------------------------
         ORG     PAGE2
*
*  one numeric argument, result in A
NUMFN    LODA,R0 *AARGC
         COMI,R0 1
         BCFA,EQ ERSYN
         BSTA,UN VPOP
         BSTA,UN CHKNUM
         LODA,R0 *AFCODE
         COMI,R0 FSIN
         BCFA,LT MATHFN
         COMI,R0 FTAB
         BCTA,EQ FNTABF
         COMI,R0 FFRE
         BCTA,EQ FNFRE
         COMI,R0 FABS
         BCTR,EQ FNABS
         COMI,R0 FINT
         BCTR,EQ FNINT
         COMI,R0 FSGN
         BCTA,EQ FNSGN
         COMI,R0 FSQR
         BCTA,EQ FNSQR
         COMI,R0 FROUND
         BCTA,EQ FNROUND
         BCTA,UN FNRND
*
NUMPUSH  BSTA,UN VPUSH
         BCTA,UN EXOPER
*
FNABS    LODI,R0 0
         STRA,R0 *AASIGN
         BCTR,UN NUMPUSH
*
*  INT : the digits after the point are dropped (INT(-8.54) = -8)
FNINT    LODA,R0 *AAEXP
         COMI,R0 64
         BCTR,LT INTZERO           smaller than 1
         COMI,R0 68
         BCTR,GT NUMPUSH           no digit after the point
         SUBI,R0 62                first digit to drop
         STRZ    R1
INTCLR   LODI,R0 0
         STRA,R0 *AAD,R1
         ADDI,R1 1
         COMI,R1 9
         BCFR,EQ INTCLR
         BCTR,UN NUMPUSH
INTZERO  BSTA,UN CLRA
         BCTR,UN NUMPUSH
*
*  ROUND : nearest integer, a half goes away from zero
*  (add 0.5 with the sign of X, then drop the decimals)
FNROUND  LODA,R0 *AAEXP
         COMI,R0 68
         BCTA,GT NUMPUSH           already an integer
         BSTA,UN ATOB              B = X
         LODA,R0 *AASIGN           packed 0.5 with the sign of X
         IORI,R0 H'3F'
         STRA,R0 *APNUM
         LODI,R1 1
         LODI,R0 H'50'
         STRA,R0 *APNUM,R1
         LODI,R1 2
         LODI,R0 0
         STRA,R0 *APNUM,R1
         LODI,R1 3
         STRA,R0 *APNUM,R1
         BSTA,UN UNPACK
         BSTA,UN FADD
         BCTA,UN FNINT
*
*  SGN : -1, 0 or 1
FNSGN    LODA,R0 *AAD1
         COMI,R0 0
         BCTA,EQ NUMPUSH           A is zero
         LODA,R0 *AASIGN
         STRA,R0 SGNSAV
         BSTA,UN CLRA
         LODI,R0 1
         STRA,R0 *AAD1
         LODI,R0 64
         STRA,R0 *AAEXP
         LODA,R0 SGNSAV
         STRA,R0 *AASIGN
         BCTA,UN NUMPUSH
*
*  SQR : exact square root, one digit at a time.
*  The digits of X are taken two by two ; for each pair the odd
*  numbers 20*ROOT+1, 20*ROOT+3 ... are subtracted from the remainder,
*  the number of subtractions is the next digit of the root.
FNSQR    LODA,R0 *AAD1
         COMI,R0 0
         BCTA,EQ NUMPUSH           SQR(0) = 0
         LODA,R0 *AASIGN
         COMI,R0 0
         BCFA,EQ ERVAL             negative
         LODI,R1 14                clear the pairs
         LODI,R0 0
SQCLQ    STRA,R0 QD,R1,-
         BRNR,R1 SQCLQ
         LODI,R1 9                 clear remainder and root
         LODI,R0 0
SQCLR    STRA,R0 REMD,R1,-
         STRA,R0 ROOT,R1
         BRNR,R1 SQCLR
         LODA,R0 *AAEXP            odd exponent : first pair is D1 D2
         ANDI,R0 H'01'             even exponent : it is 0 D1
         EORI,R0 H'01'
         STRZ    R2                R2 = position of D1 in QD
         LODI,R3 1                 digit of X
SQDIGS   LODZ    R3
         STRZ    R1
         LODA,R0 *AAD,R1
         STRA,R0 DIGSAV
         LODZ    R2
         STRZ    R1
         LODA,R0 DIGSAV
         STRA,R0 QD,R1
         ADDI,R2 1
         ADDI,R3 1
         COMI,R3 7
         BCFR,EQ SQDIGS
         LODA,R0 *AAEXP            exponent of the root : half of it
         ADDI,R0 64
         ANDI,R0 H'FE'
         RRR,R0
         STRA,R0 SQEXP
         LODI,R0 0
         STRA,R0 SQPOS             position of the pair
*        REM = REM * 100 + pair
SQPAIR   LODI,R1 0
SQSHR    LODA,R0 REMD+2,R1
         STRA,R0 REMD,R1
         ADDI,R1 1
         COMI,R1 7
         BCFR,EQ SQSHR
         LODA,R1 SQPOS
         LODA,R0 QD,R1
         STRA,R0 REMD+7
         LODA,R0 QD+1,R1
         STRA,R0 REMD+8
*        T = 20 * ROOT + 1
         LODI,R1 9
         LODI,R2 0                 carry
SQDBL    SUBI,R1 1
         LODA,R0 ROOT,R1
         ADDA,R0 ROOT,R1
         ADDZ    R2
         LODI,R2 0
         COMI,R0 10
         BCTR,LT SQDBLP
         SUBI,R0 10
         LODI,R2 1
SQDBLP   STRA,R0 TD,R1
         COMI,R1 0
         BCFR,EQ SQDBL
         LODI,R1 0
SQSHT    LODA,R0 TD+1,R1
         STRA,R0 TD,R1
         ADDI,R1 1
         COMI,R1 8
         BCFR,EQ SQSHT
         LODI,R0 1
         STRA,R0 TD+8
         LODI,R3 0                 R3 = next digit of the root
SQCMP    LODI,R1 0                 REM >= T ?
SQCLP    LODA,R0 REMD,R1
         COMA,R0 TD,R1
         BCTR,GT SQSUB
         BCTA,LT SQSTOP
         ADDI,R1 1
         COMI,R1 9
         BCFR,EQ SQCLP
SQSUB    LODI,R1 9                 REM = REM - T
         LODI,R2 0                 borrow
SQSLP    SUBI,R1 1
         LODA,R0 REMD,R1
         SUBZ    R2
         SUBA,R0 TD,R1
         LODI,R2 0
         COMI,R0 10
         BCTR,LT SQSPUT
         ADDI,R0 10
         LODI,R2 1
SQSPUT   STRA,R0 REMD,R1
         COMI,R1 0
         BCFR,EQ SQSLP
         LODI,R1 8                 T = T + 2
         LODA,R0 TD,R1
         ADDI,R0 2
SQINC    COMI,R0 10
         BCTR,LT SQINCE
         SUBI,R0 10
         STRA,R0 TD,R1
         SUBI,R1 1
         LODA,R0 TD,R1
         ADDI,R0 1
         BCTR,UN SQINC
SQINCE   STRA,R0 TD,R1
         ADDI,R3 1
         BCTA,UN SQCMP
SQSTOP   LODI,R1 0                 ROOT = ROOT * 10 + digit
SQSHP    LODA,R0 ROOT+1,R1
         STRA,R0 ROOT,R1
         ADDI,R1 1
         COMI,R1 8
         BCFR,EQ SQSHP
         STRA,R3 ROOT+8
         LODA,R0 SQPOS
         ADDI,R0 2
         STRA,R0 SQPOS
         COMI,R0 14                7 digits : one more for the rounding
         BCFA,EQ SQPAIR
         BSTA,UN CLRA
         LODI,R2 1
SQRES    LODZ    R2
         STRZ    R1
         LODA,R0 ROOT+1,R1
         STRA,R0 *AAD,R1
         ADDI,R2 1
         COMI,R2 8
         BCFR,EQ SQRES
         LODA,R0 SQEXP
         STRA,R0 *AAEXP
         BSTA,UN NORM
         BCTA,UN NUMPUSH
*
*  RND(x) : 0 <= result < 1. A negative x first sets the seed.
*  SEED = SEED * H'010101' + H'276D3B' (modulo 2 power 24)
FNRND    LODA,R0 *AASIGN
         COMI,R0 0
         BCTR,EQ RNDNEXT
         BSTA,UN PACK
         LODI,R1 1
         LODA,R0 *APNUM,R1
         STRA,R0 SEED
         LODI,R1 2
         LODA,R0 *APNUM,R1
         STRA,R0 SEED+1
         LODI,R1 3
         LODA,R0 *APNUM,R1
         STRA,R0 SEED+2
RNDNEXT  LODA,R0 SEED              high byte += middle + low
         ADDA,R0 SEED+1
         ADDA,R0 SEED+2
         STRA,R0 SEED
         CPSL    H'01'
         PPSL    WC                additions with carry
         LODA,R0 SEED+1            middle += low
         ADDA,R0 SEED+2
         STRA,R0 SEED+1
         LODA,R0 SEED
         ADDI,R0 0
         STRA,R0 SEED
         CPSL    H'01'
         LODA,R0 SEED+2            add the constant
         ADDI,R0 H'3B'
         STRA,R0 SEED+2
         LODA,R0 SEED+1
         ADDI,R0 H'6D'
         STRA,R0 SEED+1
         LODA,R0 SEED
         ADDI,R0 H'27'
         STRA,R0 SEED
         CPSL    WC
*        6 decimal digits of SEED / 2 power 24
         LODA,R0 SEED
         STRA,R0 FRAC
         LODA,R0 SEED+1
         STRA,R0 FRAC+1
         LODA,R0 SEED+2
         STRA,R0 FRAC+2
         BSTA,UN CLRA
         LODI,R2 1                 digit index
RNDDIG   LODI,R0 0                 ACC = FRAC * 10, R1 = overflow
         STRA,R0 ACC
         STRA,R0 ACC+1
         STRA,R0 ACC+2
         LODI,R1 0
         LODI,R3 10
RNDADD   CPSL    H'01'
         PPSL    WC
         LODA,R0 ACC+2
         ADDA,R0 FRAC+2
         STRA,R0 ACC+2
         LODA,R0 ACC+1
         ADDA,R0 FRAC+1
         STRA,R0 ACC+1
         LODA,R0 ACC
         ADDA,R0 FRAC
         STRA,R0 ACC
         CPSL    WC
         TPSL    H'01'
         BCFR,EQ RNDNOC
         ADDI,R1 1
RNDNOC   BDRR,R3 RNDADD
         LODA,R0 ACC
         STRA,R0 FRAC
         LODA,R0 ACC+1
         STRA,R0 FRAC+1
         LODA,R0 ACC+2
         STRA,R0 FRAC+2
         STRA,R1 DIGSAV
         LODZ    R2
         STRZ    R1
         LODA,R0 DIGSAV
         STRA,R0 *AAD,R1
         ADDI,R2 1
         COMI,R2 7
         BCFA,EQ RNDDIG
         LODI,R0 63
         STRA,R0 *AAEXP
         BSTA,UN NORM
         BCTA,UN NUMPUSH
*
*
*----------------------------------------------------------------------
*  TAB(n) : the blanks needed to reach column n
*----------------------------------------------------------------------
FNTABF   BSTA,UN TOBYTE
         COMA,R0 *ACOL
         BCTR,GT TABPAD
         LODI,R0 0                 already there
         BCTR,UN TABSET
TABPAD   SUBA,R0 *ACOL
         COMI,R0 127
         BCTR,LT TABSET
         LODI,R0 127
TABSET   STRA,R0 PADLEN
         BSTA,UN SNEW
         BSTA,UN GETSPT            PP = SPTR
         LODI,R3 0
TABLP    COMA,R3 PADLEN
         BCTR,EQ TABEND
         ADDI,R3 1
         LODI,R0 A' '
         STRA,R0 *PP,R3
         BCTR,UN TABLP
TABEND   LODA,R0 PADLEN
         BSTA,UN SSEAL
         BCTA,UN EXOPER
*
GETSPT   LODA,R0 *ASPTR
         STRA,R0 PP
         LODI,R1 1
         LODA,R0 *ASPTR,R1
         STRA,R0 PP+1
         RETC,UN
*
*----------------------------------------------------------------------
*  letter [$] ( at TP ?  condition EQ : yes, R2 = array code, TP on (
*----------------------------------------------------------------------
ISARR    BSTA,UN SAVETP
         BSTA,UN CURCH
         SUBI,R0 A'A'
         STRZ    R2
         LODI,R0 0                 KEY = 11 * letter + digit + 1
         STRA,R0 KEY
         LODI,R0 1
         STRA,R0 KEY+1
         STRA,R0 ACODE             1 : number
         BSTA,UN SKIPC
         BSTA,UN CURCH
         SUBI,R0 A'A'
         COMI,R0 26
         BCTR,LT ISLONG
         COMI,R2 0
         BCTR,EQ ISDIG
ISKEY    LODI,R1 11
         BSTA,UN ADDKEY
         BDRR,R2 ISKEY
ISDIG    BSTA,UN CURCH
         SUBI,R0 A'0'
         COMI,R0 10
         BCFR,LT ISDOL
         ADDI,R0 1
         STRZ    R1
         BSTA,UN ADDKEY
         BSTA,UN SKIPC
         BSTA,UN SKALN
         BCTR,UN ISDOL
ISLONG   BSTA,UN XNAME
         ADDI,R0 1                 KEY = 287 + slot
         STRA,R0 KEY+1
         LODI,R0 1
         STRA,R0 KEY
ISDOL    BSTA,UN CURCH
         COMI,R0 A'$'
         BCFR,EQ ISAPAR
         LODI,R0 2                 2 : string
         STRA,R0 ACODE
         BSTA,UN SKIPC
ISAPAR   BSTA,UN PEEKC
         COMI,R0 A'('
         BCFA,EQ ISANOT
*        find the slot of this name, or take a free one
         LODI,R1 0
ISFIND   LODA,R0 ANAMES,R1
         IORA,R0 ANAMES+1,R1
         COMI,R0 0
         BCTR,EQ ISNEW
         LODA,R0 ANAMES,R1
         COMA,R0 KEY
         BCFR,EQ ISNEXT
         LODA,R0 ANAMES+1,R1
         COMA,R0 KEY+1
         BCTR,EQ ISGOT
ISNEXT   ADDI,R1 2
         COMI,R1 52
         BCTR,LT ISFIND
         BCTA,UN ERMEM             26 array names at most
ISNEW    LODA,R0 KEY
         STRA,R0 ANAMES,R1
         LODA,R0 KEY+1
         STRA,R0 ANAMES+1,R1
ISGOT    LODZ    R1
         RRR,R0                    slot = R1 / 2
         LODA,R2 ACODE
         COMI,R2 1
         BCFR,EQ ISSTR
         ADDI,R0 FANUM
         BCTR,UN ISDONE2
ISSTR    ADDI,R0 FASTR
ISDONE2  STRA,R0 ACODE
         STRZ    R2
         LODI,R0 0                 EQ
         RETC,UN
ISANOT   BSTA,UN RESTTP
         LODI,R0 1                 GT
         COMI,R0 0
         RETC,UN
ADDKEY   LODA,R0 KEY+1
         ADDZ    R1
         STRA,R0 KEY+1
         TPSL    H'01'
         RETC,LT
         LODA,R0 KEY
         ADDI,R0 1
         STRA,R0 KEY
         RETC,UN
*
*  array code -> index in the array table (0..25 numbers, 26..51 $)
ARRIDX   COMI,R0 FASTR
         BCTR,LT AIXNUM
         SUBI,R0 FASTR-26
         STRA,R0 EIDX
         RETC,UN
AIXNUM   SUBI,R0 FANUM
         STRA,R0 EIDX
         RETC,UN
*
*  subscripts "i[,j])" at TP -> LV1, LV2, LVN
SUBS     LODI,R0 0
         STRA,R0 LV2
         LODI,R0 1
         STRA,R0 LVN
         BSTA,UN EXPR
         BSTA,UN CHKNUM
         BSTA,UN TOBYTE
         STRA,R0 LV1
         BSTA,UN PEEKC
         COMI,R0 A','
         BCFR,EQ SUBCLO
         BSTA,UN SKIPC
         BSTA,UN EXPR
         BSTA,UN CHKNUM
         BSTA,UN TOBYTE
         STRA,R0 LV2
         LODI,R0 2
         STRA,R0 LVN
         BSTA,UN PEEKC
SUBCLO   COMI,R0 A')'
         BCFA,EQ ERSYN
         BCTA,UN SKIPC
*
*----------------------------------------------------------------------
*  LVALUE : the target of LET, INPUT and READ
*  LPTR = its address, LTYPE = 1 for a string, LKIND = 1 when it is a
*  string array element (a pointer into the string heap)
*----------------------------------------------------------------------
LVALUE   BSTA,UN PEEKC
         BSTA,UN ISLET
         BCFA,LT ERSYN
         BSTA,UN ISARR
         BCTR,EQ LVARR
         BSTA,UN GETVAR
         LODA,R0 *AVPTR
         STRA,R0 *ALPTR
         LODI,R1 1
         LODA,R0 *AVPTR,R1
         STRA,R0 *ALPTR,R1
         LODA,R0 *AVTYPE
         STRA,R0 *ALTYPE
         STRA,R0 LKIND             a string is a pointer in the heap
         RETC,UN
LVARR    LODZ    R2
         STRA,R0 LVCODE
         BSTA,UN SKIPC             (
         BSTA,UN SUBS
         LODA,R0 LVCODE
         BSTA,UN ARRIDX
         LODA,R0 LV1
         STRA,R0 E1
         LODA,R0 LV2
         STRA,R0 E2
         LODA,R0 LVN
         STRA,R0 ENSUB
         BSTA,UN ELEM
         LODA,R0 EADDR
         STRA,R0 *ALPTR
         LODI,R1 1
         LODA,R0 EADDR+1
         STRA,R0 *ALPTR,R1
         LODI,R0 0
         LODA,R2 LVCODE
         COMI,R2 FASTR
         BCTR,LT LVSET
         LODI,R0 1
LVSET    STRA,R0 *ALTYPE
         STRA,R0 LKIND
         RETC,UN
*
*  store the last result (VTYP) into the LVALUE
ASSIGN   LODA,R0 *AVTYP
         EORA,R0 *ALTYPE
         COMI,R0 0
         BCFA,EQ ERTYPE
STOREV   LODA,R0 *ALTYPE
         COMI,R0 0
         BCTA,EQ STORE
         BCTA,UN HSTORE
*
*  one value of the INPUT line. Numbers are separated by commas, a
*  string takes the rest of the line when it is the last variable.
INITEM   BSTA,UN PEEKC             another variable after this one ?
         STRA,R0 IMORE
         LODA,R3 *AIPOS
IBLANK   LODA,R0 *AINB2,R3
         COMI,R0 A' '
         BCFR,EQ ITYPE
         ADDI,R3 1
         BCTR,UN IBLANK
ITYPE    LODA,R0 *ALTYPE
         COMI,R0 0
         BCTA,EQ INUM
*        string
         BSTA,UN SRESET
         BSTA,UN SNEW
         BSTA,UN GETSPT
         LODI,R2 0                 length
         LODA,R0 *AINB2,R3
         COMI,R0 A'"'
         BCTR,EQ IQUOT
ISRAW    LODA,R0 *AINB2,R3
         COMI,R0 0
         BCTR,EQ ISDONE
         COMI,R0 A','
         BCFR,EQ ISPUT
         LODA,R0 IMORE
         COMI,R0 A','
         BCTR,EQ ISDONE
ISPUT    LODA,R0 *AINB2,R3
         ADDI,R2 1
         STRA,R0 *PP,R2
         ADDI,R3 1
         BCTR,UN ISRAW
IQUOT    ADDI,R3 1
         LODA,R0 *AINB2,R3
         COMI,R0 0
         BCTR,EQ ISDONE
         COMI,R0 A'"'
         BCTR,EQ IQEND
         ADDI,R2 1
         STRA,R0 *PP,R2
         BCTR,UN IQUOT
IQEND    ADDI,R3 1                 drop what follows the quote
         LODA,R0 *AINB2,R3
         COMI,R0 0
         BCTR,EQ ISDONE
         COMI,R0 A','
         BCFR,EQ IQEND
ISDONE   LODZ    R2
         STRA,R0 *PP
         BSTA,UN INEXT
         BSTA,UN STOREV
         BCTA,UN INMORE
*        number : copy to NBUF in upper case, then evaluate
INUM     LODI,R2 0                 position in NBUF
         STRA,R2 IDEPTH
INCOPY   LODA,R0 *AINB2,R3
         COMI,R0 0
         BCTA,EQ INEND
         COMI,R0 A'('
         BCFR,EQ INCLOS
         LODA,R1 IDEPTH
         ADDI,R1 1
         STRA,R1 IDEPTH
INCLOS   COMI,R0 A')'
         BCFR,EQ INSEP
         LODA,R1 IDEPTH
         SUBI,R1 1
         STRA,R1 IDEPTH
INSEP    COMI,R0 A','
         BCFR,EQ INCASE
         LODA,R1 IDEPTH            a comma between ( ) stays
         COMI,R1 0
         BCTR,EQ INEND
INCASE   COMI,R0 A'a'
         BCTR,LT INPUTC
         COMI,R0 A'z'
         BCTR,GT INPUTC
         SUBI,R0 32
INPUTC   STRA,R0 NBUF,R2
         ADDI,R2 1
         ADDI,R3 1
         BCTA,UN INCOPY
INEND    LODI,R0 0
         STRA,R0 NBUF,R2
         BSTA,UN INEXT
         BSTA,UN TOKNB             function names in the answer
         LODA,R0 *ATP              keep the program position
         STRA,R0 *AITP
         LODI,R1 1
         LODA,R0 *ATP,R1
         STRA,R0 *AITP,R1
         LODI,R0 NBUF/256
         STRA,R0 *ATP
         LODI,R0 NBUF-NBUF/256*256
         STRA,R0 *ATP,R1
         BSTA,UN EXPR
         BSTA,UN CHKNUM
         BSTA,UN STORE
         LODA,R0 *AITP
         STRA,R0 *ATP
         LODI,R1 1
         LODA,R0 *AITP,R1
         STRA,R0 *ATP,R1
         BCTA,UN INMORE
*  R3 = end of the value : remember whether another one follows
INEXT    LODI,R1 0
         LODA,R0 *AINB2,R3
         COMI,R0 A','
         BCFR,EQ INSET
         ADDI,R3 1
         STRA,R3 *AIPOS
         LODI,R1 1
INSET    STRA,R1 *AIHAVE
         RETC,UN
*
*----------------------------------------------------------------------
*  Comparisons, AND, OR, NOT : the result is -1 (true) or 0
*----------------------------------------------------------------------
RNOT     BSTA,UN VPOP
         BSTA,UN CHKNUM
         LODA,R0 *AAD1
         COMI,R0 0
         BCTA,EQ RTRUE
         BCTA,UN RFALSE
*        A = left, B = right
RLOGIC   LODI,R2 0
         LODA,R0 *AAD1
         COMI,R0 0
         BCTR,EQ RLB
         LODI,R2 1
RLB      LODI,R1 1
         LODA,R0 *ABD,R1
         COMI,R0 0
         BCTR,EQ RLOP
         ADDI,R2 1                 R2 = number of true operands
RLOP     LODA,R0 *ACUROP
         COMI,R0 A'a'
         BCTR,EQ RLAND
         COMI,R2 0
         BCTA,EQ RFALSE
         BCTA,UN RTRUE
RLAND    COMI,R2 2
         BCTA,EQ RTRUE
         BCTA,UN RFALSE
RREL     BSTA,UN NEGB
         BSTA,UN FADD              A = left - right
         LODI,R2 2
         LODA,R0 *AAD1
         COMI,R0 0
         BCTR,EQ RTEST
         LODI,R2 1
         LODA,R0 *AASIGN
         COMI,R0 0
         BCFR,EQ RTEST
         LODI,R2 4
*        R2 = 1 (less), 2 (equal) or 4 (greater)
RTEST    LODA,R0 *ACUROP
         ANDZ    R2
         COMI,R0 0
         BCTA,EQ RFALSE
RTRUE    BSTA,UN PWONE
         LODI,R0 H'80'
         STRA,R0 *AASIGN
         BCTA,UN RECHK
RFALSE   BSTA,UN CLRA
         BCTA,UN RECHK
*
*  operation between strings : right is at SPTR, left on the stack
RSTR     LODA,R0 *ACUROP
         COMI,R0 H'20'
         BCFA,LT CONCAT
         LODA,R0 *ASPTR
         STRA,R0 RIGHTP
         LODI,R1 1
         LODA,R0 *ASPTR,R1
         STRA,R0 RIGHTP+1
         BSTA,UN VPOP
         LODA,R0 *AVTYP
         COMI,R0 0
         BCTA,EQ ERTYPE
         LODA,R0 *ASPTR            LEFTQ = left string
         STRA,R0 LEFTQ
         LODI,R1 1
         LODA,R0 *ASPTR,R1
         STRA,R0 LEFTQ+1
         LODI,R3 0
SCLOOP   COMA,R3 *LEFTQ            end of one of them ?
         BCTR,EQ SCLEN
         COMA,R3 *RIGHTP
         BCTR,EQ SCLEN
         ADDI,R3 1
         LODA,R0 *LEFTQ,R3
         COMA,R0 *RIGHTP,R3
         BCTR,LT SCLT
         BCTR,GT SCGT
         BCTR,UN SCLOOP
SCLEN    LODA,R0 *LEFTQ            same start : compare the lengths
         COMA,R0 *RIGHTP
         BCTR,LT SCLT
         BCTR,GT SCGT
         LODI,R2 2
         BCTR,UN SCEND
SCLT     LODI,R2 1
         BCTR,UN SCEND
SCGT     LODI,R2 4
SCEND    LODA,R0 LEFTQ             drop both strings
         STRA,R0 *ASSP
         LODI,R1 1
         LODA,R0 LEFTQ+1
         STRA,R0 *ASSP,R1
         BCTA,UN RTEST
*
*----------------------------------------------------------------------
*  DEF FNx(v)=expression, and the calls
*  DEFT, per letter : body (2), address of v (2), 2 spare bytes
*  A frame of FNSTK : return TP (2), address of v (2), old value (4)
*----------------------------------------------------------------------
DODEF    LODA,R0 *ADIRECT
         COMI,R0 0
         BCFA,EQ ERSYN             only in a program
         BSTA,UN PEEKC
         COMI,R0 TKFN
         BCFA,EQ ERSYN
         BSTA,UN SKIPC
         BSTA,UN FNNAME            R0 = letter, 0..25
         STRZ    R2
         ADDZ    R2
         ADDZ    R2
         ADDZ    R0                x6
         STRA,R0 DEFIX
         BSTA,UN PEEKC
         COMI,R0 A'('
         BCFA,EQ ERSYN
         BSTA,UN SKIPC
         BSTA,UN PEEKC
         BSTA,UN ISLET
         BCFA,LT ERSYN
         BSTA,UN GETVAR
         LODA,R0 *AVTYPE
         COMI,R0 0
         BCFA,EQ ERTYPE
         BSTA,UN PEEKC
         COMI,R0 A')'
         BCFA,EQ ERSYN
         BSTA,UN SKIPC
         BSTA,UN PEEKC
         COMI,R0 A'='
         BCFA,EQ ERSYN
         BSTA,UN SKIPC
         LODA,R2 DEFIX
         LODA,R0 *ATP
         STRA,R0 DEFT,R2
         LODI,R1 1
         LODA,R0 *ATP,R1
         STRA,R0 DEFT+1,R2
         LODA,R0 *AVPTR
         STRA,R0 DEFT+2,R2
         LODA,R0 *AVPTR,R1
         STRA,R0 DEFT+3,R2
         LODI,R2 0                 skip the body, R2 = in quotes
DFSKIP   BSTA,UN CURCH
         COMI,R0 0
         BCTA,EQ NEXTST
         COMI,R0 A'"'
         BCFR,EQ DFNQ
         EORI,R2 1
DFNQ     COMI,R0 A':'
         BCFR,EQ DFADV
         COMI,R2 0
         BCTA,EQ NEXTST
DFADV    BSTA,UN SKIPC
         BCTR,UN DFSKIP
*  letter [digit] after FN : R0 = letter - 'A'
FNNAME   BSTA,UN PEEKC
         BSTA,UN ISLET
         BCFA,LT ERSYN
         SUBI,R0 A'A'
         STRA,R0 FNLET
         BSTA,UN SKIPC
         BSTA,UN CURCH
         SUBI,R0 A'0'
         COMI,R0 10
         BCFR,LT FNNDG
         BSTA,UN SKIPC
FNNDG    LODA,R0 FNLET
         RETC,UN
*
*  operand FNx( : a function of one argument
EXFN     BSTA,UN SKIPC
         BSTA,UN FNNAME
         ADDI,R0 OPFN
         STRZ    R2
         BCTA,UN EXFUNC
*
FNCALL   LODA,R0 *AARGC
         COMI,R0 1
         BCFA,EQ ERSYN
         BSTA,UN VPOP              A = the argument
         BSTA,UN CHKNUM
         LODA,R0 *AFCODE
         SUBI,R0 OPFN
         STRZ    R2
         ADDZ    R2
         ADDZ    R2
         ADDZ    R0                x6
         STRZ    R2
         LODA,R0 DEFT,R2
         COMI,R0 0
         BCTA,EQ ERSYN             not defined
         STRA,R0 BODY
         LODA,R0 DEFT+1,R2
         STRA,R0 BODY+1
         LODA,R0 DEFT+2,R2
         STRA,R0 FVAR
         LODA,R0 DEFT+3,R2
         STRA,R0 FVAR+1
         LODA,R3 *AFNSP
         COMI,R3 32
         BCFA,LT ERMEM             4 nested calls at most
         LODA,R0 *ATP
         STRA,R0 FNSTK,R3
         LODI,R1 1
         LODA,R0 *ATP,R1
         STRA,R0 FNSTK+1,R3
         LODA,R0 FVAR
         STRA,R0 FNSTK+2,R3
         LODA,R0 FVAR+1
         STRA,R0 FNSTK+3,R3
         LODI,R2 0                 keep the old value of v
FNKEEP   LODA,R0 *FVAR,R2
         STRA,R0 FNSTK+4,R3
         ADDI,R3 1
         ADDI,R2 1
         COMI,R2 4
         BCFR,EQ FNKEEP
         ADDI,R3 4
         STRA,R3 *AFNSP
         BSTA,UN PACK              v = argument
         LODI,R2 0
FNSET    LODA,R0 *APNUM,R2
         STRA,R0 *FVAR,R2
         ADDI,R2 1
         COMI,R2 4
         BCFR,EQ FNSET
         LODA,R0 BODY              evaluate the body
         STRA,R0 *ATP
         LODI,R1 1
         LODA,R0 BODY+1
         STRA,R0 *ATP,R1
         LODI,R2 A'F'
         BSTA,UN OPUSH
         BCTA,UN EXOPND
*        the value of the body is on the value stack
FNRET    LODA,R3 *AFNSP
         SUBI,R3 8
         STRA,R3 *AFNSP
         LODA,R0 FNSTK,R3
         STRA,R0 *ATP
         LODI,R1 1
         LODA,R0 FNSTK+1,R3
         STRA,R0 *ATP,R1
         LODA,R0 FNSTK+2,R3
         STRA,R0 FVAR
         LODA,R0 FNSTK+3,R3
         STRA,R0 FVAR+1
         LODI,R2 0
FNBACK   LODA,R0 FNSTK+4,R3
         STRA,R0 *FVAR,R2
         ADDI,R3 1
         ADDI,R2 1
         COMI,R2 4
         BCFR,EQ FNBACK
         BCTA,UN EXOPER
*
*----------------------------------------------------------------------
*  A ^ B : A = left, B = right, the exponent must be an integer
*----------------------------------------------------------------------
RPOW     LODI,R0 0
         STRA,R0 PCOUNT
         STRA,R0 PNEG
         LODI,R1 1
         LODA,R0 *ABD,R1
         COMI,R0 0
         BCTA,EQ PWGO              B = 0 : the result is 1
         LODA,R0 *ABEXP
         COMI,R0 64
         BCTA,LT POWF              smaller than 1
         COMI,R0 69
         BCTR,GT PWINT             no digit after the point
         SUBI,R0 62                first digit after the point
         STRZ    R1
PWSCAN   LODA,R0 *ABD,R1
         COMI,R0 0
         BCFA,EQ POWF              not an integer
         ADDI,R1 1
         COMI,R1 9
         BCFR,EQ PWSCAN
PWINT    LODA,R0 *ABEXP
         COMI,R0 66
         BCTA,GT EROVF             more than 3 digits
         SUBI,R0 63                number of integer digits
         STRZ    R2
         LODI,R1 1
PWDIG    LODA,R0 PCOUNT            PCOUNT = PCOUNT * 10 + digit
         COMI,R0 25
         BCTA,GT EROVF
         STRZ    R3
         ADDZ    R3                x2
         STRZ    R3
         ADDZ    R3                x4
         ADDA,R0 PCOUNT            x5
         STRZ    R3
         ADDZ    R3                x10
         ADDA,R0 *ABD,R1
         STRA,R0 PCOUNT
         ADDI,R1 1
         BDRR,R2 PWDIG
PWFRAC   COMI,R1 9                 no digit may follow
         BCTR,EQ PWSIGN
         LODA,R0 *ABD,R1
         COMI,R0 0
         BCFA,EQ ERVAL
         ADDI,R1 1
         BCTR,UN PWFRAC
PWSIGN   LODA,R0 *ABSIGN
         STRA,R0 PNEG
PWGO     BSTA,UN PACK              keep the base
         LODI,R1 4
PWKEEP   LODA,R0 *APNUM,R1,-
         STRA,R0 PBASE,R1
         BRNR,R1 PWKEEP
         BSTA,UN PWONE             A = 1
         BSTA,UN PWSAVE
PWLOOP   LODA,R0 PCOUNT
         COMI,R0 0
         BCTR,EQ PWDONE
         SUBI,R0 1
         STRA,R0 PCOUNT
         LODI,R1 4
PWB      LODA,R0 PBASE,R1,-
         STRA,R0 *APNUM,R1
         BRNR,R1 PWB
         BSTA,UN UNPACK
         BSTA,UN ATOB              B = base
         BSTA,UN PWLOAD            A = result
         BSTA,UN FMUL
         LODA,R0 *AERRFL
         COMI,R0 0
         BCFA,EQ EROVF
         BSTA,UN PWSAVE
         BCTR,UN PWLOOP
PWDONE   LODA,R0 PNEG
         COMI,R0 0
         BCTR,EQ PWRES
         BSTA,UN PWLOAD            1 / result
         BSTA,UN ATOB
         BSTA,UN PWONE
         BSTA,UN FDIV
         BCTA,UN RECHK
PWRES    BSTA,UN PWLOAD
         BCTA,UN RECHK
*
PWONE    BSTA,UN CLRA
         LODI,R0 1
         STRA,R0 *AAD1
         LODI,R0 64
         STRA,R0 *AAEXP
         RETC,UN
PWSAVE   BSTA,UN PACK
         LODI,R1 4
PWSV     LODA,R0 *APNUM,R1,-
         STRA,R0 PRES,R1
         BRNR,R1 PWSV
         RETC,UN
PWLOAD   LODI,R1 4
PWLD     LODA,R0 PRES,R1,-
         STRA,R0 *APNUM,R1
         BRNR,R1 PWLD
         BCTA,UN UNPACK
*
SRESET   LODI,R0 SSTK/256          empty the string stack
         STRA,R0 *ASSP
         LODI,R1 1
         LODI,R0 SSTK-SSTK/256*256
         STRA,R0 *ASSP,R1
         RETC,UN
*
*----------------------------------------------------------------------
*  Arrays : allocated downwards from PGEND.
*  ARRT, 4 bytes for each array : address (high = 0 : none), n1, n2
*----------------------------------------------------------------------
*  an array element met in an expression
APARR    LODA,R0 *AARGC
         COMI,R0 3
         BCFA,LT ERSYN
         STRA,R0 ENSUB
         LODI,R0 0
         STRA,R0 E2
         LODA,R0 ENSUB
         COMI,R0 2
         BCFR,EQ APSUB1
         BSTA,UN NUMARG
         STRA,R0 E2
APSUB1   BSTA,UN NUMARG
         STRA,R0 E1
         LODA,R0 *AFCODE
         BSTA,UN ARRIDX
         BSTA,UN ELEM
         LODA,R0 EIDX
         COMI,R0 26
         BCTR,LT APNUMB
         BCTR,UN APSTR             an array element
*        string variable : VPTR = address of its pointer
VARSTR   LODA,R0 *AVPTR
         STRA,R0 EADDR
         LODI,R1 1
         LODA,R0 *AVPTR,R1
         STRA,R0 EADDR+1
*        string : push a copy (EADDR = address of the pointer)
APSTR    LODA,R0 *EADDR
         COMI,R0 0
         BCTR,EQ APEMPTY
         STRA,R0 *ASRC
         LODI,R1 1
         LODA,R0 *EADDR,R1
         STRA,R0 *ASRC,R1
         BSTA,UN PUSHSTR
         BCTA,UN EXOPER
APEMPTY  BSTA,UN SNEW
         LODI,R0 0
         BSTA,UN SSEAL
         BCTA,UN EXOPER
APNUMB   LODI,R1 4
APNLP    LODA,R0 *EADDR,R1,-
         STRA,R0 *APNUM,R1
         BRNR,R1 APNLP
         BSTA,UN UNPACK
         BCTA,UN NUMPUSH
*
NUMARG   BSTA,UN VPOP
         BSTA,UN CHKNUM
         BCTA,UN TOBYTE
*
*  EADDR = address of the element E1, E2 of the array EIDX
ELEM     LODA,R0 EIDX
         ADDZ    R0
         STRZ    R1
         ADDZ    R1                EIDX * 4
         STRA,R0 EENT
         STRZ    R1
         LODA,R0 ARRT,R1
         COMI,R0 0
         BCFR,EQ ELDIM
         LODI,R0 11                not dimensioned : 0..10
         STRA,R0 DIMN1
         LODI,R0 1
         STRA,R0 DIMN2
         LODA,R0 ENSUB
         COMI,R0 2
         BCFR,EQ ELAUTO
         LODI,R0 11
         STRA,R0 DIMN2
ELAUTO   BSTA,UN ALLOC
ELDIM    LODA,R1 EENT
         LODA,R0 ARRT+2,R1
         STRA,R0 DIMN1
         LODA,R0 ARRT+3,R1
         STRA,R0 DIMN2
         LODA,R0 ENSUB
         COMI,R0 2
         BCTR,EQ ELRANG
         LODA,R0 DIMN2
         COMI,R0 1
         BCFA,EQ ERVAL             two subscripts are needed
ELRANG   LODA,R0 E1
         COMA,R0 DIMN1
         BCFA,LT ERVAL
         LODA,R0 E2
         COMA,R0 DIMN2
         BCFA,LT ERVAL
         LODI,R0 0                 OFFS = E1 * n2 + E2
         STRA,R0 OFFS
         STRA,R0 OFFS+1
         LODA,R2 E1
         COMI,R2 0
         BCTR,EQ ELADD2
ELMUL    LODA,R0 DIMN2
         BSTA,UN OFFADD
         BDRR,R2 ELMUL
ELADD2   LODA,R0 E2
         BSTA,UN OFFADD
         BSTA,UN OFFDBL            * 2 for a string pointer
         LODA,R0 EIDX
         COMI,R0 26
         BCFR,LT ELBASE
         BSTA,UN OFFDBL            * 4 for a number
ELBASE   LODA,R1 EENT
         LODA,R0 ARRT+1,R1
         ADDA,R0 OFFS+1
         STRA,R0 EADDR+1
         LODA,R0 ARRT,R1
         TPSL    H'01'
         BCFR,EQ ELNC
         ADDI,R0 1
ELNC     ADDA,R0 OFFS
         STRA,R0 EADDR
         RETC,UN
*
OFFADD   ADDA,R0 OFFS+1            OFFS = OFFS + R0
         STRA,R0 OFFS+1
         LODA,R0 OFFS
         TPSL    H'01'
         BCFR,EQ OFFNC
         ADDI,R0 1
OFFNC    STRA,R0 OFFS
         RETC,UN
OFFDBL   LODA,R0 OFFS+1            OFFS = OFFS * 2
         ADDA,R0 OFFS+1
         STRA,R0 OFFS+1
         LODA,R0 OFFS
         TPSL    H'01'
         BCTR,EQ OFFDC
         ADDA,R0 OFFS
         STRA,R0 OFFS
         RETC,UN
OFFDC    ADDA,R0 OFFS
         ADDI,R0 1
         STRA,R0 OFFS
         RETC,UN
*
*  create the array EIDX with DIMN1 x DIMN2 elements, all zero
ALLOC    BSTA,UN HINIT
         BSTA,UN COMPACT
         LODI,R0 0                 OFFS = size of one row
         STRA,R0 OFFS
         STRA,R0 OFFS+1
         LODA,R0 DIMN2
         BSTA,UN OFFADD
         BSTA,UN OFFDBL
         LODA,R0 EIDX
         COMI,R0 26
         BCFR,LT ALSAVE
         BSTA,UN OFFDBL
ALSAVE   LODA,R0 ARRBOT
         STRA,R0 OLDBOT
         LODA,R0 ARRBOT+1
         STRA,R0 OLDBOT+1
         LODA,R2 DIMN1
ALROW    LODA,R0 ARRBOT+1          ARRBOT = ARRBOT - row
         SUBA,R0 OFFS+1
         STRA,R0 ARRBOT+1
         LODA,R0 ARRBOT
         TPSL    H'01'
         BCTR,EQ ALNB
         SUBI,R0 1
ALNB     SUBA,R0 OFFS
         STRA,R0 ARRBOT
         COMA,R0 HTOP              still above the strings ?
         BCTR,GT ALFIT
         BCTR,LT ALFULL
         LODA,R0 ARRBOT+1
         COMA,R0 HTOP+1
         BCFR,LT ALFIT
ALFULL   LODA,R0 OLDBOT
         STRA,R0 ARRBOT
         LODA,R0 OLDBOT+1
         STRA,R0 ARRBOT+1
         BCTA,UN ERMEM
ALFIT    BDRA,R2 ALROW
         LODA,R1 EENT
         LODA,R0 ARRBOT
         STRA,R0 ARRT,R1
         STRA,R0 PP
         LODA,R0 ARRBOT+1
         STRA,R0 ARRT+1,R1
         STRA,R0 PP+1
         LODA,R0 DIMN1
         STRA,R0 ARRT+2,R1
         LODA,R0 DIMN2
         STRA,R0 ARRT+3,R1
ALZERO   LODA,R0 PP                clear up to the old bottom
         COMA,R0 OLDBOT
         BCFR,EQ ALZPUT
         LODA,R0 PP+1
         COMA,R0 OLDBOT+1
         RETC,EQ
ALZPUT   LODI,R0 0
         STRA,R0 *PP
         LODA,R0 PP+1
         ADDI,R0 1
         STRA,R0 PP+1
         BCFR,EQ ALZERO
         LODA,R0 PP
         ADDI,R0 1
         STRA,R0 PP
         BCTR,UN ALZERO
*
*  forget the arrays, their strings and the DATA position
CLRARR   LODI,R1 208
         LODI,R0 0
CAARR    STRA,R0 ARRT,R1,-
         BRNR,R1 CAARR
         LODA,R0 HTOP              strings in the heap ?
         COMI,R0 0
         BCTR,EQ CANOS
         LODI,R1 0                 forget them : 572 bytes
         LODI,R0 0
CASTR    STRA,R0 *ASV0,R1
         STRA,R0 *ASV1,R1
         STRA,R0 *ASV2,R1
         ADDI,R1 1
         COMI,R1 0
         BCFR,EQ CASTR
CANOS    STRA,R0 HTOP              the heap is set up when needed
         STRA,R0 DPTR
         STRA,R0 ARRBOT+1
         LODI,R0 PGEND/256
         STRA,R0 ARRBOT
         LODI,R1 208               array names and DEF
         LODI,R0 0
CANAM    STRA,R0 ANAMES,R1,-
         BRNR,R1 CANAM
         RETC,UN
*
*  DIM name(n[,m]) [, ...]
DODIM    BSTA,UN PEEKC
         BSTA,UN ISLET
         BCFA,LT ERSYN
         BSTA,UN ISARR
         BCFA,EQ ERSYN
         LODZ    R2
         STRA,R0 LVCODE
         BSTA,UN SKIPC             (
         BSTA,UN SUBS
         LODA,R0 LVCODE
         BSTA,UN ARRIDX
         LODA,R0 LV1
         COMI,R0 255
         BCTA,EQ ERVAL             too big
         ADDI,R0 1
         STRA,R0 DIMN1
         LODA,R0 LV2
         COMI,R0 255
         BCTA,EQ ERVAL
         ADDI,R0 1
         STRA,R0 DIMN2
         LODA,R0 EIDX
         ADDZ    R0
         STRZ    R1
         ADDZ    R1
         STRA,R0 EENT
         STRZ    R1
         LODA,R0 ARRT,R1
         COMI,R0 0
         BCFA,EQ ERVAL             already dimensioned
         BSTA,UN ALLOC
         BSTA,UN PEEKC
         COMI,R0 A','
         BCFA,EQ NEXTST
         BSTA,UN SKIPC
         BCTA,UN DODIM
*
*----------------------------------------------------------------------
*  String heap, growing upwards from the end of the program.
*  A block : owner address (2), length, characters. The owner is the
*  array element which points to the length byte ; 0 = free block.
*----------------------------------------------------------------------
HINIT    LODA,R0 HTOP
         COMI,R0 0
         RETC,GT
         LODA,R0 *APEND            start after the end marker
         STRA,R0 HBASE
         LODI,R1 1
         LODA,R0 *APEND,R1
         ADDI,R0 1
         STRA,R0 HBASE+1
         STRA,R0 HTOP+1
         LODA,R0 HBASE
         TPSL    H'01'
         BCFR,EQ HINC
         ADDI,R0 1
         STRA,R0 HBASE
HINC     STRA,R0 HTOP
         RETC,UN
*
*  string array element at LPTR = string at SPTR
HSTORE   BSTA,UN HINIT
         LODA,R0 *ALPTR
         STRA,R0 ELP
         LODI,R1 1
         LODA,R0 *ALPTR,R1
         STRA,R0 ELP+1
         LODA,R0 *ELP              old string ?
         COMI,R0 0
         BCTR,EQ HSNEW
         STRA,R0 PP                PP = old - 2 : its owner
         LODI,R1 1
         LODA,R0 *ELP,R1
         SUBI,R0 2
         STRA,R0 PP+1
         LODA,R0 PP
         TPSL    H'01'
         BCTR,EQ HSNB
         SUBI,R0 1
         STRA,R0 PP
HSNB     LODI,R0 0
         STRA,R0 *PP               free block
         STRA,R0 *ELP
         LODI,R1 1
         STRA,R0 *ELP,R1
HSNEW    BSTA,UN GETSPT
         LODA,R0 *PP
         COMI,R0 0
         RETC,EQ                   empty string : no block
         ADDI,R0 3
         STRA,R0 BSIZE
         BSTA,UN HROOM
         BCTR,EQ HSFIT
         BSTA,UN COMPACT
         BSTA,UN HROOM
         BCFA,EQ ERMEM
HSFIT    BSTA,UN GETSPT            PP = the new string
         LODA,R0 ELP               owner
         STRA,R0 *HTOP
         LODI,R1 1
         LODA,R0 ELP+1
         STRA,R0 *HTOP,R1
         LODA,R0 HTOP+1            CW = HTOP + 2
         ADDI,R0 2
         STRA,R0 CW+1
         LODA,R0 HTOP
         TPSL    H'01'
         BCFR,EQ HSNC
         ADDI,R0 1
HSNC     STRA,R0 CW
         STRA,R0 *ELP              the element points to the length
         LODI,R1 1
         LODA,R0 CW+1
         STRA,R0 *ELP,R1
         LODA,R0 BSIZE             copy length and characters
         SUBI,R0 2
         STRA,R0 PADLEN
         LODI,R3 0
HSCPY    LODA,R0 *PP,R3
         STRA,R0 *CW,R3
         ADDI,R3 1
         COMA,R3 PADLEN
         BCFR,EQ HSCPY
         LODA,R0 HTOP+1            HTOP = HTOP + BSIZE
         ADDA,R0 BSIZE
         STRA,R0 HTOP+1
         LODA,R0 HTOP
         TPSL    H'01'
         BCFR,EQ HSNC2
         ADDI,R0 1
HSNC2    STRA,R0 HTOP
         RETC,UN
*
*  condition EQ when BSIZE bytes are free
HROOM    LODA,R0 HTOP+1
         ADDA,R0 BSIZE
         STRA,R0 OFFS+1
         LODA,R0 HTOP
         TPSL    H'01'
         BCFR,EQ HRNC
         ADDI,R0 1
HRNC     COMA,R0 ARRBOT
         BCTR,LT HRYES
         BCTR,GT HRNO
         LODA,R0 OFFS+1
         COMA,R0 ARRBOT+1
         BCTR,GT HRNO
HRYES    LODI,R0 0
         RETC,UN
HRNO     LODI,R0 1
         COMI,R0 0
         RETC,UN
*
*  move the used blocks down over the free ones
COMPACT  LODA,R0 HBASE
         STRA,R0 CR1
         STRA,R0 CW
         LODA,R0 HBASE+1
         STRA,R0 CR1+1
         STRA,R0 CW+1
CPLOOP   LODA,R0 CR1
         COMA,R0 HTOP
         BCFR,EQ CPBLK
         LODA,R0 CR1+1
         COMA,R0 HTOP+1
         BCFR,EQ CPBLK
         LODA,R0 CW
         STRA,R0 HTOP
         LODA,R0 CW+1
         STRA,R0 HTOP+1
         RETC,UN
CPBLK    LODI,R1 2
         LODA,R0 *CR1,R1
         ADDI,R0 3
         STRA,R0 CSIZE
         LODA,R0 *CR1              owner
         COMI,R0 0
         BCTA,EQ CPNEXT
         STRA,R0 OWNP
         LODI,R1 1
         LODA,R0 *CR1,R1
         STRA,R0 OWNP+1
         LODI,R3 0
CPMOVE   LODA,R0 *CR1,R3
         STRA,R0 *CW,R3
         ADDI,R3 1
         COMA,R3 CSIZE
         BCFR,EQ CPMOVE
         LODA,R0 CW+1              the owner follows its string
         ADDI,R0 2
         LODI,R1 1
         STRA,R0 *OWNP,R1
         LODA,R0 CW
         TPSL    H'01'
         BCFR,EQ CPNC
         ADDI,R0 1
CPNC     STRA,R0 *OWNP
         LODA,R0 CW+1              CW = CW + CSIZE
         ADDA,R0 CSIZE
         STRA,R0 CW+1
         LODA,R0 CW
         TPSL    H'01'
         BCFR,EQ CPNC2
         ADDI,R0 1
CPNC2    STRA,R0 CW
CPNEXT   LODA,R0 CR1+1
         ADDA,R0 CSIZE
         STRA,R0 CR1+1
         LODA,R0 CR1
         TPSL    H'01'
         BCFR,EQ CPNC3
         ADDI,R0 1
CPNC3    STRA,R0 CR1
         BCTA,UN CPLOOP
*
*----------------------------------------------------------------------
*  READ, DATA, RESTORE. DATA must be first on its line.
*----------------------------------------------------------------------
DOREST   LODI,R0 0
         STRA,R0 DPTR
         BCTA,UN NEXTST
*
DOREAD   BSTA,UN LVALUE
         BSTA,UN DNEXT             DPTR = next item
         LODA,R0 *ALTYPE
         COMI,R0 0
         BCTA,EQ RDNUM
*        string : "quoted" or up to the comma
         BSTA,UN SRESET
         BSTA,UN SNEW
         BSTA,UN GETSPT
         LODI,R3 0
         LODA,R0 *DPTR
         COMI,R0 A'"'
         BCTR,EQ RDQUOT
RDRAW    LODA,R0 *DPTR
         COMI,R0 0
         BCTR,EQ RDSEAL
         COMI,R0 A','
         BCTR,EQ RDSEAL
         ADDI,R3 1
         STRA,R0 *PP,R3
         BSTA,UN DINC
         BCTR,UN RDRAW
RDQUOT   BSTA,UN DINC
         LODA,R0 *DPTR
         COMI,R0 0
         BCTR,EQ RDSEAL
         COMI,R0 A'"'
         BCTR,EQ RDQEND
         ADDI,R3 1
         STRA,R0 *PP,R3
         BCTR,UN RDQUOT
RDQEND   BSTA,UN DINC
RDSEAL   LODZ    R3
         STRA,R0 *PP
         BSTA,UN STOREV
         BCTR,UN RDMORE
*        number : PARSE reads at TP
RDNUM    BSTA,UN SAVETP
         LODA,R0 DPTR
         STRA,R0 *ATP
         LODI,R1 1
         LODA,R0 DPTR+1
         STRA,R0 *ATP,R1
         BSTA,UN PARSE
         LODA,R0 *ATP
         STRA,R0 DPTR
         LODI,R1 1
         LODA,R0 *ATP,R1
         STRA,R0 DPTR+1
         BSTA,UN RESTTP
         LODA,R0 *AERRFL
         COMI,R0 0
         BCFA,EQ ERSYN
         BSTA,UN STORE
RDMORE   BSTA,UN PEEKC
         COMI,R0 A','
         BCFA,EQ NEXTST
         BSTA,UN SKIPC
         BCTA,UN DOREAD
*
*  DPTR = start of the next DATA item
DNEXT    LODA,R0 DPTR
         COMI,R0 0
         BCTR,EQ DNFIRST
         BSTA,UN DSKIP
         COMI,R0 A','
         BCFR,EQ DNLINE
         BSTA,UN DINC
         BCTA,UN DSKIP
DNLINE   BSTA,UN DADDLEN           the next line
         BCTR,UN DNSCAN
DNFIRST  LODI,R0 PROG/256
         STRA,R0 DLINE
         LODI,R0 PROG-PROG/256*256
         STRA,R0 DLINE+1
DNSCAN   LODA,R0 *DLINE
         COMI,R0 H'FF'
         BCTA,EQ DNOUT
         LODA,R0 DLINE+1           DPTR = DLINE + 3
         ADDI,R0 3
         STRA,R0 DPTR+1
         LODA,R0 DLINE
         TPSL    H'01'
         BCFR,EQ DNNC
         ADDI,R0 1
DNNC     STRA,R0 DPTR
         BSTA,UN DSKIP
         COMI,R0 TKDATA
         BCFR,EQ DNLINE
         BSTA,UN DINC
         BCTA,UN DSKIP
DNOUT    LODI,R0 0
         STRA,R0 DPTR
         LODI,R2 MSGOD-MSGS
         BCTA,UN ERROR
*
DADDLEN  LODI,R1 2                 DLINE = DLINE + length
         LODA,R0 *DLINE,R1
         ADDA,R0 DLINE+1
         STRA,R0 DLINE+1
         LODA,R0 DLINE
         TPSL    H'01'
         BCFR,EQ DANC
         ADDI,R0 1
DANC     STRA,R0 DLINE
         RETC,UN
*  R0 = next non blank character at DPTR
DSKIP    LODA,R0 *DPTR
         COMI,R0 A' '
         BCFR,EQ DSEND
         BSTA,UN DINC
         BCTR,UN DSKIP
DSEND    RETC,UN
DINC     LODA,R0 DPTR+1
         ADDI,R0 1
         STRA,R0 DPTR+1
         RETC,GT
         RETC,LT
         LODA,R0 DPTR
         ADDI,R0 1
         STRA,R0 DPTR
         RETC,UN
*
*----------------------------------------------------------------------
*  Tokenizer : replace the keywords of a zero terminated line by their
*  token, in place (the line can only get shorter)
*----------------------------------------------------------------------
TOKLIN   LODI,R0 LINE/256
         STRA,R0 TKB
         LODI,R0 LINE-LINE/256*256
         STRA,R0 TKB+1
         BCTR,UN TOKEN
TOKNB    LODI,R0 NBUF/256
         STRA,R0 TKB
         LODI,R0 NBUF-NBUF/256*256
         STRA,R0 TKB+1
TOKEN    LODI,R0 0
         STRA,R0 TKRD              read index
         STRA,R0 TKWR              write index
         STRA,R0 TKQ               inside quotes
TKLOOP   LODA,R1 TKRD
         LODA,R0 *TKB,R1
         COMI,R0 0
         BCTA,EQ TKDONE
         COMI,R0 A'"'
         BCFR,EQ TKNQ
         LODA,R2 TKQ
         EORI,R2 1
         STRA,R2 TKQ
         BCTA,UN TKCOPY
TKNQ     LODA,R2 TKQ
         COMI,R2 0
         BCFA,EQ TKCOPY
         COMI,R0 H'80'             8 bit characters only in strings
         BCTR,LT TKSCAN
         LODI,R0 A'?'
         BCTA,UN TKCOPY
*        compare the text with the names starting with the same letter
TKSCAN   SUBI,R0 A'A'
         COMI,R0 26                not a letter : no keyword
         BCFA,LT TKPLAIN
         STRZ    R1
         ADDZ    R1
         STRZ    R1
         LODA,R0 LETTAB,R1
         STRA,R0 TKP
         LODA,R0 LETTAB+1,R1
         STRA,R0 TKP+1
TKENT    LODA,R0 *TKP
         COMI,R0 0
         BCTA,EQ TKPLAIN
         STRA,R0 TKTOK
         BSTA,UN TKINC
         LODA,R1 TKRD
         LODA,R0 *TKP              another letter : end of the group
         COMA,R0 *TKB,R1
         BCFA,EQ TKPLAIN
TKCMP    LODA,R0 *TKP
         COMI,R0 0
         BCTR,EQ TKFOUND
         COMA,R0 *TKB,R1
         BCFR,EQ TKSKIP
         BSTA,UN TKINC
         ADDI,R1 1
         BCTR,UN TKCMP
TKSKIP   BSTA,UN TKINC
         LODA,R0 *TKP
         COMI,R0 0
         BCFR,EQ TKSKIP
         BSTA,UN TKINC
         BCTR,UN TKENT
TKFOUND  STRA,R1 TKRD
         LODA,R0 TKTOK
         LODA,R1 TKWR
         STRA,R0 *TKB,R1
         ADDI,R1 1
         STRA,R1 TKWR
         COMI,R0 TKREM             the rest of the line is kept
         BCTR,EQ TKRAW
         COMI,R0 TKDATA
         BCTR,EQ TKRAW
         BCTA,UN TKLOOP
TKPLAIN  LODA,R1 TKRD
         LODA,R0 *TKB,R1
TKCOPY   LODA,R1 TKWR
         STRA,R0 *TKB,R1
         ADDI,R1 1
         STRA,R1 TKWR
         LODA,R1 TKRD
         ADDI,R1 1
         STRA,R1 TKRD
         BCTA,UN TKLOOP
TKRAW    LODA,R1 TKRD
         LODA,R0 *TKB,R1
         ADDI,R1 1
         STRA,R1 TKRD
         LODA,R1 TKWR
         STRA,R0 *TKB,R1
         ADDI,R1 1
         STRA,R1 TKWR
         COMI,R0 0
         BCFR,EQ TKRAW
         RETC,UN
TKDONE   LODA,R1 TKWR
         LODI,R0 0
         STRA,R0 *TKB,R1
         RETC,UN
*
TKFIRST  LODI,R0 TOKTAB/256
         STRA,R0 TKP
         LODI,R0 TOKTAB-TOKTAB/256*256
         STRA,R0 TKP+1
         RETC,UN
TKINC    LODA,R0 TKP+1
         ADDI,R0 1
         STRA,R0 TKP+1
         RETC,GT
         RETC,LT
         LODA,R0 TKP
         ADDI,R0 1
         STRA,R0 TKP
         RETC,UN
*
*  print the name of the token in R0 (R3 is kept)
PRTOK    STRA,R0 TKTOK
         BSTA,UN TKFIRST
PTENT    LODA,R0 *TKP
         COMI,R0 0
         RETC,EQ
         COMA,R0 TKTOK
         BCTR,EQ PTPRT
PTSKIP   BSTA,UN TKINC
         LODA,R0 *TKP
         COMI,R0 0
         BCFR,EQ PTSKIP
         BSTA,UN TKINC
         BCTR,UN PTENT
PTPRT    BSTA,UN TKINC
         LODA,R0 *TKP
         COMI,R0 0
         RETC,EQ
         BSTA,UN PUTC
         BCTR,UN PTPRT
*
*----------------------------------------------------------------------
*  FRE(x) : free bytes, after the strings have been packed
*----------------------------------------------------------------------
FNFRE    BSTA,UN HINIT
         BSTA,UN COMPACT
         BSTA,UN CLRA
         LODA,R2 ARRBOT            R2,R3 = ARRBOT - HTOP
         LODA,R3 ARRBOT+1
         SUBA,R3 HTOP+1
         TPSL    H'01'             borrow ?
         BCTR,EQ FRNB
         SUBI,R2 1
FRNB     SUBA,R2 HTOP
         LODI,R0 1
         STRA,R0 FRNUM             digit number
         LODI,R0 0
         STRA,R0 FRIX              index in FRPOW
FRDIG    LODI,R0 0
         STRA,R0 FRCNT
FRSUB    LODA,R1 FRIX
         LODZ    R2
         COMA,R0 FRPOW,R1
         BCTR,GT FRGE
         BCTR,LT FRPUT
         LODZ    R3
         COMA,R0 FRPOW+1,R1
         BCTR,LT FRPUT
FRGE     LODZ    R3
         SUBA,R0 FRPOW+1,R1
         STRZ    R3
         TPSL    H'01'
         BCTR,EQ FRNB2
         SUBI,R2 1
FRNB2    LODZ    R2
         SUBA,R0 FRPOW,R1
         STRZ    R2
         LODA,R0 FRCNT
         ADDI,R0 1
         STRA,R0 FRCNT
         BCTR,UN FRSUB
FRPUT    LODA,R1 FRNUM
         LODA,R0 FRCNT
         STRA,R0 *AAD,R1
         ADDI,R1 1
         STRA,R1 FRNUM
         LODA,R0 FRIX
         ADDI,R0 2
         STRA,R0 FRIX
         COMI,R0 8
         BCFA,EQ FRDIG
         LODZ    R3                the units
         STRA,R0 *AAD,R1
         LODI,R0 68
         STRA,R0 *AAEXP
         BSTA,UN NORM
         BCTA,UN NUMPUSH
FRPOW    DATA    H'27',H'10',H'03',H'E8',0,100,0,10
*
*----------------------------------------------------------------------
*  Tables
*----------------------------------------------------------------------
MSGS     EQU     $
MSGHI    DATA    A'BASIC 2650',0
MSGSN    DATA    A'SYNTAX',0
MSGNG    DATA    A'NO SUCH LINE',0
MSGRT    DATA    A'RETURN',0
MSGNX    DATA    A'NEXT',0
MSGMM    DATA    A'MEMORY',0
MSGOV    DATA    A'MATH',0
MSGTY    DATA    A'TYPE',0
MSGVA    DATA    A'VALUE',0
MSGST    DATA    A'STRING TOO LONG',0
MSGBK    DATA    A'BREAK',0
MSGOD    DATA    A'OUT OF DATA',0
MSGER    DATA    A' ERROR',0
MSGIN    DATA    A' IN ',0
*  keywords : token, name, 0.  Grouped by first letter (see LETTAB) ;
*  a name must come before its prefix.
*----------------------------------------------------------------------
*  SIN COS TAN ATN LOG EXP
*  The work is done on fixed point numbers of 18 digits, one digit per
*  byte : 6 before the point, 12 after. Such a number is named by its
*  offset in WREG. Only the final result is rounded to 6 digits.
*  LOG, EXP and ATN only use shifts and additions (digit by digit
*  method of the decimal pocket calculators), SIN and COS use series.
*  The hardware stack is small : the functions jump to each other and
*  only call the primitives, which never go deeper than one level.
*----------------------------------------------------------------------
WX       EQU     0
WY       EQU     18
WT       EQU     36
WS       EQU     54
WR       EQU     72
WU       EQU     90
WMA      EQU     108               used by WMUL and WDIV
WZ       EQU     126
*
*  register R2 = 0
WCLR     ADDI,R2 18
         LODI,R1 18
         LODI,R0 0
WCLRL    STRA,R0 WREG,R2,-
         BDRR,R1 WCLRL
         RETC,UN
*
*  R2 = R3
WCPY     ADDI,R2 18
         ADDI,R3 18
         LODI,R1 18
WCPYL    LODA,R0 WREG,R3,-
         STRA,R0 WREG,R2,-
         BDRR,R1 WCPYL
         RETC,UN
*
*  R2 = R2 + R3
WADD     ADDI,R2 18
         ADDI,R3 18
         LODI,R0 0
         STRA,R0 WCY
         LODI,R1 18
WADDL    LODA,R0 WREG,R2,-
         ADDA,R0 WREG,R3,-
         ADDA,R0 WCY
         COMI,R0 10
         BCFR,LT WADDC
         STRA,R0 WREG,R2
         LODI,R0 0
         STRA,R0 WCY
         BDRR,R1 WADDL
         RETC,UN
WADDC    SUBI,R0 10
         STRA,R0 WREG,R2
         LODI,R0 1
         STRA,R0 WCY
         BDRR,R1 WADDL
         RETC,UN
*
*  R2 = R2 - R3 (R2 >= R3)
WSUB     ADDI,R2 18
         ADDI,R3 18
         LODI,R0 0
         STRA,R0 WCY
         LODI,R1 18
WSUBL    LODA,R0 WREG,R2,-
         SUBA,R0 WREG,R3,-
         SUBA,R0 WCY
         COMI,R0 10                unsigned : a negative digit is big
         BCFR,LT WSUBB
         STRA,R0 WREG,R2
         LODI,R0 0
         STRA,R0 WCY
         BDRR,R1 WSUBL
         RETC,UN
WSUBB    ADDI,R0 10
         STRA,R0 WREG,R2
         LODI,R0 1
         STRA,R0 WCY
         BDRR,R1 WSUBL
         RETC,UN
*
*  compare R2 with R3 : condition GT, EQ or LT
WCMP     SUBI,R2 1
         SUBI,R3 1
         LODI,R1 18
WCMPL    LODA,R0 WREG,R2,+
         COMA,R0 WREG,R3,+
         RETC,GT
         RETC,LT
         BDRR,R1 WCMPL
         RETC,UN
*
*  condition EQ when R2 = 0
WTSTZ    SUBI,R2 1
         LODI,R1 18
WTSTL    LODA,R0 WREG,R2,+
         COMI,R0 0
         RETC,GT
         BDRR,R1 WTSTL
         RETC,UN
*
*  R2 = R3 shifted R0 places to the right (R2 may be R3)
WSHR     STRA,R0 WN
         ADDI,R2 18
         ADDI,R3 18
         SUBA,R3 WN
         LODI,R1 18
         SUBA,R1 WN
WSHRL    LODA,R0 WREG,R3,-
         STRA,R0 WREG,R2,-
         BDRR,R1 WSHRL
         LODA,R1 WN
         COMI,R1 0
         RETC,EQ
         LODI,R0 0
WSHRZ    STRA,R0 WREG,R2,-
         BDRR,R1 WSHRZ
         RETC,UN
*
*  R2 = R2 * 10
WSHL     SUBI,R2 1
         LODI,R1 17
         LODZ    R2
         STRZ    R3
         ADDI,R3 1
WSHLL    LODA,R0 WREG,R3,+
         STRA,R0 WREG,R2,+
         BDRR,R1 WSHLL
         LODI,R0 0
         STRA,R0 WREG,R2,+
         RETC,UN
*
*  R2 = R2 / R0, R0 from 1 to 25
WDIVI    STRA,R0 WN
         SUBI,R2 1
         LODI,R3 0                 remainder
         LODI,R1 18
WDIVIL   LODZ    R3                remainder * 10 + digit
         ADDZ    R0                x2
         STRZ    R3
         ADDZ    R0                x4
         ADDZ    R0                x8
         ADDZ    R3                x10
         ADDA,R0 WREG,R2,+
         STRZ    R3
         LODI,R0 0
         STRA,R0 WCY               quotient digit
WDIVIS   COMA,R3 WN
         BCTR,LT WDIVIP
         SUBA,R3 WN
         LODA,R0 WCY
         ADDI,R0 1
         STRA,R0 WCY
         BCTR,UN WDIVIS
WDIVIP   LODA,R0 WCY
         STRA,R0 WREG,R2
         BDRR,R1 WDIVIL
         RETC,UN
*
*  R2 = R2 * R3, R3 < 10
WMUL     STRA,R2 WDST
         STRA,R3 WMO
         LODZ    R2
         STRZ    R3
         LODI,R2 WMA
         BSTA,UN WCPY              multiplicand
         LODA,R2 WDST
         BSTA,UN WCLR
         LODI,R0 17                digit of the multiplier
         STRA,R0 WMI
WMULD    LODA,R2 WDST              product = product / 10
         LODZ    R2
         STRZ    R3
         LODI,R0 1
         BSTA,UN WSHR
         LODA,R1 WMO
         ADDA,R1 WMI
         LODA,R0 WREG,R1
         STRA,R0 WMC
WMULR    LODA,R0 WMC
         COMI,R0 0
         BCTR,EQ WMULN
         SUBI,R0 1
         STRA,R0 WMC
         LODA,R2 WDST
         LODI,R3 WMA
         BSTA,UN WADD
         BCTR,UN WMULR
WMULN    LODA,R0 WMI
         SUBI,R0 1
         STRA,R0 WMI
         COMI,R0 4                 the units digit is number 5
         BCFR,EQ WMULD
         RETC,UN
*
*  R2 = R2 / R3, the quotient must be less than 10
WDIV     STRA,R2 WDST
         STRA,R3 WMO
         LODI,R2 WMA               quotient
         BSTA,UN WCLR
         LODI,R0 5
         STRA,R0 WMI
WDIVD    LODI,R0 0
         STRA,R0 WMC
WDIVS    LODA,R2 WDST
         LODA,R3 WMO
         BSTA,UN WCMP
         BCTR,LT WDIVN
         LODA,R2 WDST
         LODA,R3 WMO
         BSTA,UN WSUB
         LODA,R0 WMC
         ADDI,R0 1
         STRA,R0 WMC
         BCTR,UN WDIVS
WDIVN    LODA,R1 WMI
         LODA,R0 WMC
         STRA,R0 WREG+WMA,R1
         LODA,R2 WDST
         BSTA,UN WSHL
         LODA,R0 WMI
         ADDI,R0 1
         STRA,R0 WMI
         COMI,R0 18
         BCFR,EQ WDIVD
         LODA,R2 WDST
         LODI,R3 WMA
         BCTA,UN WCPY
*
*  R2 = constant at offset R3 of LNTAB, ATTAB
WLDLN    ADDI,R2 18
         ADDI,R3 18
         LODI,R1 18
WLDLNL   LODA,R0 LNTAB,R3,-
         STRA,R0 WREG,R2,-
         BDRR,R1 WLDLNL
         RETC,UN
WLDAT    ADDI,R2 18
         ADDI,R3 18
         LODI,R1 18
WLDATL   LODA,R0 ATTAB,R3,-
         STRA,R0 WREG,R2,-
         BDRR,R1 WLDATL
         RETC,UN
*  R2 = 2 pi shifted, R3 = first digit taken in TPTAB
WLDTP    ADDI,R2 18
         ADDI,R3 18
         LODI,R1 18
WLDTPL   LODA,R0 TPTAB,R3,-
         STRA,R0 WREG,R2,-
         BDRR,R1 WLDTPL
         RETC,UN
*
*  R2 = |A|, A < 1E6
FTOW     STRA,R2 WDST
         BSTA,UN WCLR
         LODI,R2 68                R2 + k = place of the digit k
         SUBA,R2 *AAEXP
         LODI,R1 1
FTOWL    LODZ    R2
         ADDZ    R1
         COMI,R0 18                outside : too small
         BCFR,LT FTOWN
         ADDA,R0 WDST
         STRZ    R3
         LODA,R0 *AAD,R1
         STRA,R0 WREG,R3
FTOWN    ADDI,R1 1
         COMI,R1 7
         BCFR,EQ FTOWL
         RETC,UN
*
*  A = R2, rounded to 6 digits, positive
WTOF     STRA,R2 WDST
         BSTA,UN CLRA
         LODI,R2 0                 first non zero digit
WTOFS    LODZ    R2
         ADDA,R0 WDST
         STRZ    R1
         LODA,R0 WREG,R1
         COMI,R0 0
         BCFR,EQ WTOFF
         ADDI,R2 1
         COMI,R2 18
         BCFR,EQ WTOFS
         RETC,UN                   zero
WTOFF    LODI,R0 69
         SUBZ    R2
         STRA,R0 *AAEXP
         LODI,R1 1                 6 digits and one to round
WTOFC    LODZ    R2
         ADDZ    R1
         SUBI,R0 1
         COMI,R0 18
         BCFR,LT WTOFE
         ADDA,R0 WDST
         STRZ    R3
         LODA,R0 WREG,R3
         STRA,R0 *AAD,R1
WTOFE    ADDI,R1 1
         COMI,R1 8
         BCFR,EQ WTOFC
         BCTA,UN NORM
*
*  the argument is in A
MATHFN   LODI,R0 0
         STRA,R0 MRET
         STRA,R0 MPASS
         LODA,R0 *AASIGN
         STRA,R0 MNEG
         LODA,R0 *AFCODE
         COMI,R0 FEXP
         BCTA,EQ MEXP
         COMI,R0 FLOG
         BCTA,EQ MLOG
         COMI,R0 FCOS
         BCTR,EQ MCOS
*        SIN TAN ATN : x itself when it is very small
         LODA,R0 *AAD1
         COMI,R0 0
         BCTA,EQ NUMPUSH
         LODA,R0 *AAEXP
         COMI,R0 61
         BCTA,LT NUMPUSH
         LODA,R0 *AFCODE
         COMI,R0 FATN
         BCTA,EQ MATN
         BCTR,UN MTRIG
*
MCOS     LODA,R0 *AAD1
         COMI,R0 0
         BCTR,EQ MONE
         LODA,R0 *AAEXP
         COMI,R0 61
         BCFR,LT MTRIG
MONE     BSTA,UN PWONE
         BCTA,UN NUMPUSH
*
*  WX = |x| modulo 2 pi, then the quadrant
MTRIG    LODA,R0 *AAEXP
         COMI,R0 69                1000000 and more : no digit left
         BCTA,GT ERVAL
         LODI,R2 WX
         BSTA,UN FTOW
         LODI,R0 4                 2 pi * 10000, then * 1000 ...
         STRA,R0 MK
MRED     LODI,R2 WT
         LODA,R3 MK
         BSTA,UN WLDTP
MREDS    LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WCMP
         BCTR,LT MREDN
         LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WSUB
         BCTR,UN MREDS
MREDN    LODA,R0 MK
         SUBI,R0 1
         STRA,R0 MK
         COMI,R0 255
         BCFR,EQ MRED
         LODI,R2 WT                pi / 2
         LODI,R3 108
         BSTA,UN WLDAT
         LODI,R0 0
         STRA,R0 MQ
MQUAD    LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WCMP
         BCTR,LT MQDONE
         LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WSUB
         LODA,R0 MQ
         ADDI,R0 1
         STRA,R0 MQ
         BCTR,UN MQUAD
MQDONE   LODA,R0 *AFCODE           COS(x) = SIN(x + pi / 2)
         COMI,R0 FCOS
         BCFR,EQ MOCT
         LODA,R0 MQ
         ADDI,R0 1
         STRA,R0 MQ
         LODI,R0 0                 and COS(-x) = COS(x)
         STRA,R0 MNEG
MOCT     LODI,R0 0                 series used : 0 sine, 1 cosine
         STRA,R0 MSC
         LODA,R0 MQ                in the odd quadrants SIN <-> COS
         ANDI,R0 1
         STRA,R0 MSC
         LODI,R2 WT                above pi / 4 : use pi / 2 - x
         LODI,R3 0
         BSTA,UN WLDAT             pi / 4
         LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WCMP
         BCFR,GT MSIGN
         LODI,R2 WT
         LODI,R3 108
         BSTA,UN WLDAT
         LODI,R2 WT
         LODI,R3 WX
         BSTA,UN WSUB
         LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WCPY
         LODA,R0 MSC
         EORI,R0 1
         STRA,R0 MSC
MSIGN    LODI,R2 WR                WR = x
         LODI,R3 WX
         BSTA,UN WCPY
         LODI,R2 WU                WU = x * x
         LODI,R3 WX
         BSTA,UN WCPY
         LODI,R2 WU
         LODI,R3 WR
         BSTA,UN WMUL
*        sine, cosine : negative in the quadrants 2 and 3
*        tangent      : negative in the quadrants 1 and 3
         LODA,R1 MQ
         ANDI,R1 2
         LODA,R0 *AFCODE
         COMI,R0 FTAN
         BCFR,EQ MSNEG
         LODA,R1 MQ
         ANDI,R1 1
MSNEG    COMI,R1 0
         BCTR,EQ MSER
         LODA,R0 MNEG
         EORI,R0 H'80'
         STRA,R0 MNEG
*        WS = sum, WT = term of the series
MSER     LODA,R0 MSC
         COMI,R0 0
         BCTR,EQ MSSIN
         LODI,R2 WT                cosine : first term 1
         BSTA,UN WCLR
         LODI,R0 1
         STRA,R0 WREG+WT+5
         LODI,R0 1                 then / (1 * 2), / (3 * 4) ...
         BCTR,UN MSGO
MSSIN    LODI,R2 WT                sine : first term x
         LODI,R3 WR
         BSTA,UN WCPY
         LODI,R0 2                 then / (2 * 3), / (4 * 5) ...
MSGO     STRA,R0 MD
         LODI,R2 WS
         LODI,R3 WT
         BSTA,UN WCPY
         LODI,R0 0
         STRA,R0 MK                0 : subtract the next term
MSLOOP   LODI,R2 WT
         LODI,R3 WU
         BSTA,UN WMUL
         LODI,R2 WT
         LODA,R0 MD
         BSTA,UN WDIVI
         LODI,R2 WT
         LODA,R0 MD
         ADDI,R0 1
         BSTA,UN WDIVI
         LODI,R2 WT
         BSTA,UN WTSTZ
         BCTR,EQ MSEND
         LODI,R2 WS
         LODI,R3 WT
         LODA,R0 MK
         COMI,R0 0
         BCFR,EQ MSADD
         BSTA,UN WSUB
         BCTR,UN MSNEXT
MSADD    BSTA,UN WADD
MSNEXT   LODA,R0 MK
         EORI,R0 1
         STRA,R0 MK
         LODA,R0 MD
         ADDI,R0 2
         STRA,R0 MD
         BCTA,UN MSLOOP
MSEND    LODA,R0 *AFCODE
         COMI,R0 FTAN
         BCTR,EQ MTAN
         LODI,R2 WS
         BSTA,UN WTOF
         BCTA,UN MFIN
*        TAN : first the sine or cosine of the denominator
MTAN     LODA,R0 MPASS
         COMI,R0 0
         BCFR,EQ MTAN2
         LODI,R0 1
         STRA,R0 MPASS
         LODI,R2 WZ                keep the first one
         LODI,R3 WS
         BSTA,UN WCPY
         LODA,R0 MSC               and compute the other one
         EORI,R0 1
         STRA,R0 MSC
         BCTA,UN MSER
*        WZ = the series asked first, WS = the other one
MTAN2    LODI,R2 WS
         BSTA,UN WTOF
         BSTA,UN ATOB              B = divisor
         LODI,R2 WZ
         BSTA,UN WTOF
         BSTA,UN FDIV
         LODA,R0 *AERRFL
         COMI,R0 0
         BCFA,EQ EROVF
         BCTR,UN MFIN
*
*        give A the sign MNEG, unless it is zero
MFIN     LODA,R0 *AAD1
         COMI,R0 0
         BCTA,EQ NUMPUSH
         LODA,R0 MNEG
         STRA,R0 *AASIGN
         BCTA,UN NUMPUSH
*
*  ATN : rotate (WX, WY) = (1, x) down to angle 0, sum the angles
MATN     LODI,R0 0
         STRA,R0 MINV
         STRA,R0 *AASIGN
         LODA,R0 *AAEXP
         COMI,R0 64
         BCTR,LT MATSM
         BSTA,UN ATOB              x >= 1 : use 1 / x
         BSTA,UN PWONE
         BSTA,UN FDIV
         LODI,R0 1
         STRA,R0 MINV
MATSM    LODI,R2 WY
         BSTA,UN FTOW
         LODI,R2 WX
         BSTA,UN WCLR
         LODI,R0 1
         STRA,R0 WREG+WX+5
         LODI,R2 WS                the angle
         BSTA,UN WCLR
         LODI,R0 0
         STRA,R0 MJ
MATJ     LODI,R2 WT                WT = X * 10^-j
         LODI,R3 WX
         LODA,R0 MJ
         BSTA,UN WSHR
         LODI,R2 WY
         LODI,R3 WT
         BSTA,UN WCMP
         BCTR,LT MATNX
         LODI,R2 WU                WU = Y * 10^-j
         LODI,R3 WY
         LODA,R0 MJ
         BSTA,UN WSHR
         LODI,R2 WY
         LODI,R3 WT
         BSTA,UN WSUB
         LODI,R2 WX
         LODI,R3 WU
         BSTA,UN WADD
         LODA,R0 MJ                angle = angle + atan(10^-j)
         STRZ    R1
         LODA,R0 MUL18,R1
         STRZ    R3
         LODI,R2 WT
         BSTA,UN WLDAT
         LODI,R2 WS
         LODI,R3 WT
         BSTA,UN WADD
         BCTA,UN MATJ
MATNX    LODA,R0 MJ
         ADDI,R0 1
         STRA,R0 MJ
         COMI,R0 6
         BCFA,EQ MATJ
         LODI,R2 WY                what is left is Y / X
         LODI,R3 WX
         BSTA,UN WDIV
         LODI,R2 WS
         LODI,R3 WY
         BSTA,UN WADD
         LODA,R0 MINV
         COMI,R0 0
         BCTR,EQ MATOUT
         LODI,R2 WT                pi / 2 - angle
         LODI,R3 108
         BSTA,UN WLDAT
         LODI,R2 WT
         LODI,R3 WS
         BSTA,UN WSUB
         LODI,R2 WS
         LODI,R3 WT
         BSTA,UN WCPY
MATOUT   LODI,R2 WS
         BSTA,UN WTOF
         BCTA,UN MFIN
*
*  LOG : x = m * 10^e. m is multiplied by (1 + 10^-j) up to 10
MLOG     LODA,R0 *AAD1
         COMI,R0 0
         BCTA,EQ ERVAL
         LODA,R0 *AASIGN
         COMI,R0 0
         BCFA,EQ ERVAL
         LODA,R0 *AAEXP
         STRA,R0 MQ                e + 64
         LODI,R0 64                A = m
         STRA,R0 *AAEXP
         LODI,R2 WY
         BSTA,UN FTOW
         LODI,R2 WS                ln m = 0 when m = 1
         BSTA,UN WCLR
         LODI,R2 WT
         BSTA,UN WCLR
         LODI,R0 1
         STRA,R0 WREG+WT+5
         LODI,R2 WY
         LODI,R3 WT
         BSTA,UN WCMP
         BCTA,EQ MLEXP
         LODI,R2 WS                WS = ln 10
         LODI,R3 108
         BSTA,UN WLDLN
         LODI,R2 WZ                WZ = 10
         BSTA,UN WCLR
         LODI,R0 1
         STRA,R0 WREG+WZ+4
         LODI,R0 0
         STRA,R0 MJ
MLJ      LODI,R2 WT                WT = y * (1 + 10^-j)
         LODI,R3 WY
         LODA,R0 MJ
         BSTA,UN WSHR
         LODI,R2 WT
         LODI,R3 WY
         BSTA,UN WADD
         LODI,R2 WT
         LODI,R3 WZ
         BSTA,UN WCMP
         BCTR,GT MLNX
         LODI,R2 WY
         LODI,R3 WT
         BSTA,UN WCPY
         LODA,R0 MJ
         STRZ    R1
         LODA,R0 MUL18,R1
         STRZ    R3
         LODI,R2 WT
         BSTA,UN WLDLN
         LODI,R2 WS
         LODI,R3 WT
         BSTA,UN WSUB
         BCTA,UN MLJ
MLNX     LODA,R0 MJ
         ADDI,R0 1
         STRA,R0 MJ
         COMI,R0 6
         BCFA,EQ MLJ
         LODI,R2 WZ                what is left : (10 - y) / 10
         LODI,R3 WY
         BSTA,UN WSUB
         LODI,R2 WZ
         LODI,R3 WZ
         LODI,R0 1
         BSTA,UN WSHR
         LODI,R2 WS
         LODI,R3 WZ
         BSTA,UN WSUB
*        add e * ln 10
MLEXP    LODI,R2 WT
         LODI,R3 108
         BSTA,UN WLDLN
         LODI,R2 WX                |e| * ln 10
         BSTA,UN WCLR
         LODI,R0 0
         STRA,R0 MNEG
         LODA,R0 MQ
         SUBI,R0 64
         STRA,R0 MK
         LODA,R0 MQ
         COMI,R0 64
         BCFR,LT MLEMUL
         LODI,R0 64
         SUBA,R0 MQ
         STRA,R0 MK
         LODI,R0 H'80'
         STRA,R0 MNEG
MLEMUL   LODA,R0 MK
         COMI,R0 0
         BCTR,EQ MLESUM
         SUBI,R0 1
         STRA,R0 MK
         LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WADD
         BCTR,UN MLEMUL
MLESUM   LODA,R0 MNEG
         COMI,R0 0
         BCFR,EQ MLENEG
         LODI,R2 WS
         LODI,R3 WX
         BSTA,UN WADD
         BCTR,UN MLOUT
MLENEG   LODI,R2 WX                - (|e| * ln 10 - ln m)
         LODI,R3 WS
         BSTA,UN WSUB
         LODI,R2 WS
         LODI,R3 WX
         BSTA,UN WCPY
MLOUT    LODA,R0 MRET
         COMI,R0 1
         BCTR,EQ PWMUL
         LODI,R2 WS
         BSTA,UN WTOF
         BCTA,UN MFIN
*
*  ^ : WS = |LOG(A)|, with all its digits. WX = WS * |B|
PWMUL    LODI,R1 4
PWM2     LODA,R0 MPEXP,R1,-
         STRA,R0 *APNUM,R1
         BRNR,R1 PWM2
         BSTA,UN UNPACK            A = B
         LODA,R0 *AASIGN
         EORA,R0 MNEG
         STRA,R0 MNEG              sign of the product
         LODA,R0 *AAEXP
         STRA,R0 MK
         LODI,R2 WX
         BSTA,UN WCLR
PWMUP    LODA,R0 MK                WS = WS * 10^e
         COMI,R0 64
         BCFR,GT PWMDN
         SUBI,R0 1
         STRA,R0 MK
         LODA,R0 WREG+WS           no room left : too big anyway
         COMI,R0 0
         BCFA,EQ MEBIG
         LODI,R2 WS
         BSTA,UN WSHL
         BCTR,UN PWMUP
PWMDN    LODA,R0 MK
         COMI,R0 64
         BCFR,LT PWMGO
         ADDI,R0 1
         STRA,R0 MK
         LODI,R2 WS
         LODI,R3 WS
         LODI,R0 1
         BSTA,UN WSHR
         BCTR,UN PWMDN
PWMGO    LODI,R0 1                 the 6 digits of B
         STRA,R0 MJ
PWMDIG   LODA,R1 MJ
         LODA,R0 *AAD,R1
         STRA,R0 MK
PWMADD   LODA,R0 MK
         COMI,R0 0
         BCTR,EQ PWMNX
         SUBI,R0 1
         STRA,R0 MK
         LODI,R2 WX
         LODI,R3 WS
         BSTA,UN WADD
         BCTR,UN PWMADD
PWMNX    LODI,R2 WS
         LODI,R3 WS
         LODI,R0 1
         BSTA,UN WSHR
         LODA,R0 MJ
         ADDI,R0 1
         STRA,R0 MJ
         COMI,R0 7
         BCFR,EQ PWMDIG
         LODI,R0 2
         STRA,R0 MRET
         LODA,R0 WREG+WX           1000 and more
         IORA,R0 WREG+WX+1
         IORA,R0 WREG+WX+2
         BCFA,EQ MEBIG
         BCTR,UN MEXPW
*
*  EXP : |x| = k * ln 10 + r
MEXP     LODA,R0 *AAD1
         COMI,R0 0
         BCTA,EQ MEONE
         LODA,R0 *AAEXP
         COMI,R0 66
         BCTA,GT MEBIG             1000 and more
         LODI,R2 WX
         BSTA,UN FTOW
MEXPW    LODI,R2 WT                100 * ln 10
         LODI,R3 108
         BSTA,UN WLDLN
         LODI,R2 WT
         BSTA,UN WSHL
         LODI,R2 WT
         BSTA,UN WSHL
         LODI,R0 0
         STRA,R0 MK                k
         STRA,R0 MJ                0, 1, 2 : hundreds, tens, units
MEKS     LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WCMP
         BCTR,LT MEKN
         LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WSUB
         LODA,R0 MJ
         STRZ    R1
         LODA,R0 MPOW10,R1
         ADDA,R0 MK
         STRA,R0 MK
         COMI,R0 150
         BCTA,GT MEBIG
         BCTR,UN MEKS
MEKN     LODI,R2 WT
         LODI,R3 WT
         LODI,R0 1
         BSTA,UN WSHR
         LODA,R0 MJ
         ADDI,R0 1
         STRA,R0 MJ
         COMI,R0 3
         BCFR,EQ MEKS
         LODA,R0 MNEG              e^-x = 10^-(k+1) * e^(ln 10 - r)
         COMI,R0 0
         BCTR,EQ MEDIG
         LODI,R2 WX
         BSTA,UN WTSTZ
         BCTR,EQ MEDIG
         LODA,R0 MK
         ADDI,R0 1
         STRA,R0 MK
         LODI,R2 WT
         LODI,R3 108
         BSTA,UN WLDLN
         LODI,R2 WT
         LODI,R3 WX
         BSTA,UN WSUB
         LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WCPY
*        r = sum of nj * ln(1 + 10^-j) + rest
MEDIG    LODI,R0 0
         STRA,R0 MJ
MEDJ     LODA,R1 MJ
         LODI,R0 0
         STRA,R0 MNJ,R1
         LODA,R0 MUL18,R1
         STRZ    R3
         LODI,R2 WT
         BSTA,UN WLDLN
MEDS     LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WCMP
         BCTR,LT MEDN
         LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WSUB
         LODA,R1 MJ
         LODA,R0 MNJ,R1
         ADDI,R0 1
         STRA,R0 MNJ,R1
         BCTR,UN MEDS
MEDN     LODA,R0 MJ
         ADDI,R0 1
         STRA,R0 MJ
         COMI,R0 6
         BCFR,EQ MEDJ
         LODI,R0 1                 y = 1 + rest
         ADDA,R0 WREG+WX+5
         STRA,R0 WREG+WX+5
         LODI,R0 0
         STRA,R0 MJ
MEMJ     LODA,R1 MJ                then y = y * (1 + 10^-j), nj times
         LODA,R0 MNJ,R1
         COMI,R0 0
         BCTR,EQ MEMN
         SUBI,R0 1
         STRA,R0 MNJ,R1
         LODI,R2 WT
         LODI,R3 WX
         LODA,R0 MJ
         BSTA,UN WSHR
         LODI,R2 WX
         LODI,R3 WT
         BSTA,UN WADD
         BCTR,UN MEMJ
MEMN     LODA,R0 MJ
         ADDI,R0 1
         STRA,R0 MJ
         COMI,R0 6
         BCFR,EQ MEMJ
         LODI,R2 WX
         BSTA,UN WTOF
*        add k to the exponent, or subtract it
         LODA,R0 MNEG
         COMI,R0 0
         BCTR,EQ MEPOS
         LODA,R0 *AAEXP
         COMA,R0 MK
         BCTA,LT MEZERO
         SUBA,R0 MK
         STRA,R0 *AAEXP
         BCTR,UN MEOUT
MEPOS    LODA,R0 MK
         COMI,R0 64
         BCTA,GT EROVF
         ADDA,R0 *AAEXP
         COMI,R0 127
         BCTA,GT EROVF
         STRA,R0 *AAEXP
         BCTR,UN MEOUT
MEBIG    LODA,R0 MNEG
         COMI,R0 0
         BCTA,EQ EROVF
MEZERO   BSTA,UN CLRA
         BCTR,UN MEOUT
MEONE    BSTA,UN PWONE
MEOUT    LODA,R0 MRET
         COMI,R0 2
         BCTA,EQ RECHK             end of ^
         BCTA,UN NUMPUSH
*
*  A ^ B with B not an integer : EXP(B * LOG(A)), A must be positive
POWF     LODA,R0 *AAD1
         COMI,R0 0
         BCFR,EQ POWF1
         LODA,R0 *ABSIGN           0 ^ B = 0 for B > 0
         COMI,R0 0
         BCTA,EQ RECHK
         BCTA,UN ERVAL
POWF1    LODA,R0 *AASIGN
         COMI,R0 0
         BCFA,EQ ERVAL
         BSTA,UN PACK              keep A
         LODI,R1 4
POWF2    LODA,R0 *APNUM,R1,-
         STRA,R0 PBASE,R1
         BRNR,R1 POWF2
         BSTA,UN BTOA
         BSTA,UN PACK              keep B
         LODI,R1 4
POWF3    LODA,R0 *APNUM,R1,-
         STRA,R0 MPEXP,R1
         BRNR,R1 POWF3
         LODI,R1 4
POWF4    LODA,R0 PBASE,R1,-
         STRA,R0 *APNUM,R1
         BRNR,R1 POWF4
         BSTA,UN UNPACK
         LODI,R0 1
         STRA,R0 MRET
         BCTA,UN MLOG
*
MUL18    DATA    0,18,36,54,72,90
MPOW10   DATA    100,10,1
*
*  ln(1 + 10^-0)
LNTAB    DATA    0,0,0,0,0,0,6,9,3,1,4,7,1,8,0,5,6,0
*  ln(1 + 10^-1)
         DATA    0,0,0,0,0,0,0,9,5,3,1,0,1,7,9,8,0,4
*  ln(1 + 10^-2)
         DATA    0,0,0,0,0,0,0,0,9,9,5,0,3,3,0,8,5,3
*  ln(1 + 10^-3)
         DATA    0,0,0,0,0,0,0,0,0,9,9,9,5,0,0,3,3,3
*  ln(1 + 10^-4)
         DATA    0,0,0,0,0,0,0,0,0,0,9,9,9,9,5,0,0,0
*  ln(1 + 10^-5)
         DATA    0,0,0,0,0,0,0,0,0,0,0,9,9,9,9,9,5,0
*  ln 10
         DATA    0,0,0,0,0,2,3,0,2,5,8,5,0,9,2,9,9,4
*  atan(10^-0)
ATTAB    DATA    0,0,0,0,0,0,7,8,5,3,9,8,1,6,3,3,9,7
*  atan(10^-1)
         DATA    0,0,0,0,0,0,0,9,9,6,6,8,6,5,2,4,9,1
*  atan(10^-2)
         DATA    0,0,0,0,0,0,0,0,9,9,9,9,6,6,6,6,8,7
*  atan(10^-3)
         DATA    0,0,0,0,0,0,0,0,0,9,9,9,9,9,9,6,6,7
*  atan(10^-4)
         DATA    0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0
*  atan(10^-5)
         DATA    0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0
*  pi / 2
         DATA    0,0,0,0,0,1,5,7,0,7,9,6,3,2,6,7,9,5
*  2 pi : 5 zeros, then 17 digits, read from any of the first places
TPTAB    DATA    0,0,0,0,0,6,2,8,3,1,8
         DATA    5,3,0,7,1,7,9,5,8,6,5
*
TOKTAB   EQU     $
TK_A     EQU     $
         DATA    FASC,A'ASC',0
         DATA    FABS,A'ABS',0
         DATA    TKAND,A'AND',0
         DATA    FATN,A'ATN',0
TK_B     EQU     $
         DATA    TKBYE,A'BYE',0
TK_C     EQU     $
         DATA    FCHR,A'CHR$',0
         DATA    FCOS,A'COS',0
TK_D     EQU     $
         DATA    TKDIM,A'DIM',0
         DATA    TKDEF,A'DEF',0
         DATA    TKDATA,A'DATA',0
TK_E     EQU     $
         DATA    TKEND,A'END',0
         DATA    FEXP,A'EXP',0
TK_F     EQU     $
         DATA    FFRE,A'FRE',0
         DATA    TKFOR,A'FOR',0
         DATA    TKFN,A'FN',0
TK_G     EQU     $
         DATA    TKGOTO,A'GOTO',0
         DATA    TKGOSUB,A'GOSUB',0
TK_I     EQU     $
         DATA    FINT,A'INT',0
         DATA    TKIF,A'IF',0
         DATA    TKINPUT,A'INPUT',0
TK_L     EQU     $
         DATA    FLEN,A'LEN',0
         DATA    FLEFT,A'LEFT$',0
         DATA    TKLET,A'LET',0
         DATA    TKLOAD,A'LOAD',0
         DATA    TKLIST,A'LIST',0
         DATA    FLOG,A'LOG',0
TK_M     EQU     $
         DATA    FMID,A'MID$',0
TK_N     EQU     $
         DATA    TKNEXT,A'NEXT',0
         DATA    TKNEW,A'NEW',0
         DATA    TKNOT,A'NOT',0
TK_O     EQU     $
         DATA    TKOR,A'OR',0
         DATA    TKON,A'ON',0
TK_P     EQU     $
         DATA    TKPRINT,A'PRINT',0
         DATA    TKPR,A'PR',0
TK_R     EQU     $
         DATA    FRIGHT,A'RIGHT$',0
         DATA    FRND,A'RND',0
         DATA    FROUND,A'ROUND',0
         DATA    TKREAD,A'READ',0
         DATA    TKREST,A'RESTORE',0
         DATA    TKRET,A'RETURN',0
         DATA    TKREM,A'REM',0
         DATA    TKRUN,A'RUN',0
TK_S     EQU     $
         DATA    FSTR,A'STR$',0
         DATA    FSGN,A'SGN',0
         DATA    FSQR,A'SQR',0
         DATA    TKSTEP,A'STEP',0
         DATA    TKSTOP,A'STOP',0
         DATA    TKSAVE,A'SAVE',0
         DATA    FSIN,A'SIN',0
TK_T     EQU     $
         DATA    FTAB,A'TAB',0
         DATA    FTAN,A'TAN',0
         DATA    TKTO,A'TO',0
         DATA    TKTHEN,A'THEN',0
TK_V     EQU     $
         DATA    FVAL,A'VAL',0
TKNONE   DATA    0
*  first keyword of each letter
LETTAB   ACON    TK_A
         ACON    TK_B
         ACON    TK_C
         ACON    TK_D
         ACON    TK_E
         ACON    TK_F
         ACON    TK_G
         ACON    TKNONE
         ACON    TK_I
         ACON    TKNONE
         ACON    TKNONE
         ACON    TK_L
         ACON    TK_M
         ACON    TK_N
         ACON    TK_O
         ACON    TK_P
         ACON    TKNONE
         ACON    TK_R
         ACON    TK_S
         ACON    TK_T
         ACON    TKNONE
         ACON    TK_V
         ACON    TKNONE
         ACON    TKNONE
         ACON    TKNONE
         ACON    TKNONE
*
*  variables of the first page, seen from the second one
ACOL      ACON    COL
ASPTR     ACON    SPTR
AVPTR     ACON    VPTR
ALPTR     ACON    LPTR
AVTYPE    ACON    VTYPE
ALTYPE    ACON    LTYPE
AVTYP     ACON    VTYP
ASSP      ACON    SSP
ASRC      ACON    SRC
APEND     ACON    PEND
ATP       ACON    TP
AINB2    ACON    INBUF
AERRFL    ACON    ERRFL
AARGC    ACON    ARGC
AFCODE   ACON    FCODE
AASIGN   ACON    ASIGN
AAEXP    ACON    AEXP
AAD      ACON    AD
AAD1     ACON    AD+1
APNUM    ACON    PNUM
AIPOS    ACON    IPOS
AIHAVE   ACON    IHAVE
ABD      ACON    BD
ABEXP    ACON    BEXP
ABSIGN   ACON    BSIGN
AITP     ACON    ITP
ACUROP   ACON    CUROP
ADIRECT  ACON    DIRECT
AFNSP    ACON    FNSP
ASV0     ACON    SVARS
ASV1     ACON    SVARS+256
ASV2     ACON    SVARS+364
*
CODE2END EQU     $
*
*  variables of the second page
QD       RES     14                SQR : pairs of digits of X
REMD     RES     9                 SQR : remainder
TD       RES     9                 SQR : next odd number
ROOT     RES     9                 SQR : root
SQEXP    RES     1
SQPOS    RES     1
SGNSAV   RES     1
SEED     RES     3
FRAC     RES     3
ACC      RES     3
DIGSAV   RES     1
TKB      RES     2                 tokenizer : line
TKP      RES     2                 position in TOKTAB
TKRD     RES     1
TKWR     RES     1
TKQ      RES     1
TKTOK    RES     1
FRNUM    RES     1                 FRE
FRIX     RES     1
FRCNT    RES     1
IMORE    RES     1                 INPUT
IDEPTH   RES     1
NBUF     RES     128               one numeric value
PCOUNT   RES     1                 ^
PNEG     RES     1
PBASE    RES     4
PRES     RES     4
KEY      RES     2                 array name
ANAMES   RES     52                26 array names  } cleared
DEFT     RES     156               26 functions    } together
FNSTK    RES     32
DEFIX    RES     1
FNLET    RES     1
BODY     RES     2
FVAR     RES     2
RIGHTP   RES     2
LEFTQ    RES     2
PADLEN   RES     1
PP       RES     2                 pointers of the second page
CR1      RES     2
CW       RES     2
ELP      RES     2
ACODE    RES     1                 arrays
LVCODE   RES     1
LV1      RES     1
LV2      RES     1
LVN      RES     1
LKIND    RES     1
EIDX     RES     1
EENT     RES     1
E1       RES     1
E2       RES     1
ENSUB    RES     1
DIMN1    RES     1
DIMN2    RES     1
EADDR    RES     2
OFFS     RES     2
ARRBOT   RES     2                 lowest address used by the arrays
OLDBOT   RES     2
HBASE    RES     2                 string heap
HTOP     RES     2                 high byte 0 : not set up
BSIZE    RES     1
CSIZE    RES     1                 compaction
OWNP     RES     2
DPTR     RES     2                 next DATA item, high 0 : first
DLINE    RES     2
ARRT     RES     208               52 arrays
*  math functions
WREG     RES     144               8 numbers of 18 digits
WCY      RES     1                 carry
WN       RES     1
WMO      RES     1                 WMUL, WDIV
WMI      RES     1
WMC      RES     1
WDST     RES     1
MRET     RES     1                 0 : function, 1, 2 : used by ^
MJ       RES     1
MK       RES     1
MQ       RES     1                 quadrant
MSC      RES     1                 0 : sine series, 1 : cosine
MD       RES     1
MNEG     RES     1
MSGN     RES     1
MINV     RES     1
MPASS    RES     1
MNJ      RES     6                 counts of each constant
MPEXP    RES     4                 ^ : the exponent
*
*  buffers, reached through pointers only
VSTK     RES     80
OSTK     RES     24
GSTK     RES     48
FSTK     RES     120
LINE     RES     128
INBUF    RES     128
SSTK     RES     SSIZE
SLIM     EQU     SSTK+SSIZE-STRMAX-3
SVARS    RES     620               26 * 11 + 24 pointers to the strings
VARS     RES     1240              26 * 11 + 24 numbers of 4 bytes
VEND     EQU     $
PROG     RES     1
         END     START
