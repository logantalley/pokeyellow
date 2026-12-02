HighCriticalMoves:
	db KARATE_CHOP
	db RAZOR_LEAF
	db CRABHAMMER
	db SLASH
IF DEF(_KEP)
	INCLUDE "data/kep/critical_hit_moves.asm"
ENDC
	db -1 ; end
