; _FIX_TEARING: helpers that update part of the battle screen in one V-blank.
; A bank that needs them instantiates `tear_free_helpers <prefix>`.

MACRO tear_free_helpers
; \1SyncRows: hl = any wTileMap address in the first row, b = row count.
; With auto BG transfer off, the rows are copied to the BG map all at once in
; the next V-blank (VBlankCopyBgMap; GBC_VBlank mirrors it), then auto BG
; transfer is turned back on. Takes one frame. Preserves hl, bc, de.
\1SyncRows:
	push hl
	push de
	push bc
	xor a
	ldh [hAutoBGTransferEnabled], a
	ld de, -wTileMap
	add hl, de
	ld c, 0
	ld de, -SCREEN_WIDTH
\1_div:
	add hl, de
	jr nc, \1_gotRow
	inc c
	jr \1_div
\1_gotRow:
	ldh a, [hAutoBGTransferDest]
	ld l, a
	ldh a, [hAutoBGTransferDest + 1]
	ld h, a
	ld de, TILEMAP_WIDTH
	ld a, c
	and a
	jr z, \1_gotDest
\1_dest:
	add hl, de
	dec a
	jr nz, \1_dest
\1_gotDest:
	ld a, l
	ldh [hVBlankCopyBGDest], a
	ld a, h
	ldh [hVBlankCopyBGDest + 1], a
	ld a, b
	ldh [hVBlankCopyBGNumRows], a
	ld hl, wTileMap
	ld de, SCREEN_WIDTH
	ld a, c
	and a
	jr z, \1_gotSrc
\1_src:
	add hl, de
	dec a
	jr nz, \1_src
\1_gotSrc:
	ld a, h
	ldh [hVBlankCopyBGSource + 1], a
	ld a, l
	ldh [hVBlankCopyBGSource], a ; low byte last: it enables the copy
	call DelayFrame
	ld a, 1
	ldh [hAutoBGTransferEnabled], a
	pop bc
	pop de
	pop hl
	ret

; \1WriteWX / \1WriteWY: a = new rWX / rWY; written at the start of the next
; V-blank instead of mid-frame (takes one frame).
\1WriteWY:
	ld c, LOW(rWY)
	jr \1_write
\1WriteWX:
	ld c, LOW(rWX)
\1_write:
	ld b, a
	di
\1_wait:
	ldh a, [rLY]
	cp LY_VBLANK
	jr nz, \1_wait
	ld a, b
	ldh [c], a
	reti
ENDM
