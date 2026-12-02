; Walking into a connected map, the stock game reloads the overworld palettes
; (SET_PAL_OVERWORLD), which stalls the walk for several frames. On a GBC:
; - TRUE_YELLOW: every map has the same palettes, so there's nothing to do.
; - GBC: the tileset doesn't change, so only the roof colors can.
; The Super Game Boy still gets the town palettes.
ConnectionPals:
	ldh a, [hOnCGB]
	and a
	jr z, .send
IF DEF(_GBC)
	farcall GBC_ConnectionPals
	ret c
ELSE
	ret
ENDC
.send
	ld b, SET_PAL_OVERWORLD
	jp RunPaletteCommand
