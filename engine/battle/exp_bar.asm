; EXP_BAR=1: an EXP bar under the player mon's HP bar, filling right to left
; as in Gen 2. From the pret/pokered wiki's "In-battle EXP bar" (DannyE33,
; via SoupPotato's KEP code), with Shin Pokémon's level-cap and fainted-mon
; checks (jojobear13). The tiles load in LoadHudTilePatterns; the bar uses
; BG palette 4 on GBC (LoadEXPBarPalette in engine/gfx/palettes.asm).

DEF EXP_BAR_BASE_TILE_ID EQU $c0 ; vChars1 tile $40: kana slots English doesn't use
DEF EXP_BAR_TILES EQU 8

EXPBarGraphics:: INCBIN "gfx/battle/exp_bar.2bpp"
EXPBarGraphicsEnd::

PrintEXPBar::
	call CalcEXPBarPixelLength
	ldh a, [hQuotient + 3] ; pixel length
	ld [wEXPBarPixelLength], a
	ld b, a
	ld c, 8
	ld d, EXP_BAR_TILES
	hlcoord 17, 11
.loop
	ld a, b
	sub c
	jr nc, .skip
	ld c, b
	jr .loop
.skip
	ld b, a
	ld a, EXP_BAR_BASE_TILE_ID
	add c
.loop2
	ld [hld], a
	dec d
	ret z
	ld a, b
	and a
	jr nz, .loop
	ld a, EXP_BAR_BASE_TILE_ID
	jr .loop2

CalcEXPBarPixelLength:
	ld hl, wEXPBarKeepFullFlag
	bit 0, [hl]
	jr z, .start
	res 0, [hl]
	ld a, 8 * EXP_BAR_TILES
	ldh [hQuotient + 3], a
	ret

.start
	; at the level cap the bar stays empty
	ld a, [wBattleMonLevel]
	cp MAX_LEVEL
	jr c, .notMax
	xor a
	ldh [hQuotient + 3], a
	ret
.notMax
	; the base exp for the current level
	ld a, [wPlayerBattleStatus3]
	ld hl, wBattleMonSpecies
	bit TRANSFORMED, a
	jr z, .gotSpecies
	ld hl, wPartyMon1
	call BattleMonPartyAttr
.gotSpecies
	ld a, [hl]
	ld [wCurSpecies], a
	call GetMonHeader
	ld a, [wBattleMonLevel]
	ld d, a
	callfar CalcExperience
	ld hl, hMultiplicand
	ld de, wEXPBarBaseEXP
	ld a, [hli]
	ld [de], a
	inc de
	ld a, [hli]
	ld [de], a
	inc de
	ld a, [hl]
	ld [de], a

	; the exp for the next level
	ld a, [wBattleMonLevel]
	ld d, a
	inc d
	callfar CalcExperience

	; the active mon's current exp
	ld hl, wPartyMon1Exp
	call BattleMonPartyAttr

	; current exp - base exp
	ld b, h
	ld c, l
	ld hl, wEXPBarBaseEXP
	ld de, wEXPBarCurEXP
	call SubThreeByteNum

	; next level's exp - base exp
	ld bc, hMultiplicand
	ld hl, wEXPBarBaseEXP
	ld de, wEXPBarNeededEXP
	call SubThreeByteNum

	; shift both until the divisor fits in 8 bits
	ld hl, wEXPBarNeededEXP
	ld de, wEXPBarCurEXP + 1
	ld a, [hli]
	and a
	jr z, .twoBytes
	ld a, [hli]
	ld [hld], a
	dec hl
	ld a, [hli]
	ld [hld], a
	ld a, [de]
	inc de
	ld [de], a
	dec de
	dec de
	ld a, [de]
	inc de
	ld [de], a
	dec de
	xor a
	ld [hli], a
	ld [de], a
	inc de
.twoBytes
	ld a, [hl]
	and a
	jr z, .oneByte
	srl a
	ld [hli], a
	ld a, [hl]
	rr a
	ld [hld], a
	ld a, [de]
	srl a
	ld [de], a
	inc de
	ld a, [de]
	rr a
	ld [de], a
	dec de
	jr .twoBytes
.oneByte

	; current exp * (8 tiles * 8 pixels) / needed exp = pixel length
	ld hl, hMultiplicand
	ld de, wEXPBarCurEXP
	ld a, [de]
	inc de
	ld [hli], a
	ld a, [de]
	inc de
	ld [hli], a
	ld a, [de]
	ld [hl], a
	ld a, 8 * EXP_BAR_TILES
	ldh [hMultiplier], a
	call Multiply
	ld a, [wEXPBarNeededEXP + 2]
	ldh [hDivisor], a
	ld b, 4
	jp Divide

; [de] = [bc] - [hl], three-byte numbers; assumes [hl] <= [bc]
SubThreeByteNum:
	call .subByte
	call .subByte
.subByte
	ld a, [bc]
	inc bc
	sub [hl]
	inc hl
	ld [de], a
	jr nc, .noCarry
	dec de
	ld a, [de]
	dec a
	ld [de], a
	inc de
.noCarry
	inc de
	ret

; hl = the battle mon's party struct attribute at hl
BattleMonPartyAttr:
	ld a, [wPlayerMonNumber]
	ld bc, PARTYMON_STRUCT_LENGTH
	jp AddNTimes

; after a level up: empty the bar, then fill it from 0
AnimateEXPBarAgain::
	call IsCurrentMonBattleMon
	ret nz
	xor a
	ld [wEXPBarPixelLength], a
	hlcoord 17, 11
	ld a, EXP_BAR_BASE_TILE_ID
	ld c, EXP_BAR_TILES
.loop
	ld [hld], a
	dec c
	jr nz, .loop
	; fallthrough

; fill the bar a pixel a frame up to the new exp
AnimateEXPBar::
	call IsCurrentMonBattleMon
	ret nz
	ld a, [wBattleMonLevel]
	cp MAX_LEVEL
	ret nc
	ld hl, wBattleMonHP
	ld a, [hli]
	or [hl]
	ret z ; fainted (it can still get exp, e.g. from Destiny Bond)
	ld a, SFX_HEAL_HP
	call PlaySoundWaitForCurrent
	call CalcEXPBarPixelLength
	ld hl, wEXPBarPixelLength
	ld a, [hl]
	ld b, a
	ldh a, [hQuotient + 3]
	ld [hl], a
	sub b
	jr z, .done
	ld b, a
	ld c, EXP_BAR_TILES
	hlcoord 17, 11
.loop1
	ld a, [hl]
	cp EXP_BAR_BASE_TILE_ID + 8
	jr nz, .loop2
	dec hl
	dec c
	jr z, .done
	jr .loop1
.loop2
	inc a
	ld [hl], a
	call DelayFrame
	dec b
	jr z, .done
	jr .loop1
.done
	; keep the bar through LoadScreenTilesFromBuffer1
	ld bc, EXP_BAR_TILES
	hlcoord 10, 11
	ld de, wTileMapBackup + 10 + 11 * SCREEN_WIDTH
	call CopyData
	ld c, 32
	jp DelayFrames

; the next PrintEXPBar shows a full bar (before the level-up text);
; preserves hl and de, which the level-up code is still using
KeepEXPBarFull::
	call IsCurrentMonBattleMon
	ret nz
	ld a, [wEXPBarKeepFullFlag]
	set 0, a
	ld [wEXPBarKeepFullFlag], a
	ret

; z if the mon getting exp is the one in battle
IsCurrentMonBattleMon:
	ld a, [wPlayerMonNumber]
	ld b, a
	ld a, [wWhichPokemon]
	cp b
	ret

; the bar's tiles, with the other HUD tiles
LoadEXPBarTiles::
	ldh a, [rLCDC]
	add a ; is LCD disabled?
	jr c, .lcdEnabled
	ld hl, EXPBarGraphics
	ld de, vChars1 tile (EXP_BAR_BASE_TILE_ID - $80)
	ld bc, EXPBarGraphicsEnd - EXPBarGraphics
	ld a, BANK(EXPBarGraphics)
	jp FarCopyData
.lcdEnabled
	ld de, EXPBarGraphics
	ld hl, vChars1 tile (EXP_BAR_BASE_TILE_ID - $80)
	lb bc, BANK(EXPBarGraphics), (EXPBarGraphicsEnd - EXPBarGraphics) / TILE_SIZE
	jp CopyVideoData
