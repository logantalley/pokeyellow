; Seeded species swaps, computed as the game reads its data.
; SAME:   dex' = (A*x + B) mod 151 + 1 on x = dex - 1, a bijection; legendaries
;         are skipped by applying it again (cycle walking).
; RANDOM: a 16-bit xorshift hash of (seed, category, context bytes).
; Trainers: RANDOM by (class, number, party slot).
; Items: item balls by (map, object), hidden items by (map, index).

DEF RANDO_NUM_DEX EQU NUM_POKEMON

; wGrassMons/wWaterMons, after LoadWildData
RandomizeWildMons::
	ld a, [wRandomizerOptions]
	and RANDO_WILD_MASK
	ret z
	ld a, [wGrassRate]
	and a
	ld hl, wGrassMons + 1
	ld c, 0
	call nz, .table
	ld a, [wWaterRate]
	and a
	ret z
	ld hl, wWaterMons + 1
	ld c, WILDDATA_LENGTH / 2
.table
	ld b, (WILDDATA_LENGTH - 1) / 2
.loop
	push bc
	push hl
	ld a, [hl]
	call RandoWildSpecies
	pop hl
	ld [hli], a
	inc hl
	pop bc
	inc c
	dec b
	jr nz, .loop
	ret

; wCurPartySpecies, before ReadTrainer's AddPartyMon
RandomizeTrainerMon::
	ld a, [wRandomizerOptions]
	bit B_RANDO_TRAINERS, a
	ret z
	ld a, [wTrainerClass]
	ld b, a
	ld a, [wTrainerNo]
	ld c, a
	ld a, [wEnemyPartyCount] ; party slot
	swap a
	or RANDO_HASH_TRAINER
	call RandoHashSpecies
	ld [wCurPartySpecies], a
	ret

; [wCurItem], from PickUpItem
RandomizeBallItem::
	ld a, [wCurMap]
	ld b, a
	ldh a, [hToggleableObjectIndex]
	ld c, a
	jr RandoItem

; [wHiddenEventFunctionArgument], from HiddenItems
RandomizeHiddenItem::
	ld a, [wHiddenEventFunctionArgument]
	ld [wCurItem], a
	ld a, [wCurMap]
	ld b, a
	ld a, [wHiddenItemOrCoinsIndex]
	ld c, a
	call RandoItem
	ld a, [wCurItem]
	ld [wHiddenEventFunctionArgument], a
	ret

; [wCurItem] -> a non-key item or TM, by hash(seed, b, c); key items stay
RandoItem:
	ld a, [wRandomizerOptions]
	bit B_RANDO_ITEMS, a
	ret z
	push bc
	call IsKeyItem
	pop bc
	ld a, [wIsKeyItem]
	and a
	ret nz
	ld a, RANDO_HASH_ITEM
	call RandoHash
.try
	; low byte -> items 1..NUM_ITEMS, then TM01..TM50; reject the rest
	ld a, l
	cp NUM_ITEMS + NUM_TMS
	jr nc, .next
	inc a
	cp NUM_ITEMS + 1
	jr c, .gotItem
	add TM01 - (NUM_ITEMS + 1)
.gotItem
	ld [wCurItem], a
	cp ITEM_2C ; unnamed
	jr z, .next
	push hl
	call IsKeyItem
	pop hl
	ld a, [wIsKeyItem]
	and a
	ret z
.next
	call RandoXorshift
	jr .try

; a = species, c = slot -> a = species
RandoWildSpecies:
	ld b, a
	ld a, [wRandomizerOptions]
	and RANDO_WILD_MASK
	cp RANDO_WILD_SAME
	ld a, b
	jr z, RandoSameSpecies
	ld a, [wCurMap]
	ld b, a
	ld a, RANDO_HASH_WILD
	; fallthrough

; a = category, b and c = context -> a = random species
RandoHashSpecies:
	call RandoHash
.retry
	; dex = hash mod 151 + 1 (256 = 105 mod 151)
	push hl
	ld a, h
	call RandoMod151
	ld d, a
	ld e, 105
	call RandoMulMod151
	ld b, a
	ld a, l
	call RandoMod151
	add b
	call RandoMod151Carry
	inc a
	pop hl
	call RandoAllowed
	jr nc, RandoDexToIndex
	call RandoXorshift
	jr .retry

; a = species -> a = species, same replacement everywhere
RandoSameSpecies:
	call RandoIndexToDex
	ld e, a
	dec e
.again
	; d = A = seed[0] mod 150 + 1, B = seed[1] mod 151
	ld a, [wRandomizerSeed]
	cp 150
	jr c, .gotA
	sub 150
.gotA
	inc a
	ld d, a
	call RandoMulMod151
	ld b, a
	ld a, [wRandomizerSeed + 1]
	call RandoMod151
	add b
	call RandoMod151Carry
	ld e, a
	inc a
	call RandoAllowed
	jr c, .again
	; fallthrough

; a = dex -> a = species index
RandoDexToIndex:
	ld hl, PokedexOrder
	ld b, a
	ld c, 0
.loop
	inc c
	ld a, [hli]
	cp b
	jr nz, .loop
	ld a, c
	ret

; a = species index -> a = dex
RandoIndexToDex:
	ld hl, PokedexOrder - 1
	ld c, a
	ld b, 0
	add hl, bc
	ld a, [hl]
	ret

; a = dex -> carry if not allowed (a legendary, unless they're on)
RandoAllowed:
	ld b, a
	ld a, [wRandomizerOptions]
	bit B_RANDO_LEGENDARIES, a
	ld a, b
	jr z, .no
	and a ; carry clear
	ret
.no
	push hl
	ld hl, RandoLegendaries
.check
	ld a, [hli]
	and a
	jr z, .ok
	cp b
	jr nz, .check
	pop hl
	ld a, b
	scf
	ret
.ok
	pop hl
	ld a, b
	ret

RandoLegendaries:
	db DEX_ARTICUNO, DEX_ZAPDOS, DEX_MOLTRES, DEX_MEWTWO, DEX_MEW, 0

; d * e mod 151 (d, e < 151)
RandoMulMod151:
	xor a
	ld c, 8
.loop
	add a
	jr c, .sub1
	cp RANDO_NUM_DEX
	jr c, .bit
.sub1
	sub RANDO_NUM_DEX
.bit
	sla e
	jr nc, .next
	add d
	jr c, .sub2
	cp RANDO_NUM_DEX
	jr c, .next
.sub2
	sub RANDO_NUM_DEX
.next
	dec c
	jr nz, .loop
	ret

; a mod 151, for a sum that may have carried past 255
RandoMod151Carry:
	jr nc, RandoMod151
	sub RANDO_NUM_DEX
	ret
RandoMod151:
	cp RANDO_NUM_DEX
	ret c
	sub RANDO_NUM_DEX
	ret

; hl = hash(seed, a, b, c)
RandoHash:
	ld hl, wRandomizerSeed
	ld d, [hl]
	inc hl
	ld e, [hl]
	ld h, d
	ld l, e
	call .mix
	ld a, b
	call .mix
	ld a, c
.mix
	xor l
	ld l, a
	or h
	jr nz, .nonzero
	inc l ; xorshift needs a nonzero state
.nonzero
	call RandoXorshift
	; fallthrough

; hl = xorshift16(hl) (x ^= x << 7; x ^= x >> 9; x ^= x << 8)
RandoXorshift:
	ld a, h
	rra
	ld a, l
	rra
	xor h
	ld h, a
	ld a, l
	rra
	ld a, h
	rra
	xor l
	ld l, a
	xor h
	ld h, a
	ret
