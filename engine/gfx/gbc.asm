; GBC=1: per-tile overworld colors (after pokered-gbc).
; Each BG map has an attribute shadow in WRAM bank 2. The V-blank tail mirrors
; whatever the vanilla routines just transferred into the shadows and marks
; those rows dirty; the next V-blank GDMAs dirty rows to VRAM bank 1.

SECTION "GBC VBlank", ROMX, BANK[1]

GBC_VBlank::
; called before the vanilla V-blank transfers: holds and records them (its
; VRAM writes wait for GBC_VBlankWrites, after them); restores the ROM bank
	ldh a, [hOnCGB]
	and a
	jp z, .restoreBank
	ld a, 2
	ldh [rWBK], a
	ld a, [wGBCOn]
	and a
	jp z, .done
; an auto BG transfer queued while the main thread was busy (no DelayFrame,
; so no GBC_PreVBlank) would show its tiles a frame before their attributes:
; hold it back a V-blank (at most two in a row); the tail re-enables it
	ld hl, wGBCHeld
	ldh a, [hAutoBGTransferEnabled]
	and a
	jr z, .noHold
	ld a, [wGBCPre]
	and %1100 ; auto mirrored, or GBC_PreVBlank ran
	jr nz, .noHold
	ld a, [hl]
	cp 2
	jr nc, .noHold
	inc [hl]
	xor a
	ldh [hAutoBGTransferEnabled], a
	inc a
	ld [wGBCHeldAuto], a
	jr .hold
.noHold
	ld [hl], 0
.hold
; palettes and attribute rows go first, so they're out with the tiles. But
; when the vanilla routines send something that can't be resent if cut short,
; they make room: with tile graphics (VBlankCopy), all of it waits for the
; tail, with the time left; with a row or column to redraw, only the
; attribute rows go first (GDMA, cheap), and the palettes wait.
; (BG map copies can be resent: menus send one every frame.)
	ldh a, [hVBlankCopySize]
	ld b, a
	ldh a, [hVBlankCopyDoubleSize]
	or b
	jr nz, .record
	ldh a, [hRedrawRowOrColumnMode]
	and a
	jr z, .all
	call GBC_VBlankRows
	jr .record
.all
	call GBC_VBlankWrites
.record
; note what the vanilla routines transfer this V-blank, unless already mirrored
	ld hl, wGBCPre
	ld b, [hl]
	ld [hl], 0
	ldh a, [hRedrawRowOrColumnMode]
	bit 0, b
	jr z, .gotRowCol
	xor a
.gotRowCol
	ld [wGBCRowCol], a
	ldh a, [hVBlankCopyBGSource]
	bit 1, b
	jr z, .gotCopy
	xor a
.gotCopy
	ld [wGBCCopy], a
	ldh a, [hAutoBGTransferEnabled]
	and a
	jr z, .gotAuto
	bit 2, b
	ld a, 0
	jr nz, .gotAuto
	ldh a, [hAutoBGTransferPortion]
	inc a
.gotAuto
	ld [wGBCAuto], a
.done
	ld a, 1
	ldh [rWBK], a
.restoreBank
	ldh a, [hLoadedROMBank]
	jp BankswitchCommon

GBC_VBlankWrites:
; palettes (or OBJ palettes), then attribute rows, with the V-blank time
; left; what doesn't fit waits for the next call
	ldh a, [rLY]
	cp LY_VBLANK
	ret c ; late, or past the end
	cp LY_VBLANK + 7 ; a palette set takes ~2.5 lines
	jr nc, GBC_VBlankRows
	ld a, [wGBCPalDirty]
	and a
	jr z, .noPals
	call GBC_WritePals
	jr GBC_VBlankRows
.noPals
	ld a, [wGBCObjDirty]
	and a
	call nz, GBC_WriteObjPals
	; fallthrough
GBC_VBlankRows:
	ldh a, [rLY]
	cp LY_VBLANK + 9
	ret nc
	ld a, 18 ; GDMA: ~16 M-cycles a row
	ld [wGBCBudget], a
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
	ret

GBC_VBlankTail::
; mirror this V-blank's transfers into the shadows
	ldh a, [hOnCGB]
	and a
	ret z
	ld a, 2
	ldh [rWBK], a
	ld a, [wGBCHeldAuto]
	and a
	jr z, .notHeld
	xor a
	ld [wGBCHeldAuto], a
	inc a
	ldh [hAutoBGTransferEnabled], a
.notHeld
	ld a, [wGBCOn]
	and a
	jr z, .done
	call GBC_VBlankWrites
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
	ld a, [wGBCBuildObj]
	and a
	call nz, GBC_BuildObjPals
.done
	ld a, 1
	ldh [rWBK], a
	ret

GBC_BuildPals::
; wGBCPalBuf = wGBCPals through rBGP; rBGP = 0 is white, as on a DMG (map
; palettes' color 0 isn't white, so fades to white would show the map)
	xor a
	ld [wGBCBuildPals], a
	ld de, wGBCPalBuf
	ldh a, [rBGP]
	and a
	jr nz, .colors
	ld c, 8 * PAL_COLORS
.white
	ld a, LOW(GBC_WHITE)
	ld [de], a
	inc e
	ld a, HIGH(GBC_WHITE)
	ld [de], a
	inc e
	dec c
	jr nz, .white
	jr .dirty
.colors
	ld hl, wGBCPals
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
.dirty
	ld a, 1
	ld [wGBCPalDirty], a
	ret

GBC_PreVBlank::
; from DelayFrame: mirror the transfers queued for this V-blank now, so their
; attributes go out with the tiles. Each runs only if it ends before V-blank
; (~9 M-cycles a tile, 114 a line); later ones are left to the tail
	ldh a, [hOnCGB]
	and a
	ret z
	ldh a, [rLCDC]
	and LCDC_ON
	ret z
	di ; the stack is consistent while bank 2 is mapped
	ld a, 2
	ldh [rWBK], a
	ld a, [wGBCOn]
	and a
	jr z, .done
	ld hl, wGBCPre
	set 3, [hl]
	ldh a, [hRedrawRowOrColumnMode]
	and a
	jr z, .noRowCol
	ld b, a
	ldh a, [rLY]
	cp LY_VBLANK - 8 ; up to 2 * 18 tiles
	jr nc, .noRowCol
	ld a, b
	call GBC_TailRowCol
	ld hl, wGBCPre
	set 0, [hl]
.noRowCol
	ldh a, [hVBlankCopyBGSource]
	and a
	jr z, .noCopy
	ld b, a
	; 20 tiles (~2 lines) a row
	ldh a, [hVBlankCopyBGNumRows]
	add a
	add 4
	ld c, a
	ldh a, [rLY]
	add c
	cp LY_VBLANK
	jr nc, .noCopy
	ld a, b
	call GBC_TailCopy
	ld hl, wGBCPre
	set 1, [hl]
.noCopy
	ldh a, [hAutoBGTransferEnabled]
	and a
	jr z, .done
	ldh a, [rLY]
	cp LY_VBLANK - 16 ; 6 rows
	jr nc, .done
	ldh a, [hAutoBGTransferPortion]
	inc a
	call GBC_TailAuto
	ld hl, wGBCPre
	set 2, [hl]
.done
	ld a, 1
	ldh [rWBK], a
	reti ; ei

GBC_WritePals:
	xor a
	ld [wGBCPalDirty], a
	ld a, BGPI_AUTOINC
	ldh [rBGPI], a
	ld hl, wGBCPalBuf
	ld c, LOW(rBGPD)
	jr GBC_WritePalData

GBC_WriteObjPals:
	xor a
	ld [wGBCObjDirty], a
	ld a, OBPI_AUTOINC
	ldh [rOBPI], a
	ld hl, wGBCObjBuf
	ld c, LOW(rOBPD)
GBC_WritePalData:
	REPT 8 * PAL_SIZE
		ld a, [hli]
		ldh [c], a
	ENDR
	ret

GBC_BuildObjPals:
; wGBCObjBuf = GBC_ObjPals; a shade other than the overworld's usual
; rOBP0 shade (during fades) uses that shade's color instead
	xor a
	ld [wGBCBuildObj], a
	ld hl, GBC_ObjPals
	ld de, wGBCObjBuf
	ld c, 8
.pal
	ldh a, [rOBP0]
	ld b, a
	FOR i, PAL_COLORS
		ld a, b
		and %11
		cp (OVERWORLD_OBP0 >> (2 * i)) & %11
		jr nz, .shade{d:i}
		ld a, i
.shade{d:i}
		push hl
		add a
		add l
		ld l, a
		jr nc, .noCarry{d:i}
		inc h
.noCarry{d:i}
		ld a, [hli]
		ld [de], a
		inc e
		ld a, [hl]
		ld [de], a
		inc e
		pop hl
		srl b
		srl b
	ENDR
	ld a, l
	add PAL_SIZE
	ld l, a
	jr nc, .next
	inc h
.next
	dec c
	jr nz, .pal
	ld a, 1
	ld [wGBCObjDirty], a
	ret

GBC_SpritePal::
; a |= OBJ palette for the sprite at hSpriteOffset2; preserves de, hl
	push hl
	ld l, a
	ldh a, [hSpriteOffset2]
	cp PIKACHU_SPRITE_INDEX << 4 ; following Pikachu has its own graphics
	jr z, .pikachu
	ld c, a
	ld b, HIGH(wSpriteStateData1)
	ld a, [bc] ; [x#SPRITESTATEDATA1_PICTUREID]
	ld c, a
	ld b, 0
	ld a, l
	ld hl, GBC_SpritePals - 1
	add hl, bc
	or [hl]
	pop hl
	ret

.pikachu
	ld a, l
	or OBJ_YELLOW
	pop hl
	ret

GBC_ObjPals:
; after pokecrystal's NPC palettes
	RGB 31,31,31, 31,19,10, 31,07,01, 00,00,00 ; red
	RGB 31,31,31, 31,19,10, 10,09,31, 00,00,00 ; blue
	RGB 31,31,31, 31,19,10, 07,23,03, 00,00,00 ; green
	RGB 31,31,31, 31,19,10, 15,10,03, 00,00,00 ; brown
	RGB 31,31,31, 31,26,02, 26,10,04, 00,00,00 ; yellow
	RGB 31,31,31, 31,19,10, 20,06,28, 00,00,00 ; purple
	RGB 31,31,31, 31,19,10, 31,12,20, 00,00,00 ; pink
	RGB 31,31,31, 31,19,10, 13,13,13, 00,00,00 ; gray

GBC_SpritePals:
	table_width 1
	db OBJ_RED    ; SPRITE_RED
	db OBJ_BLUE   ; SPRITE_BLUE
	db OBJ_BROWN  ; SPRITE_OAK
	db OBJ_BLUE   ; SPRITE_YOUNGSTER
	db OBJ_RED    ; SPRITE_MONSTER
	db OBJ_PINK   ; SPRITE_COOLTRAINER_F
	db OBJ_GREEN  ; SPRITE_COOLTRAINER_M
	db OBJ_PINK   ; SPRITE_LITTLE_GIRL
	db OBJ_RED    ; SPRITE_BIRD
	db OBJ_BROWN  ; SPRITE_MIDDLE_AGED_MAN
	db OBJ_BROWN  ; SPRITE_GAMBLER
	db OBJ_BLUE   ; SPRITE_SUPER_NERD
	db OBJ_PINK   ; SPRITE_GIRL
	db OBJ_BROWN  ; SPRITE_HIKER
	db OBJ_PURPLE ; SPRITE_BEAUTY
	db OBJ_BLUE   ; SPRITE_GENTLEMAN
	db OBJ_GREEN  ; SPRITE_DAISY
	db OBJ_BROWN  ; SPRITE_BIKER
	db OBJ_BLUE   ; SPRITE_SAILOR
	db OBJ_GRAY   ; SPRITE_COOK
	db OBJ_GREEN  ; SPRITE_BIKE_SHOP_CLERK
	db OBJ_BROWN  ; SPRITE_MR_FUJI
	db OBJ_BROWN  ; SPRITE_GIOVANNI
	db OBJ_GRAY   ; SPRITE_ROCKET
	db OBJ_PURPLE ; SPRITE_CHANNELER
	db OBJ_GRAY   ; SPRITE_WAITER
	db OBJ_PINK   ; SPRITE_SILPH_WORKER_F
	db OBJ_RED    ; SPRITE_MIDDLE_AGED_WOMAN
	db OBJ_BROWN  ; SPRITE_BRUNETTE_GIRL
	db OBJ_RED    ; SPRITE_LANCE
	db OBJ_RED    ; SPRITE_UNUSED_RED_1
	db OBJ_GRAY   ; SPRITE_SCIENTIST
	db OBJ_RED    ; SPRITE_ROCKER
	db OBJ_BLUE   ; SPRITE_SWIMMER
	db OBJ_GREEN  ; SPRITE_SAFARI_ZONE_WORKER
	db OBJ_BLUE   ; SPRITE_GYM_GUIDE
	db OBJ_BROWN  ; SPRITE_GRAMPS
	db OBJ_BLUE   ; SPRITE_CLERK
	db OBJ_GREEN  ; SPRITE_FISHING_GURU
	db OBJ_PURPLE ; SPRITE_GRANNY
	db OBJ_PINK   ; SPRITE_NURSE
	db OBJ_PINK   ; SPRITE_LINK_RECEPTIONIST
	db OBJ_BROWN  ; SPRITE_SILPH_PRESIDENT
	db OBJ_GRAY   ; SPRITE_SILPH_WORKER_M
	db OBJ_BROWN  ; SPRITE_WARDEN
	db OBJ_BLUE   ; SPRITE_CAPTAIN
	db OBJ_GREEN  ; SPRITE_FISHER
	db OBJ_PURPLE ; SPRITE_KOGA
	db OBJ_BLUE   ; SPRITE_GUARD
	db OBJ_RED    ; SPRITE_UNUSED_RED_2
	db OBJ_RED    ; SPRITE_MOM
	db OBJ_BROWN  ; SPRITE_BALDING_GUY
	db OBJ_BLUE   ; SPRITE_LITTLE_BOY
	db OBJ_RED    ; SPRITE_UNUSED_RED_3
	db OBJ_GREEN  ; SPRITE_GAMEBOY_KID
	db OBJ_PINK   ; SPRITE_FAIRY
	db OBJ_PURPLE ; SPRITE_AGATHA
	db OBJ_BROWN  ; SPRITE_BRUNO
	db OBJ_RED    ; SPRITE_LORELEI
	db OBJ_BLUE   ; SPRITE_SEEL
	db OBJ_YELLOW ; SPRITE_PIKACHU
	db OBJ_BLUE   ; SPRITE_OFFICER_JENNY
	db OBJ_YELLOW ; SPRITE_SANDSHREW
	db OBJ_GREEN  ; SPRITE_ODDISH
	db OBJ_GREEN  ; SPRITE_BULBASAUR
	db OBJ_PINK   ; SPRITE_JIGGLYPUFF
	db OBJ_PINK   ; SPRITE_CLEFAIRY
	db OBJ_PINK   ; SPRITE_CHANSEY
	db OBJ_RED    ; SPRITE_JESSIE
	db OBJ_BLUE   ; SPRITE_JAMES
	db OBJ_RED    ; SPRITE_POKE_BALL
	db OBJ_BROWN  ; SPRITE_FOSSIL
	db OBJ_BROWN  ; SPRITE_BOULDER
	db OBJ_BROWN  ; SPRITE_PAPER
	db OBJ_RED    ; SPRITE_POKEDEX
	db OBJ_BROWN  ; SPRITE_CLIPBOARD
	db OBJ_BLUE   ; SPRITE_SNORLAX
	db OBJ_BROWN  ; SPRITE_UNUSED_OLD_AMBER
	db OBJ_BROWN  ; SPRITE_OLD_AMBER
	db OBJ_BROWN  ; SPRITE_UNUSED_GAMBLER_ASLEEP_1
	db OBJ_BROWN  ; SPRITE_UNUSED_GAMBLER_ASLEEP_2
	db OBJ_BROWN  ; SPRITE_GAMBLER_ASLEEP
	assert_table_length NUM_SPRITES

GBC_FlushRows:
; GDMA up to wGBCBudget dirty rows; hl = dirty range (count, first row),
; b = HIGH(BG map), c = HIGH(shadow)
	ld a, [wGBCBudget]
	and a
	ret z
	ld d, a
	ld a, [hli]
	and a
	ret z
	cp d
	jr c, .ok
	ld a, d
.ok
	ld d, a
	ld a, [wGBCBudget]
	sub d
	ld [wGBCBudget], a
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
	jp z, GBC_LoadOverworld
GBC_Off::
	wram2_on
	xor a
	ld [wGBCOn], a
	ld [wGBCPalDirty], a
	ld [wGBCAnim], a
	wram2_off
	ret

GBC_BuildPalsNow::
; GBC_BuildPals from the main thread, clear of V-blank (~8 lines of work)
	ldh a, [rLCDC]
	and LCDC_ON
	jr z, .go
.wait
	ldh a, [rLY]
	cp LY_VBLANK - 12
	jr nc, .wait
.go
	di ; the stack is consistent while bank 2 is mapped
	ld a, 2
	ldh [rWBK], a
	farcall GBC_BuildPals
	ld a, 1
	ldh [rWBK], a
	reti ; ei

GBC_EmoteBubble::
; the emotion bubble (wShadowOAM 0-3) gets an OBJ palette no other sprite
; uses, colored like the DMG's: every overworld palette's color 1 is skin
	ldh a, [hOnCGB]
	and a
	ret z
	wram2_on
	ld a, [wGBCOn]
	ld b, a
	wram2_off
	ld a, b
	and a
	ret z
	ld hl, wShadowOAM + 4 * OBJ_SIZE + OAMA_FLAGS
	ld b, OAM_COUNT - 4
	ld c, 0 ; palettes in use
.scan
	ld a, [hl]
	call .bit
	or c
	ld c, a
	ld a, l
	add OBJ_SIZE
	ld l, a
	dec b
	jr nz, .scan
	ld b, 7
.find
	ld a, b
	call .bit
	and c
	jr z, .found
	dec b
	bit 7, b
	jr z, .find
	ret ; all 8 in use
.found
	ld hl, wShadowOAM + OAMA_FLAGS
	ld c, 4
.attr
	ld a, [hl]
	and ~OAM_PALETTE
	or b
	ld [hl], a
	ld a, l
	add OBJ_SIZE
	ld l, a
	dec c
	jr nz, .attr
	ld a, b
	add a
	add a
	add a
	add LOW(wGBCObjBuf)
	ld e, a
	ld d, HIGH(wGBCObjBuf)
	ld hl, .pal
	ld c, PAL_SIZE
	call GBC_Copy
	wram2_on
	ld a, 1
	ld [wGBCObjDirty], a
	wram2_off
	ret

.bit
; a = 1 << (a & 7)
	and OAM_PALETTE
	inc a
	ld e, a
	xor a
	scf
.shift
	rla
	dec e
	jr nz, .shift
	ret

.pal
	RGB 31,31,31, 31,31,31, 21,21,21, 00,00,00

GBC_RestoreObjPals::
; after GBC_EmoteBubble
	wram2_on
	ld a, [wGBCOn]
	ld [wGBCBuildObj], a
	wram2_off
	ret

GBC_IsOn::
; carry: overworld tile colors are on
	wram2_on
	ld a, [wGBCOn]
	ld b, a
	wram2_off
	ld a, b
	and a
	ret z
	scf
	ret

GBC_PikachuPortrait::
; carry: overworld colors stay on, with the portrait in the TEXT palette
; (its tiles are text tiles); RunDefaultPaletteCommand restores TEXT
	ldh a, [hOnCGB]
	and a
	ret z
	wram2_on
	ld a, [wGBCOn]
	ld b, a
	wram2_off
	ld a, b
	and a
	ret z
	ld hl, .portrait
	ld de, wGBCPals + TEXT * PAL_SIZE + COLOR_SIZE ; keep the box's background
	ld c, PAL_SIZE - COLOR_SIZE
	call GBC_Copy
	wram2_on
	ld a, 1
	ld [wGBCBuildPals], a
	wram2_off
	scf
	ret

.portrait
	RGB 31,18,00, 19,07,01, 03,03,03 ; PAL_PIKACHU_PORTRAIT, colors 1-3

GBC_UpdateOBP::
; c = CONVERT_OBP0 or CONVERT_OBP1; carry: the overworld OBJ palettes will be
; rebuilt. Only the register asked for counts as seen: marking both would
; skip a later rOBP1 update (the intro's shooting star stayed white)
	ld a, c
	cp CONVERT_OBP1
	ldh a, [rOBP0]
	ld hl, wLastOBP0
	jr nz, .gotReg
	ldh a, [rOBP1]
	ld hl, wLastOBP1
.gotReg
	ld [hl], a
	wram2_on
	ld a, [wGBCOn]
	ld [wGBCBuildObj], a
	ld b, a
	ld a, [wGBCAnim]
	ld e, a
	wram2_off
	ld a, e
	and a
	jr nz, GBC_WriteAttackPals
	ld a, b
	add $ff
	ret

GBC_LoadAnimPals::
; battle animation tiles are loading
	ldh a, [hOnCGB]
	and a
	ret z
	ld a, [wWhichBattleAnimTileset]
	cp 1
	ld hl, GBC_MoveAnim1Pals
	jr z, .gotMap
	ld hl, GBC_MoveAnim0Pals
.gotMap
	ld de, wGBCAnimMap
	ld c, $80
	call GBC_Copy
	ld hl, .keep
	ld c, $80
	call GBC_Fill
	wram2_on
	ld a, 1
	ld [wGBCAnim], a
	wram2_off
	jr GBC_WriteAttackPals

.keep
	db ATK_KEEP

GBC_WriteAttackPals:
; OBJ palettes = GBC_AttackPals through rOBP0; carry
	ld hl, GBC_AttackPals
	ld de, wGBCAnimPals
	wram2_on ; the stack is consistent while bank 2 is mapped
	ld c, 8
.pal
	ldh a, [rOBP0]
	ld b, a
	REPT PAL_COLORS
		push hl
		ld a, b
		and %11
		add a
		add l
		ld l, a
		jr nc, :+
		inc h
:
		ld a, [hli]
		ld [de], a
		inc e
		ld a, [hl]
		ld [de], a
		inc e
		pop hl
		srl b
		srl b
	ENDR
	ld a, l
	add PAL_SIZE
	ld l, a
	jr nc, :+
	inc h
:
	dec c
	jr nz, .pal
	ldh a, [rLCDC]
	and LCDC_ON
	jr z, .write
.waitVBlank
	ldh a, [rLY]
	cp LY_VBLANK
	jr nz, .waitVBlank
.write
	ld a, OBPI_AUTOINC
	ldh [rOBPI], a
	ld hl, wGBCAnimPals
	ld c, LOW(rOBPD)
	REPT 8 * PAL_SIZE
		ld a, [hli]
		ldh [c], a
	ENDR
	wram2_off
	scf
	ret

GBC_ColorAnimOAM::
; color battle animation OBJs in wShadowOAM by tile
	ldh a, [hOnCGB]
	and a
	ret z
	ld a, [wAnimationID]
	ld b, a
	ld a, GRASS
	ld hl, GBC_AnimTypeOverrides
.override
	ld c, [hl]
	inc hl
	inc c
	jr z, .turnType
	dec c
	ld a, [hli]
	ld e, a
	ld a, c
	cp b
	ld a, e
	jr nz, .override
	jr .gotType
.turnType
	ldh a, [hWhoseTurn]
	and a
	ld a, [wPlayerMoveType]
	jr z, .gotType
	ld a, [wEnemyMoveType]
.gotType
	ld e, a
	ld d, 0
	ld hl, GBC_TypeAttackPals
	add hl, de
	ld d, [hl]
	ld hl, wShadowOAM + OAMA_TILEID
	ld b, HIGH(wGBCAnimMap)
.loop
	ld c, [hl]
	inc hl
	wram2_on
	ld a, [bc]
	ld e, a
	wram2_off
	ld a, e
	cp ATK_KEEP
	jr z, .next
	cp ATK_BY_TYPE
	jr nz, .gotPal
	ld a, d
.gotPal
	ld e, a
	ld a, [hl]
	and ~OAM_PALETTE
	or e
	ld [hl], a
.next
	ld a, l
	add OBJ_SIZE - 1
	ld l, a
	cp LOW(wShadowOAM + OAM_SIZE + OAMA_TILEID)
	jr nz, .loop
	ret

GBC_AnimTypeOverrides:
; move, type whose color it uses
	db ABSORB,     GRASS ; also Leech Seed
	db STUN_SPORE, ELECTRIC
	db SOLARBEAM,  ELECTRIC
	db TRI_ATTACK, ELECTRIC
	db -1

GBC_TypeAttackPals:
	table_width 1
	db ATK_GRAY   ; NORMAL
	db ATK_GRAY   ; FIGHTING
	db ATK_GRAY   ; FLYING
	db ATK_PURPLE ; POISON
	db ATK_BROWN  ; GROUND
	db ATK_BROWN  ; ROCK
	db ATK_GRAY   ; BIRD
	db ATK_GREEN  ; BUG
	db ATK_PURPLE ; GHOST
	ds FIRE - GHOST - 1, ATK_GRAY ; STEEL, unused
	db ATK_RED    ; FIRE
	db ATK_BLUE   ; WATER
	db ATK_GREEN  ; GRASS
	db ATK_YELLOW ; ELECTRIC
	db ATK_PURPLE ; PSYCHIC_TYPE
	db ATK_ICE    ; ICE
	db ATK_BLUE   ; DRAGON
IF DEF(_KEP)
	db ATK_PURPLE ; DARK
	db ATK_RED    ; FAIRY
ENDC
	assert_table_length NUM_TYPES

GBC_AttackPals:
	RGB 31,31,31, 25,25,25, 13,13,13, 00,00,00 ; gray
	RGB 31,31,31, 08,12,31, 01,04,31, 00,00,00 ; blue
	RGB 31,31,31, 31,19,10, 31,07,01, 00,00,00 ; red
	RGB 31,31,31, 20,14,00, 10,06,00, 00,00,00 ; brown
	RGB 31,31,31, 29,29,05, 19,19,00, 00,00,00 ; yellow
	RGB 31,31,31, 13,31,07, 02,24,02, 00,00,00 ; green
	RGB 31,31,31, 00,20,26, 09,22,30, 00,00,00 ; ice
	RGB 31,31,31, 16,00,20, 12,00,13, 00,00,00 ; purple

GBC_MoveAnim0Pals:
	INCBIN "data/gbc/move_anim_0_pals.bin"
GBC_MoveAnim1Pals:
	INCBIN "data/gbc/move_anim_1_pals.bin"

GBC_UpdateBGP::
; carry: the overworld BG palettes were rebuilt for the next V-blank
	ldh a, [rBGP]
	ld [wLastBGP], a
	wram2_on
	ld a, [wGBCOn]
	ld b, a
	wram2_off
	ld a, b
	and a
	ret z
	; now rather than in the next V-blank's tail, so a fade doesn't lag
	farcall GBC_BuildPalsNow
	scf
	ret

GBC_LoadOverworld:
	wram2_on
	ld a, [wGBCOn]
	ld b, a
	xor a
	ld [wGBCOn], a
	wram2_off
	push bc ; b: were the colors on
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
	call GBC_Roof
	wram2_on
	ld a, 1
	ld [wGBCOn], a
	ld [wGBCBuildPals], a
	ld [wGBCBuildObj], a
	wram2_off
	pop bc
	ld a, b
	and a
	jp nz, GBC_RefreshMap0
; coming back on (from a menu, battle...): both maps may hold screens drawn
; while the colors were off, and the row queue would take many frames (the
; auto BG transfer keeps re-queueing rows), so write the attributes now
	call GBC_RefreshMap1
	ld hl, wGBCMap1
	ld de, vBGMap1
	call GBC_SyncMap
	call GBC_RefreshMap0
	ld hl, wGBCMap0
	ld de, vBGMap0
	call GBC_SyncMap
	wram2_on
	xor a
	ld [wGBCDirty0], a
	ld [wGBCDirty1], a
	wram2_off
	ret

.text
	db TEXT

GBC_Roof:
; a = tileset: towns and routes get their roof colors in wGBCPals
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
	ret

GBC_ConnectionPals::
; entering a connected map: the tileset stays, so only the roof colors can
; change. carry if done (overworld colors on)
	call GBC_IsOn
	ret nc
	ld a, [wCurMapTileset]
	call GBC_Roof
	wram2_on
	ld a, 1
	ld [wGBCBuildPals], a
	wram2_off
	scf
	ret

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

GBC_RefreshMap1:
	ld hl, vBGMap1
	ld de, wGBCMap1
	call GBC_RefreshMap
	ld hl, wGBCDirty1
	jr GBC_MarkAll

GBC_RefreshMap0:
	ld hl, vBGMap0
	ld de, wGBCMap0
	call GBC_RefreshMap
	ld hl, wGBCDirty0
GBC_MarkAll:
	wram2_on
	ld a, TILEMAP_HEIGHT
	ld [hli], a
	xor a
	ld [hl], a
	wram2_off
	ret

GBC_SyncMap:
; copy the shadow at hl to the attributes of the BG map at de: H-blank DMA,
; 16 bytes a line, started early enough to end before V-blank
	ldh a, [rLCDC]
	and LCDC_ON
	ld b, a
	jr z, .go
.wait
	ldh a, [rLY]
	cp LY_VBLANK - TILEMAP_AREA / 16 - 8
	jr nc, .wait
.go
	di ; bank 2 stays mapped for the source
	ld a, 2
	ldh [rWBK], a
	ld a, 1
	ldh [rVBK], a
	ld a, h
	ldh [rVDMA_SRC_HIGH], a
	ld a, l
	ldh [rVDMA_SRC_LOW], a
	ld a, d
	ldh [rVDMA_DEST_HIGH], a
	ld a, e
	ldh [rVDMA_DEST_LOW], a
	ld a, b
	and a
	ld a, TILEMAP_AREA / 16 - 1
	jr z, .start ; LCD off: all at once
	or VDMA_LEN_MODE
.start
	ldh [rVDMA_LEN], a
.busy
	ldh a, [rVDMA_LEN]
	inc a ; $ff when done
	jr nz, .busy
	xor a
	ldh [rVBK], a
	inc a
	ldh [rWBK], a
	reti ; ei

GBC_RefreshMap:
; rebuild the shadow at de from the BG map at hl, 4 tiles per H-blank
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
	ld a, h ; done after TILEMAP_AREA bytes
	and %11
	or l
	jr nz, .loop
	ret

INCLUDE "data/gbc/map_palettes.asm"
INCLUDE "data/gbc/map_palette_sets.asm"
INCLUDE "data/gbc/map_palette_assignments.asm"
INCLUDE "data/gbc/roof_palettes.asm"
