# BASIC 2650 - notice (version FE66)

## Lancement
- Chargement : commande `L` de PIPBUG, puis envoi de `basic2650.pip`.
- `LOAD` : régler le terminal (envoi de texte) sur 1 ms après chaque caractère et 100 ms en fin de ligne
  (réglage vérifié sur la machine avec la version 1FC1).
- `G440` : démarrage à froid (programme effacé).
- `G443` : redémarrage (programme conservé). `BYE` revient à PIPBUG.

## Autre machine, PIPBUG d'origine
Tout ce qui dépend de la machine est regroupé en tête de `basic2650.asm`, sous le titre
`MACHINE INTERFACE` : adresses de `CHIN`, `COUT`, du moniteur (`BYE`), début et fin de la RAM,
2651, et la routine `CHKBRK` (Ctrl-C). Sans 2651, deux remplacements de `CHKBRK` sont donnés
en commentaire. Avec le PIPBUG d'origine (bit-bang), rien n'a été essayé sur machine.

## Commandes
`NEW` (`N`), `LIST` (`L`) `[n[-m]]`, `RUN` (`R`), `SAVE`, `LOAD`, `BYE`.
Ctrl-C arrête un programme, un listing ou un `INPUT`.

## Langage
- Instructions : `LET PRINT PR ? INPUT IF THEN GOTO GOSUB RETURN FOR TO STEP NEXT`
  `REM END STOP DIM READ DATA RESTORE ON DEF` ; `:` entre instructions.
- Opérateurs : `+ - * / ^` (`-2^2` = -4),
  `= <> < > <= >=`, `NOT AND OR`, avec des parenthèses à volonté.
- Comparaisons et `NOT AND OR` donnent -1 (vrai) ou 0 (faux), et s'utilisent partout
  (`A=(X>0)*5`). Ce sont des opérations logiques, pas bit à bit.
- `ON X GOTO 100,200` et `ON X GOSUB 100,200` ; hors limites : instruction suivante.
- `INPUT A,B` : valeurs séparées par des virgules ; une chaîne seule prend toute la ligne.
- `PRINT` : le `;` entre deux éléments est facultatif ; un nombre est suivi d'une espace.
- Fonctions : `ABS INT ROUND SGN SQR SIN COS TAN ATN LOG EXP RND TAB FRE`
  `LEN ASC VAL CHR$ STR$ LEFT$ RIGHT$ MID$`
- `SIN COS TAN ATN` travaillent en radians (`PI` : `4*ATN(1)`). `LOG` est le logarithme
  népérien (`LOG(X)/LOG(10)` pour le décimal). `SIN COS TAN` : argument inférieur à 1E6.
- `^` avec un exposant entier : multiplications successives (jusqu'à 3 chiffres) ; avec un
  exposant non entier : `EXP(B*LOG(A))`, `A` doit être positif.
- `DEF FNA(X)=X*X+1` : `FNA` à `FNZ`, un argument numérique, 4 appels imbriqués au plus.
  `DEF` ne s'utilise que dans un programme.
- Nombres : virgule flottante, 6 chiffres. Variables `A` à `Z` et `A0` à `Z9`.
- Noms longs : comme chez Microsoft, seuls les 2 premiers caractères comptent
  (`TOTAL` et `TOTO` sont la même variable), 24 noms longs au maximum. Un nom ne doit
  pas contenir un mot-clé (`SCORE` contient `OR`, `WORD` aussi).
- Chaînes : `A$` à `Z$` et `A0$` à `Z9$` (et noms longs), 127 caractères.
- Lignes de 127 caractères au maximum.
- Tableaux : 26 noms différents au maximum.
- Modifier une ligne du programme efface les chaînes, les tableaux et les `DEF`
  (les variables numériques restent).
- `INT` tronque (`INT(-8.54)` = -8), `ROUND` arrondit au plus proche.
- `DATA` doit être la première instruction de sa ligne.
- `FRE(0)` : octets libres (les chaînes sont d'abord compactées) ; 13174 au démarrage.

## Économiser la mémoire
Les mots-clés ne prennent qu'un octet, mais **les espaces que tu tapes sont conservés**,
un octet chacun.
- Ne mettre que les espaces nécessaires à la lecture : `10FORI=1TO10:?I;:NEXT` est accepté
  (le numéro de ligne n'occupe que 2 octets quelle que soit l'écriture).
- Regrouper les instructions avec `:` (chaque ligne coûte 4 octets).
- Réduire les `REM`.

## Carte mémoire
| Adresses (hexa) | Contenu |
|---|---|
| 0000 - 03FF | PIPBUG (ROM) |
| 0400 - 043F | RAM de PIPBUG |
| 0440 - 1D7D | interpréteur, 1re partie |
| 1D7E - 1E42 | variables de l'interpréteur |
| 1E43 - 1FFF | libre (445 octets) |
| 2000 - 3BC7 | interpréteur, 2e partie (mots-clés, fonctions mathématiques) |
| 3BC8 - 3F34 | variables de la 2e partie, tableaux et fonctions |
| 3F35 - 4144 | piles et tampons de ligne |
| 4145 - 4444 | pile des chaînes temporaires (768 octets) |
| 4445 - 46B0 | pointeurs des variables chaînes |
| 46B1 - 4B88 | variables numériques |
| 4B89 - 7EFF | programme, puis chaînes (montent) ; tableaux (descendent) |
| 7F00 - 7FEF | non utilisé par le BASIC |
| 7FF0 - 7FFF | entrées/sorties (2651 en 7FFC) |
