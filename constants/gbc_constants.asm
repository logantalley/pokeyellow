; GBC=1 colorization (palette data from pokered-gbc)

DEF GBC_WHITE EQU $7fff ; RGB 31,31,31

; WRAM bank 2
DEF wGBCTilePals  EQU $d000 ; 256: BG palette per tile ID
DEF wGBCPals      EQU $d100 ; 8 BG palettes, undarkened
DEF wGBCPalBuf    EQU $d140 ; 8 BG palettes for the next V-blank
DEF wGBCOn        EQU $d180 ; nonzero: overworld tile colors
DEF wGBCPalDirty  EQU $d181 ; nonzero: write wGBCPalBuf next V-blank
DEF wGBCRowCol    EQU $d182 ; hRedrawRowOrColumnMode seen this V-blank
DEF wGBCCopy      EQU $d183 ; hVBlankCopyBGSource seen this V-blank
DEF wGBCAuto      EQU $d184 ; hAutoBGTransferPortion seen this V-blank, +1
DEF wGBCObjDirty  EQU $d185 ; nonzero: write wGBCObjBuf next V-blank
DEF wGBCDirty0    EQU $d188 ; vBGMap0 rows needing attrs: count, first
DEF wGBCDirty1    EQU $d18a ; vBGMap1 rows needing attrs: count, first
DEF wGBCTmp       EQU $d18c ; 2
DEF wGBCPre       EQU $d187 ; transfers GBC_PreVBlank already mirrored: bit 0 row/col, 1 copy, 2 auto; bit 3: it ran
DEF wGBCBudget    EQU $d190 ; rows left to GDMA this V-blank
DEF wGBCHeld      EQU $d191 ; V-blanks in a row whose auto BG transfer was held back
DEF wGBCHeldAuto  EQU $d192 ; nonzero: re-enable the auto BG transfer in the tail
DEF wGBCBuildPals EQU $d18e ; nonzero: rebuild wGBCPalBuf next V-blank
DEF wGBCBuildObj  EQU $d18f ; nonzero: rebuild wGBCObjBuf next V-blank
DEF wGBCObjBuf    EQU $d1c0 ; 8 OBJ palettes for the next V-blank
DEF wGBCAnim      EQU $d186 ; nonzero: battle animation OBJ colors
DEF wGBCAnimMap   EQU $d200 ; 256: battle animation OBJ palette per tile
DEF wGBCAnimPals  EQU $d300 ; 8 battle animation OBJ palettes
DEF wGBCMap0      EQU $d400 ; 32x32 vBGMap0 attrs
DEF wGBCMap1      EQU $d800 ; 32x32 vBGMap1 attrs
; $dc00-$dfff: the stack's range, left free
ASSERT HIGH(wGBCMap0) & %1000 == 0 && HIGH(wGBCMap1) & %1000

	const_def
	const INTRO_GRAY        ; 00: used only when booting up the game
	const OUTDOOR_GRAY      ; 01
	const OUTDOOR_RED       ; 02
	const OUTDOOR_GREEN     ; 03
	const OUTDOOR_BLUE      ; 04
	const OUTDOOR_YELLOW    ; 05
	const OUTDOOR_BROWN     ; 06
	const OUTDOOR_ROOF      ; 07
	const CRYS_TEXTBOX      ; 08
	const INDOOR_GRAY       ; 09
	const INDOOR_RED        ; 0A
	const INDOOR_GREEN      ; 0B
	const INDOOR_BLUE       ; 0C
	const INDOOR_YELLOW     ; 0D
	const INDOOR_BROWN      ; 0E
	const INDOOR_LIGHT_BLUE ; 0F
	const MAP_PALETTE_10    ; 10
	const MAP_PALETTE_11    ; 11
	const MAP_PALETTE_12    ; 12
	const MAP_PALETTE_13    ; 13
	const MAP_PALETTE_14    ; 14
	const MAP_PALETTE_15    ; 15
	const MAP_PALETTE_16    ; 16
	const CAVE_GRAY         ; 17
	const CAVE_RED          ; 18
	const CAVE_GREEN        ; 19
	const CAVE_BLUE         ; 1A
	const CAVE_YELLOW       ; 1B
	const CAVE_BROWN        ; 1C
	const CAVE_LIGHT_BLUE   ; 1D
	const BENCH_GUY_PAL     ; 1E
	const PC_POKEBALL_PAL   ; 1F: doubles as textbox palette for some areas
	const FOREST_ROCKS      ; 20
	const FOREST_TREES      ; 21
	const ALT_TEXTBOX_PAL   ; 22: used in areas with skeleton pokemon

	; These are unused
	const MAP_PALETTE_23    ; 23
	const MAP_PALETTE_24    ; 24
	const MAP_PALETTE_25    ; 25
	const MAP_PALETTE_26    ; 26
	const MAP_PALETTE_27    ; 27
	const MAP_PALETTE_28    ; 28
	const MAP_PALETTE_29    ; 29
	const MAP_PALETTE_2A    ; 2A
	const MAP_PALETTE_2B    ; 2B
	const MAP_PALETTE_2C    ; 2C
	const MAP_PALETTE_2D    ; 2D
	const MAP_PALETTE_2E    ; 2E
	const MAP_PALETTE_2F    ; 2F
	const MAP_PALETTE_30    ; 30
	const MAP_PALETTE_31    ; 31
	const MAP_PALETTE_32    ; 32
	const MAP_PALETTE_33    ; 33
	const MAP_PALETTE_34    ; 34
	const MAP_PALETTE_35    ; 35
	const MAP_PALETTE_36    ; 36
	const MAP_PALETTE_37    ; 37
	const MAP_PALETTE_38    ; 38
	const MAP_PALETTE_39    ; 39
	const MAP_PALETTE_3A    ; 3A
	const MAP_PALETTE_3B    ; 3B
	const MAP_PALETTE_3C    ; 3C
	const MAP_PALETTE_3D    ; 3D
	const MAP_PALETTE_3E    ; 3E
	const MAP_PALETTE_3F    ; 3F

; OBJ palettes (GBC_ObjPals)
	const_def
	const OBJ_RED
	const OBJ_BLUE
	const OBJ_GREEN
	const OBJ_BROWN
	const OBJ_YELLOW
	const OBJ_PURPLE
	const OBJ_PINK
	const OBJ_GRAY

DEF OVERWORLD_OBP0 EQU %11010000

; battle animation OBJ palettes (GBC_AttackPals)
	const_def
	const ATK_GRAY
	const ATK_BLUE
	const ATK_RED
	const ATK_BROWN
	const ATK_YELLOW
	const ATK_GREEN
	const ATK_ICE
	const ATK_PURPLE
	const ATK_BY_TYPE ; wGBCAnimMap: color by move type
	const ATK_KEEP    ; wGBCAnimMap: leave as is

; tile palette slots, named as in pokecrystal
	const_def
	const GRAY      ; 00
	const RED       ; 01
	const GREEN     ; 02
	const BLUE      ; 03
	const YELLOW    ; 04
	const BROWN     ; 05
	const ROOF      ; 06
	const TEXT      ; 07
