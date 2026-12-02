; wRandomizerOptions (RANDOMIZER=1 builds)
DEF RANDO_WILD_MASK EQU %11
	const_def
	const RANDO_WILD_OFF    ; 0
	const RANDO_WILD_SAME   ; 1: one replacement per species, whole game
	const RANDO_WILD_RANDOM ; 2: any species, per area and slot
DEF NUM_RANDO_WILD EQU const_value
DEF B_RANDO_TRAINERS    EQU 2
DEF B_RANDO_ITEMS       EQU 3
DEF B_RANDO_LEGENDARIES EQU 4

; RandomizerMenu rows
	const_def
	const RANDO_ROW_WILD
	const RANDO_ROW_TRAINERS
	const RANDO_ROW_ITEMS
	const RANDO_ROW_LEGENDARIES
	const RANDO_ROW_SEED
	const RANDO_ROW_START
DEF NUM_RANDO_ROWS EQU const_value

; RandoHash categories
	const_def 1
	const RANDO_HASH_WILD
	const RANDO_HASH_TRAINER
	const RANDO_HASH_ITEM
