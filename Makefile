

BINS = ~/bin/as2650 ~/bin/dis2650 ~/bin/s19bin basic2650.pip

.PHONY: all clean distclean
.DELETE_ON_ERROR:

all: $(BINS)

~/bin/as2650: as2650.c
	cc -o ~/bin/as2650 as2650.c

~/bin/dis2650: dis2650.c
	cc -o ~/bin/dis2650 dis2650.c

~/bin/s19bin: s19bin.c
	cc -o ~/bin/s19bin s19bin.c

basic2650.pip: basic2650/basic2650.asm
	as2650 -x -p basic2650.pip basic2650/basic2650.asm

clean:
	rm -f *.o *.lst 

distclean: clean
	rm -f $(BINS)

