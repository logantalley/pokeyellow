; Seeded species swaps, computed as the game reads its data. Pokémon only
; become others of similar strength: the same tier of 16 in RandoByBST
; (base stat total order; the strongest tier has 7).
; SAME:   rank in tier p' = (A*p + B) mod size, a bijection; legendaries are
;         skipped by applying it again (cycle walking).
; RANDOM: a 16-bit xorshift hash of (seed, category, context bytes) picks a
;         rank in the tier.
; Trainers: RANDOM by (class, number, party slot).
; Items: item balls by (map, object), hidden items by (map, index).

DEF RANDO_TIER_SIZE EQU 16
DEF RANDO_TOP_TIER EQU (NUM_POKEMON - 1) & -RANDO_TIER_SIZE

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
	ld a, [wCurPartySpecies]
	ld d, a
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
	ld d, a
	ld a, [wRandomizerOptions]
	and RANDO_WILD_MASK
	cp RANDO_WILD_SAME
	ld a, d
	jr z, RandoSameSpecies
	ld a, [wCurMap]
	ld b, a
	ld a, RANDO_HASH_WILD
	; fallthrough

; d = species, a = category, b and c = context -> a = species from d's tier
RandoHashSpecies:
	push de
	call RandoHash
	pop de
	push hl
	ld a, d
	call RandoTier
	pop hl
.retry
	ld a, l
	call RandoModC
	add b
	push hl
	call RandoRankToDex
	pop hl
	call RandoAllowed
	jr nc, RandoDexToIndex
	call RandoXorshift
	jr .retry

; a = species -> a = species, the same replacement everywhere
RandoSameSpecies:
	call RandoTier
.again
	; A < size and coprime to it: odd for 16, 1-6 for the top tier's 7
	ld a, [wRandomizerSeed]
	bit 4, c
	jr z, .top
	and RANDO_TIER_SIZE - 1
	or 1
	jr .gotA
.top
	cp 6
	jr c, .mod6
	sub 6
	jr .top
.mod6
	inc a
.gotA
	ld d, a
	; B, varied by tier
	ld a, [wRandomizerSeed + 1]
	add b
	call RandoModC
	; p' = (A * p + B) mod size
	inc e
.mul
	dec e
	jr z, .gotRank
	add d
	call RandoModC
	jr .mul
.gotRank
	ld e, a
	add b
	call RandoRankToDex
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

; a = dex -> carry if not allowed (a legendary, unless they're on);
; preserves bc, de, hl
RandoAllowed:
	push hl
	push bc
	ld b, a
	ld a, [wRandomizerOptions]
	bit B_RANDO_LEGENDARIES, a
	jr nz, .ok
	ld hl, RandoLegendaries
.check
	ld a, [hli]
	and a
	jr z, .ok
	cp b
	jr nz, .check
	ld a, b
	pop bc
	pop hl
	scf
	ret
.ok
	ld a, b
	pop bc
	pop hl
	and a ; carry clear
	ret

RandoLegendaries:
	db DEX_ARTICUNO, DEX_ZAPDOS, DEX_MOLTRES, DEX_MEWTWO, DEX_MEW, 0

; a = species -> b = its tier's first rank, c = tier size, e = rank in tier
RandoTier:
	call RandoIndexToDex
	dec a
	ld c, a
	ld b, 0
	ld hl, RandoBSTRank
	add hl, bc
	ld a, [hl]
	ld e, a
	and -RANDO_TIER_SIZE
	ld b, a
	ld a, e
	and RANDO_TIER_SIZE - 1
	ld e, a
	ld c, RANDO_TIER_SIZE
	ld a, b
	cp RANDO_TOP_TIER
	ret c
	ld c, NUM_POKEMON - RANDO_TOP_TIER
	ret

; a = rank -> a = dex
RandoRankToDex:
	ld hl, RandoByBST
	add l
	ld l, a
	jr nc, .noCarry
	inc h
.noCarry
	ld a, [hl]
	ret

; a mod c
RandoModC:
	cp c
	ret c
	sub c
	jr RandoModC

INCLUDE "data/randomizer/bst_tiers.asm"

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
