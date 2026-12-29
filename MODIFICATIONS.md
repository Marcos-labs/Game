# Modified version

This is an **unofficial mobile port** of *Dead Reckoning — The Detour: Cascade Exclusion Zone*
by **Koundinya-Git** (https://github.com/KoundinyaG-7313/Dead_Reckoning), GPL-3.0 with the
additional terms in `NOTICE`. It is not an official release and is not endorsed by the author.

Changes by Marcos-labs, December 2026:

- Touch controls (`scripts/mobile/`), shown only on phones.
- Android graphics profile: Mobile renderer, lower render scale, shorter draw distance,
  simplified vegetation and rock meshes, fewer ground clutter instances, one sapling model left out.
- Textures limited to 512 px at build time (`tools/mobile_prepare.py`); source assets unchanged.
- Original-work credit on the title screen.
- Android export preset and release workflow.
