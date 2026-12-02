; FPS60=1: the overworld logic still runs every other frame, but the frame in
; between shows the camera and every sprite halfway to their new positions,
; so walking, the following Pikachu and NPCs move a pixel a frame.

DEF FPS60_MAX_STEP EQU 8 ; bigger jumps (warps, map reloads) aren't eased

; replaces OverworldLoop's first DelayFrame
FPS60_Frame::
	ld c, 0
	call FPS60_Pass ; halfway
	call DelayFrame
	ld c, 1 ; back to the real positions, and remember them
FPS60_Pass:
	ld de, wFPS60Prev
	ld hl, hSCX
	call FPS60_Value
	ld hl, hSCY
	call FPS60_Value
	ld hl, wSpriteStateData1 + SPRITESTATEDATA1_YPIXELS
	ld b, NUM_SPRITESTATEDATA_STRUCTS
.loop
	push hl
	call FPS60_Value
	inc hl
	inc hl ; SPRITESTATEDATA1_XPIXELS
	call FPS60_Value
	pop hl
	ld a, l
	add $10
	ld l, a
	jr nc, .noCarry
	inc h
.noCarry
	dec b
	jr nz, .loop
	ret

FPS60_Value:
; c = 0: [hl] = halfway from [de] (last position), [de] = rest of the step
; c = 1: [hl] += [de], then [de] = [hl]
; de++; preserves bc, hl
	ld a, c
	and a
	jr nz, .finish
	push bc
	ld a, [de]
	ld b, a
	ld a, [hl]
	sub b ; step
	add FPS60_MAX_STEP
	cp 2 * FPS60_MAX_STEP + 1
	jr nc, .far
	sub FPS60_MAX_STEP
	ld c, a
	sra c ; half
	sub c
	ld [de], a ; rest
	ld a, b
	add c
	ld [hl], a
	pop bc
	inc de
	ret
.far
	xor a
	ld [de], a
	pop bc
	inc de
	ret
.finish
	ld a, [de]
	add [hl]
	ld [hl], a
	ld [de], a
	inc de
	ret
