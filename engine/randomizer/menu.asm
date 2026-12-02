; New-game menu: asks whether to randomize, then the options and a 4-digit
; hex seed.
; Left/right change a row; on SEED they change the marked digit, A marks the
; next digit and SELECT rolls a new seed. START (or A on START) begins.

RandomizerMenu::
	ldh a, [hAutoBGTransferEnabled]
	push af
	call RandomizerMenu_Roll
	xor a
	ld [wRandomizerOptions], a
	ld [wRandomizerDigit], a
	ld [wOptionsCursorLocation], a
	inc a
	ldh [hAutoBGTransferEnabled], a
	ld hl, RandomizerAskText
	call PrintText
	call YesNoChoice
	ld a, [wCurrentMenuItem]
	and a
	jp nz, RandomizerMenu.done ; NO: everything stays off
	hlcoord 0, 0
	lb bc, SCREEN_HEIGHT - 2, SCREEN_WIDTH - 2
	call TextBoxBorder
	hlcoord 2, 2
	ld de, RandomizerMenuText
	call PlaceString
	ld a, 1
	ldh [hAutoBGTransferEnabled], a
.draw
	call RandomizerMenu_Draw
.loop
	call DelayFrame
	call JoypadLowSensitivity
	ldh a, [hJoy5]
	ld b, a
	and a
	jr z, .loop
	bit B_PAD_START, b
	jr nz, .done
	ld hl, wOptionsCursorLocation
	ld a, [hl]
	bit B_PAD_DOWN, b
	jr nz, .down
	bit B_PAD_UP, b
	jr nz, .up
	cp RANDO_ROW_SEED
	jr z, .seed
	jr nc, .start
	call RandomizerMenu_Option
	jr .draw
.seed
	call RandomizerMenu_Seed
	jr .draw
.start
	bit B_PAD_A, b
	jr z, .loop
.done
	call ClearScreen
	pop af
	ldh [hAutoBGTransferEnabled], a
	ret
.down
	inc a
	cp NUM_RANDO_ROWS
	jr c, .move
	xor a
	jr .move
.up
	and a
	jr nz, .upOk
	ld a, NUM_RANDO_ROWS
.upOk
	dec a
.move
	ld [hl], a
	jr .draw

; a = row -> a = value, c = mask, d = shift, e = count, hl = row's strings
RandomizerMenu_Value:
	ld l, a
	ld h, 0
	ld d, h
	ld e, l
	add hl, hl
	add hl, hl
	add hl, de
	ld de, RandomizerRows
	add hl, de
	ld a, [hli]
	ld c, a
	ld a, [hli]
	ld d, a
	ld a, [hli]
	ld e, a
	ld a, [wRandomizerOptions]
	and c
	push de
	inc d
	jr .start
.shr
	srl a
.start
	dec d
	jr nz, .shr
	pop de
	ret

; left/right on an option row (a = row, b = keys): step with wraparound
RandomizerMenu_Option:
	call RandomizerMenu_Value
	bit B_PAD_RIGHT, b
	jr nz, .right
	bit B_PAD_LEFT, b
	ret z
	and a
	jr nz, .dec
	ld a, e
.dec
	dec a
	jr .write
.right
	inc a
	cp e
	jr c, .write
	xor a
.write
	inc d
	jr .start
.shl
	add a
.start
	dec d
	jr nz, .shl
	ld e, a
	ld a, c
	cpl
	ld d, a
	ld a, [wRandomizerOptions]
	and d
	or e
	ld [wRandomizerOptions], a
	ret

; SEED row (b = keys): left/right change the marked digit, A marks the next
RandomizerMenu_Seed:
	bit B_PAD_SELECT, b
	jr nz, RandomizerMenu_Roll
	ld a, [wRandomizerDigit]
	bit B_PAD_A, b
	jr nz, .next
	ld c, a
	ld a, b
	and PAD_LEFT | PAD_RIGHT
	ret z
	; digits 0-1 are the first byte; even digits are high nibbles
	ld hl, wRandomizerSeed
	bit 1, c
	jr z, .gotByte
	inc hl
.gotByte
	ld e, $10
	bit 0, c
	jr z, .gotStep
	ld e, $01
.gotStep
	ld a, [hl]
	bit B_PAD_RIGHT, b
	jr nz, .add
	sub e
	jr .merge
.add
	add e
.merge
	; take the edited nibble from a, the other from [hl]
	ld d, a
	ld a, e
	cp $10
	ld c, $f0
	jr z, .gotMask
	ld c, $0f
.gotMask
	ld a, d
	and c
	ld d, a
	ld a, c
	cpl
	and [hl]
	or d
	ld [hl], a
	ret
.next
	inc a
	and %11
	ld [wRandomizerDigit], a
	ret

RandomizerMenu_Roll:
	call Random
	ld [wRandomizerSeed], a
	call Random
	ld [wRandomizerSeed + 1], a
	ret

RandomizerMenu_Draw:
	xor a
.row
	push af
	call RandomizerMenu_Value
	add a
	ld e, a
	ld a, [hli]
	ld h, [hl]
	ld l, a
	ld d, 0
	add hl, de
	ld e, [hl]
	inc hl
	ld d, [hl]
	pop af
	push af
	hlcoord 12, 2
	ld bc, SCREEN_WIDTH * 2
	call AddNTimes
	call PlaceString
	pop af
	inc a
	cp RANDO_ROW_SEED
	jr c, .row
	; seed digits, and ▼ over the marked one
	hlcoord 12, 2 + 2 * RANDO_ROW_SEED
	ld a, [wRandomizerSeed]
	call .hex
	ld a, [wRandomizerSeed + 1]
	call .hex
	hlcoord 12, 1 + 2 * RANDO_ROW_SEED
	ld a, ' '
	ld [hli], a
	ld [hli], a
	ld [hli], a
	ld [hld], a
	dec hl
	dec hl
	ld a, [wRandomizerDigit]
	ld e, a
	ld d, 0
	add hl, de
	ld [hl], '▼'
	; cursor
	hlcoord 1, 2
	ld de, SCREEN_WIDTH * 2
	ld c, NUM_RANDO_ROWS
.clear
	ld [hl], ' '
	add hl, de
	dec c
	jr nz, .clear
	hlcoord 1, 2
	ld bc, SCREEN_WIDTH * 2
	ld a, [wOptionsCursorLocation]
	call AddNTimes
	ld [hl], '▶'
	ret
.hex
	ld b, a
	swap a
	call .nibble
	ld a, b
.nibble
	and $0f
	cp 10
	jr c, .digit
	add 'A' - 10 - '0'
.digit
	add '0'
	ld [hli], a
	ret

MACRO rando_row
; mask, values
	db \1, TZCOUNT(\1), \2
	dw \3
ENDM

RandomizerRows:
	table_width 5
	rando_row RANDO_WILD_MASK, NUM_RANDO_WILD, .Wild
	rando_row 1 << B_RANDO_TRAINERS, 2, .OffOn
	rando_row 1 << B_RANDO_ITEMS, 2, .OffOn
	rando_row 1 << B_RANDO_LEGENDARIES, 2, .NoYes
	assert_table_length RANDO_ROW_SEED

.Wild:  dw .Off, .Same, .Random
.OffOn: dw .Off, .On
.NoYes: dw .No, .Yes
.Off:    db "OFF   @"
.On:     db "ON    @"
.Same:   db "SAME  @"
.Random: db "RANDOM@"
.No:     db "NO    @"
.Yes:    db "YES   @"

RandomizerAskText:
	text "Randomize this"
	line "adventure?"
	done

RandomizerMenuText:
	db   "WILD"
	next "TRAINERS"
	next "ITEMS"
	next "LEGENDARY"
	next "SEED"
	next "START@"
