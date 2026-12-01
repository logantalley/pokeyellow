; GBC=1: per-tile overworld colors (after pokered-gbc).
; Each BG map has an attribute shadow in WRAM bank 2. The V-blank tail mirrors
; whatever the vanilla routines just transferred into the shadows and marks
; those rows dirty; the next V-blank GDMAs dirty rows to VRAM bank 1.

SECTION "GBC VBlank", ROMX, BANK[1]

GBC_VBlank::
; called before the vanilla V-blank transfers; restores the ROM bank
	ldh a, [hOnCGB]
	and a
	jr z, .restoreBank
	ld a, 2
	ldh [rWBK], a
	ld a, [wGBCOn]
	and a
	jr z, .done
	ld a, [wGBCPalDirty]
	and a
	call nz, GBC_WritePals
	ld a, 1
	ldh [rVBK], a
	ld hl, wGBCDirty0
	ld bc, HIGH(vBGMap0) << 8 | HIGH(wGBCMap0)
	call GBC_FlushRows
	ld hl, wGBCDirty1
	ld bc, HIGH(vBGMap1) << 8 | HIGH(wGBCMap1)
	call GBC_FlushRows
	xor a
	ldh [rVBK], a
	ldh a, [hRedrawRowOrColumnMode]
	ld [wGBCRowCol], a
	ldh a, [hVBlankCopyBGSource]
	ld [wGBCCopy], a
	ldh a, [hAutoBGTransferEnabled]
	and a
	jr z, .noAuto
	ldh a, [hAutoBGTransferPortion]
	inc a
.noAuto
	ld [wGBCAuto], a
.done
	ld a, 1
	ldh [rWBK], a
.restoreBank
	ldh a, [hLoadedROMBank]
	jp BankswitchCommon

GBC_VBlankTail::
; mirror this V-blank's transfers into the shadows
	ldh a, [hOnCGB]
	and a
	ret z
	ld a, 2
	ldh [rWBK], a
	ld a, [wGBCOn]
	and a
	jr z, .done
	ld a, [wGBCRowCol]
	and a
	call nz, GBC_TailRowCol
	ld a, [wGBCCopy]
	and a
	call nz, GBC_TailCopy
	ld a, [wGBCAuto]
	and a
	call nz, GBC_TailAuto
	xor a
	ld [wGBCRowCol], a
	ld [wGBCCopy], a
	ld [wGBCAuto], a
	ld a, [wGBCBuildPals]
	and a
	call nz, GBC_BuildPals
.done
	ld a, 1
	ldh [rWBK], a
	ret

GBC_BuildPals:
; wGBCPalBuf = wGBCPals through rBGP
	xor a
	ld [wGBCBuildPals], a
	ld hl, wGBCPals
	ld de, wGBCPalBuf
	ld c, 8
.pal
	ldh a, [rBGP]
	ld b, PAL_COLORS
.color
	push af
	push hl
	and %11
	add a
	add l
	ld l, a
	ld a, [hli]
	ld [de], a
	inc e
	ld a, [hl]
	ld [de], a
	inc e
	pop hl
	pop af
	rrca
	rrca
	dec b
	jr nz, .color
	ld a, l
	add PAL_SIZE
	ld l, a
	dec c
	jr nz, .pal
	ld a, 1
	ld [wGBCPalDirty], a
	ret

GBC_WritePals:
	xor a
	ld [wGBCPalDirty], a
	ld a, BGPI_AUTOINC
	ldh [rBGPI], a
	ld hl, wGBCPalBuf
	ld c, LOW(rBGPD)
	REPT 8 * PAL_SIZE
		ld a, [hli]
		ldh [c], a
	ENDR
	ret

GBC_FlushRows:
; GDMA up to 8 dirty rows; hl = dirty range (count, first row),
; b = HIGH(BG map), c = HIGH(shadow)
	ld a, [hli]
	and a
	ret z
	cp 8 + 1
	jr c, .ok
	ld a, 8
.ok
	ld d, a
	ld a, [hl]
	ld e, a
	add d
	ld [hld], a
	ld a, [hl]
	sub d
	ld [hl], a
	ld a, e ; row -> (row & 7) << 5 | row >> 3
	rrca
	rrca
	rrca
	ld e, a
	and %11
	ld h, a
	ld a, e
	and %11100000
	ld l, a
	ld a, c
	add h
	ldh [rVDMA_SRC_HIGH], a
	ld a, l
	ldh [rVDMA_SRC_LOW], a
	ld a, b
	add h
	ldh [rVDMA_DEST_HIGH], a
	ld a, l
	ldh [rVDMA_DEST_LOW], a
	ld a, d
	add a
	dec a
	ldh [rVDMA_LEN], a
	ret

GBC_TailRowCol:
; a = hRedrawRowOrColumnMode; mirrors RedrawRowOrColumn
	push af
	ldh a, [hRedrawRowOrColumnDest]
	ld l, a
	ldh a, [hRedrawRowOrColumnDest + 1]
	add HIGH(wGBCMap0 - vBGMap0)
	ld h, a
	ld de, wRedrawRowOrColumnSrcTiles
	ld b, HIGH(wGBCTilePals)
	pop af
	push hl
	dec a
	jr nz, .row
.col
	ld a, [de]
	inc de
	ld c, a
	ld a, [bc]
	ld [hli], a
	ld a, [de]
	inc de
	ld c, a
	ld a, [bc]
	ld [hl], a
	ld a, TILEMAP_WIDTH - 1
	add l
	ld l, a
	jr nc, .noCarry
	inc h
.noCarry
	ld a, h
	and HIGH(TILEMAP_AREA - 1)
	or HIGH(wGBCMap0)
	ld h, a
	ld a, e
	cp LOW(wRedrawRowOrColumnSrcTiles + 2 * SCREEN_HEIGHT)
	jr nz, .col
	ld c, SCREEN_HEIGHT
	jr .mark
.row
	push hl
	call .half
	pop hl
	ld a, TILEMAP_WIDTH
	add l
	ld l, a
	call .half
	ld c, 2
.mark
	pop hl
	jp GBC_MarkAddr

.half
	ld a, e
	add SCREEN_WIDTH
	ld [wGBCTmp], a
.loop
	ld a, [de]
	inc de
	ld c, a
	ld a, [bc]
	ld [hl], a
	ld a, l
	inc a
	and %11111
	ld c, a
	ld a, l
	and %11100000
	or c
	ld l, a
	ld a, [wGBCTmp]
	cp e
	jr nz, .loop
	ret

GBC_TailCopy:
; a = hVBlankCopyBGSource low byte; mirrors VBlankCopyBgMap
	ld e, a
	ldh a, [hVBlankCopyBGSource + 1]
	ld d, a
	ldh a, [hVBlankCopyBGDest]
	ld l, a
	ldh a, [hVBlankCopyBGDest + 1]
	ld h, a
	ldh a, [hVBlankCopyBGNumRows]
	ld c, a
	jp GBC_TailRows

GBC_TailAuto:
; a = hAutoBGTransferPortion + 1; mirrors AutoBgMapTransfer
	ld b, a
	ldh a, [hAutoBGTransferDest]
	ld l, a
	ldh a, [hAutoBGTransferDest + 1]
	ld h, a
	ld de, wTileMap
.portion
	dec b
	jr z, .go
	ld a, l
	add 6 * TILEMAP_WIDTH
	ld l, a
	jr nc, .noCarry
	inc h
.noCarry
	ld a, e
	add 6 * SCREEN_WIDTH
	ld e, a
	jr nc, .portion
	inc d
	jr .portion
.go
	ld c, SCREEN_HEIGHT / 3
; fall through

GBC_TailRows:
; de = source tiles, hl = BG map address, c = rows; mirrors TransferBgRows
	ld a, h
	add HIGH(wGBCMap0 - vBGMap0)
	ld h, a
	ld a, c
	ld [wGBCTmp], a
	ld [wGBCTmp + 1], a
	push hl
	ld b, HIGH(wGBCTilePals)
.row
	REPT SCREEN_WIDTH
		ld a, [de]
		inc de
		ld c, a
		ld a, [bc]
		ld [hli], a
	ENDR
	ld a, TILEMAP_WIDTH - SCREEN_WIDTH
	add l
	ld l, a
	jr nc, .noCarry
	inc h
.noCarry
	ld a, [wGBCTmp]
	dec a
	ld [wGBCTmp], a
	jr nz, .row
	pop hl
	ld a, [wGBCTmp + 1]
	ld c, a
; fall through

GBC_MarkAddr:
; mark c rows dirty, starting at shadow address hl
	ld a, l
	rlca
	rlca
	rlca
	and %111
	ld b, a
	ld a, h
	and %11
	add a
	add a
	add a
	or b
	ld b, a
	ld a, h
	and %1000 ; wGBCMap1
	ld hl, wGBCDirty0
	jr z, .map0
	ld hl, wGBCDirty1
.map0
	ld a, b
; fall through

GBC_MarkRows:
; merge rows [a, a + c) (wrapping at 32) into the dirty range at hl
	ld b, a
	add c
	cp TILEMAP_HEIGHT + 1
	jr c, .merge
	sub TILEMAP_HEIGHT
	push af
	ld a, TILEMAP_HEIGHT
	sub b
	ld c, a
	push hl
	call .merge
	pop hl
	pop af
	ld c, a
	ld b, 0
.merge
; b = first row, c = count
	ld a, [hli]
	and a
	jr z, .set
	ld d, [hl]
	dec hl
	ld a, d
	add [hl]
	ld e, a ; current end
	ld a, b
	add c
	cp e
	jr c, .keepEnd
	ld e, a
.keepEnd
	ld a, b
	cp d
	jr nc, .keepFirst
	ld d, a
.keepFirst
	ld a, e
	sub d
	ld [hli], a
	ld [hl], d
	ret
.set
	ld [hl], b
	dec hl
	ld [hl], c
	ret


SECTION "GBC", ROMX

; The stack is in WRAMX, so the main thread maps WRAM bank 2 only with
; interrupts disabled and without touching the stack.

MACRO wram2_on
	di
	ld a, 2
	ldh [rWBK], a
ENDM

MACRO wram2_off
	ld a, 1
	ldh [rWBK], a
	ei
ENDM

GBC_PaletteCommand::
; c = palette command that just ran
	ldh a, [hOnCGB]
	and a
	ret z
	ld a, c
	cp SET_PAL_OVERWORLD
	jr z, GBC_LoadOverworld
	wram2_on
	xor a
	ld [wGBCOn], a
	ld [wGBCPalDirty], a
	wram2_off
	ret

GBC_UpdateBGP::
; carry: the overworld BG palettes will be rebuilt
	wram2_on
	ld a, [wGBCOn]
	ld [wGBCBuildPals], a
	ld b, a
	wram2_off
	ld a, b
	add $ff
	ret

GBC_LoadOverworld:
	wram2_on
	xor a
	ld [wGBCOn], a
	wram2_off
	ld a, [wCurMapTileset]
	push af
; tile palettes
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	add hl, hl
	add hl, hl
	ld d, h
	ld e, l
	add hl, hl
	add hl, de ; * $60
	ld de, MapPaletteAssignments
	add hl, de
	ld de, wGBCTilePals
	ld c, $60
	call GBC_Copy
	ld hl, .text
	ld c, $100 - $60
	call GBC_Fill
; palettes
	pop af
	push af
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	ld bc, MapPaletteSets
	add hl, bc
	ld de, wGBCPals
	ld b, 8
.palLoop
	push bc
	push hl
	ld l, [hl]
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	ld bc, MapPalettes
	add hl, bc
	ld c, PAL_SIZE
	call GBC_Copy
	pop hl
	inc hl
	pop bc
	dec b
	jr nz, .palLoop
; town roofs
	pop af
	and a ; OVERWORLD
	jr z, .roof
	cp PLATEAU
	jr nz, .noRoof
.roof
	ld a, [wCurMap]
	cp ROUTE_6 ; its top 2 rows are in Saffron
	jr nz, .gotRoofMap
	ld a, [wYCoord]
	cp 2
	ld a, ROUTE_6
	jr nc, .gotRoofMap
	ld a, SAFFRON_CITY
.gotRoofMap
	cp ROUTE_25 + 1
	jr nc, .noRoof
	ld l, a
	ld h, 0
	add hl, hl
	ld de, RoofPalettes
	add hl, de
	ld a, [hli]
	ld h, [hl]
	ld l, a
	ld de, wGBCPals + ROOF * PAL_SIZE + COLOR_SIZE
	ld c, 2 * COLOR_SIZE
	call GBC_Copy
.noRoof
	wram2_on
	ld a, 1
	ld [wGBCOn], a
	ld [wGBCBuildPals], a
	wram2_off
	jp GBC_RefreshMap0

.text
	db TEXT

GBC_Fill:
; fill c bytes at de in WRAM bank 2 with [hl]
	ld a, [hl]
	ld b, a
.loop
	wram2_on
	ld a, b
	ld [de], a
	wram2_off
	inc de
	dec c
	jr nz, .loop
	ret

GBC_Copy:
; copy c bytes from hl to de in WRAM bank 2
	ld a, [hli]
	ld b, a
	wram2_on
	ld a, b
	ld [de], a
	wram2_off
	inc de
	dec c
	jr nz, GBC_Copy
	ret

GBC_RefreshMap0:
; rebuild the vBGMap0 shadow from VRAM, 4 tiles per H-blank
	ld hl, vBGMap0
	ld de, wGBCMap0
	ld b, HIGH(wGBCTilePals)
.loop
	di
	ld a, 2
	ldh [rWBK], a
	ldh a, [rLCDC]
	and LCDC_ON
	jr z, .read
.waitBusy
	ldh a, [rSTAT]
	and %10
	jr z, .waitBusy
.waitFree
	ldh a, [rSTAT]
	and %10
	jr nz, .waitFree
.read
	REPT 4
		ld a, [hli]
		ld c, a
		ld a, [bc]
		ld [de], a
		inc de
	ENDR
	ld a, 1
	ldh [rWBK], a
	ei
	ld a, h
	cp HIGH(vBGMap1)
	jr nz, .loop
	wram2_on
	ld a, TILEMAP_HEIGHT
	ld [wGBCDirty0], a
	xor a
	ld [wGBCDirty0 + 1], a
	wram2_off
	ret

INCLUDE "data/gbc/map_palettes.asm"
INCLUDE "data/gbc/map_palette_sets.asm"
INCLUDE "data/gbc/map_palette_assignments.asm"
INCLUDE "data/gbc/roof_palettes.asm"
