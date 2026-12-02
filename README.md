# Pokémon Yellow [![Build Status][ci-badge]][ci]

This is a disassembly of Pokémon Yellow.

It builds the following ROMs:

- Pokemon Yellow (UE) [C][!].gbc  `sha1: cc7d03262ebfaf2f06772c1a480c7d9d5f4a38e1`
- YELLMONS.GB (debug build) `sha1: d44e96eddfbdad633cbe4e6e64915e9e198974b0`
- Dmgapse0.h08.patch `sha1: f3346a5559d52c296b8feab0cdbbfb0e250ac161`

To set up the repository, see [**INSTALL.md**](INSTALL.md).


Credits
====
`KEP=1` builds include content from the [Kanto Expansion Pak](https://github.com/MementoMartha/kep-hack) (KEP). KEP allows reuse **so long as credit is given, to the hack and those who worked on what is reused**, and urges that projects using its content stay open source. KEP's full credits are in [its README](https://github.com/MementoMartha/kep-hack#credits).

Reused from KEP so far: the Dark, Steel and Fairy types with KEP's type chart, and KEP's 22 new moves (`tools/kep_import.py`).

* Plague von Karma - Creator and director of KEP, developer.
* Memento Martha / Martha's Against Humanity - KEP developer, Pokémon implementation.
* Ema Skye - KEP developer.
* Shellnuts - The SW97 type chart suggestion behind KEP's type matchups.
* Vortiene/Vortyne - Move animations from pureRGB, reused by KEP.
* wrulfy - Move animation improvements from Carmine Red, reused by KEP.
* pret et al - The Pokémon Red and Blue disassembly KEP is built on.

The battle EXP bar (`EXP_BAR=1`) is adapted from others' work:

* DannyE33 - The EXP bar code, from the [pret/pokered wiki tutorial](https://github.com/pret/pokered/wiki/In%E2%80%90battle-EXP-bar).
* SoupPotato - EXP bar code, as credited by KEP.
* jojobear13 (Shin Pokémon) - The level-cap and fainted-mon checks for the bar's animation.

KEP's Pokémon sprites, when imported, need direct credit: Albatross and Memento Martha for KEP's sprites, and the Helix Chamber spriters (RacieBeep & Orchid) as listed in KEP's credits.


## See also

- [**Wiki**][wiki] (includes [tutorials][tutorials])
- [**Symbols**][symbols]
- [**Tools**][tools]

You can find us on [Discord (pret, #pokered)](https://discord.gg/d5dubZ3).

For other pret projects, see [pret.github.io](https://pret.github.io/).

[wiki]: https://github.com/pret/pokeyellow/wiki
[tutorials]: https://github.com/pret/pokeyellow/wiki/Tutorials
[symbols]: https://github.com/pret/pokeyellow/tree/symbols
[tools]: https://github.com/pret/gb-asm-tools
[ci]: https://github.com/pret/pokeyellow/actions
[ci-badge]: https://github.com/pret/pokeyellow/actions/workflows/main.yml/badge.svg
