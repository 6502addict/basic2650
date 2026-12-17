# BASIC 2650

A floating point BASIC interpreter for the Signetics 2650, running on top of PIPBUG.
It is an original interpreter, written from scratch in 2650 assembly language. It takes its
inspiration from MicroWorld BASIC, but no code was disassembled or copied.

## Features
- 6 digit BCD floating point, with `SIN COS TAN ATN LOG EXP SQR`
- Strings (127 characters), string and numeric arrays of 1 or 2 dimensions
- `FOR`, `GOSUB`, `ON..GOTO`, `READ/DATA`, `DEF FN`
- Keywords stored as one byte tokens
- `SAVE` / `LOAD` as plain text through the serial line

Most of the classic "BASIC Computer Games" load and start. They are not included here.

## Requirements
- A 2650 with PIPBUG and RAM up to `7EFF`
- A serial terminal
- The `as2650` assembler (not included) to build from the source

It runs on a 2650 implemented in an FPGA (Tang Nano 9K, 32K) with a PIPBUG using a 2651
UART. It has not been tried with the original bit-banged PIPBUG, nor on a real 2650.

## Quick start
1. In PIPBUG type `L` and send `basic2650.pip`.
2. Type `G440`.

```
10 FOR I=1 TO 5
20 PRINT I;SQR(I)
30 NEXT I
RUN
```

## Build
```
as2650 -x -p basic2650.pip basic2650.asm
```

To adapt it to another machine, edit the `MACHINE INTERFACE` page at the top of
`basic2650.asm`.

## Files
| File | Contents |
|---|---|
| `basic2650.asm` | source |
| `basic2650.pip` | ready to load with the PIPBUG `L` command |
| `basic2650-en.md` | user manual (English) |
| `basic2650-fr.md` | user manual (French) |
| `LICENSE` | the Unlicense |

## Ressouces
most of the programs from this web site: http://vintage-basic.net/games.html works
superstartek.bas is too big to fit the memory.

## License
Public domain, see `LICENSE` ([the Unlicense](https://unlicense.org/)): free for all.
PIPBUG and `as2650` are not part of this project and not covered by this license.
