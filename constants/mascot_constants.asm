; The mascot: the starter that follows you (docs/proposals.md §3).
; `make MASCOT=CLEFAIRY` picks another species by its constant name.
IF !DEF(MASCOT)
	DEF MASCOT EQUS "PIKACHU"
ENDC
DEF MASCOT_SPECIES EQU {MASCOT}
DEF MASCOT_DEX     EQU DEX_{MASCOT}
DEF MASCOT_SPRITE  EQU SPRITE_{MASCOT}

; player starter
DEF STARTER EQU MASCOT_SPECIES
