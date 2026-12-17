# BASIC 2650 - user manual (version FE66)

## Getting started
- Loading: PIPBUG `L` command, then send `basic2650.pip`.
- At start the interpreter prints a checksum of its code (`FE66`): another value means
  a bad load.
- `LOAD`: set the terminal (text sending) to 1 ms after each character and 100 ms at the end
  of each line (setting checked on the hardware with an earlier version).
- `G440`: cold start (program erased).
- `G443`: warm start (program kept). `BYE` returns to PIPBUG.

## Other machines, original PIPBUG
Everything which depends on the machine is gathered at the top of `basic2650.asm`, under
`MACHINE INTERFACE`: addresses of `CHIN`, `COUT` and the monitor (`BYE`), start and end of
RAM, the 2651, and the `CHKBRK` routine (Ctrl-C). Without a 2651, two replacements for
`CHKBRK` are given as comments. The original bit-banged PIPBUG has not been tried on
hardware.

## Commands
`NEW` (`N`), `LIST` (`L`) `[n[-m]]`, `RUN` (`R`), `SAVE`, `LOAD`, `BYE`.
Ctrl-C stops a program, a listing or an `INPUT`.

## Language
- Statements: `LET PRINT PR ? INPUT IF THEN GOTO GOSUB RETURN FOR TO STEP NEXT`
  `REM END STOP DIM READ DATA RESTORE ON DEF`; `:` between statements.
- Operators: `+ - * / ^` (`-2^2` = -4), `= <> < > <= >=`, `NOT AND OR`, with parentheses.
- Comparisons and `NOT AND OR` give -1 (true) or 0 (false) and can be used anywhere
  (`A=(X>0)*5`). They are logical operations, not bit by bit.
- `ON X GOTO 100,200` and `ON X GOSUB 100,200`; out of range: next statement.
- `INPUT A,B`: values separated by commas; a single string takes the whole line.
- `PRINT`: the `;` between two items is optional; a number is followed by a space.
- Functions: `ABS INT ROUND SGN SQR SIN COS TAN ATN LOG EXP RND TAB FRE`
  `LEN ASC VAL CHR$ STR$ LEFT$ RIGHT$ MID$`
- `SIN COS TAN ATN` use radians (`PI` is `4*ATN(1)`). `LOG` is the natural logarithm
  (`LOG(X)/LOG(10)` for base 10). `SIN COS TAN`: argument below 1E6.
- `^` with an integer exponent: repeated multiplication (up to 3 digits); with a non
  integer exponent: `EXP(B*LOG(A))`, `A` must be positive.
- `DEF FNA(X)=X*X+1`: `FNA` to `FNZ`, one numeric argument, at most 4 nested calls.
  `DEF` can only be used in a program.
- Numbers: floating point, 6 digits. Variables `A` to `Z` and `A0` to `Z9`.
- Long names: as in Microsoft BASIC only the first 2 characters count (`TOTAL` and `TOTO`
  are the same variable), 24 long names at most. A name must not contain a keyword
  (`SCORE` contains `OR`, so does `WORD`).
- Strings: `A$` to `Z$`, `A0$` to `Z9$` and long names, 127 characters.
- Lines of 127 characters at most.
- Arrays: at most 26 different names.
- Editing a program line clears the strings, the arrays and the `DEF`s
  (numeric variables are kept).
- `INT` truncates (`INT(-8.54)` = -8, unlike Microsoft BASIC which gives -9),
  `ROUND` rounds to the nearest integer.
- `DATA` must be the first statement of its line.
- `FRE(0)`: free bytes (strings are packed first); 13174 at start.

## Saving memory
Keywords take one byte only, but **the spaces you type are kept**, one byte each.
- Only type the spaces needed to read the program: `10FORI=1TO10:?I;:NEXT` is accepted
  (a line number takes 2 bytes however it is written).
- Group statements with `:` (each line costs 4 bytes).
- Use fewer `REM`s.

## Memory map
| Addresses (hex) | Contents |
|---|---|
| 0000 - 03FF | PIPBUG (ROM) |
| 0400 - 043F | PIPBUG RAM |
| 0440 - 1D7D | interpreter, first part |
| 1D7E - 1E42 | interpreter variables |
| 1E43 - 1FFF | free (445 bytes) |
| 2000 - 3BC7 | interpreter, second part (keywords, math functions) |
| 3BC8 - 3F34 | variables of the second part, arrays and functions |
| 3F35 - 4144 | stacks and line buffers |
| 4145 - 4444 | temporary string stack (768 bytes) |
| 4445 - 46B0 | string variable pointers |
| 46B1 - 4B88 | numeric variables |
| 4B89 - 7EFF | program, then strings (growing up); arrays (growing down) |
| 7F00 - 7FEF | not used by the BASIC |
| 7FF0 - 7FFF | input/output (2651 at 7FFC) |
