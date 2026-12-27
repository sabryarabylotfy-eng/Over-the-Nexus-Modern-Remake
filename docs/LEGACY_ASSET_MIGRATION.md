# Local legacy card assets

This project is a personal, offline fan remake. The legacy repository is a read-only source for local migration; never edit, delete, rename, or move anything in it.

## Why these files are local-only

The modern project repository is currently public. Card scans and game-derived artwork should therefore **not** be committed to it. The import destination is ignored by Git:

`assets/local_legacy/`

This keeps the files available to the local Godot project while preventing accidental publication through this repository.

## Import on Windows

1. Keep a local checkout of the legacy `over-the-nexus-remake` repository.
2. Open PowerShell in the modern project's root folder.
3. Run:

```powershell
.\tools\import_legacy_assets.ps1 -LegacyRepositoryPath "D:\Games\over-the-nexus-remake"
```

The script copies only:
- `app/assets/cards/*.jpg` into `assets/local_legacy/cards/`
- `app/assets/cardback.png`
- `app/decks/*.ydk`
- `app/public/decks.json`
- `app/public/demo-cards.json` (small legacy demo metadata set with card IDs, names, ATK/DEF, levels, types, and text)

It never overwrites a destination file that already exists and never writes to the legacy repository. Re-run it safely to pick up newly added files.

## Inventory observed in the legacy repository

- 4,058 JPG card images under `app/assets/cards/`
- `app/assets/cardback.png`
- `app/decks/human.ydk`
- `app/decks/ai.ydk`
- `app/public/decks.json`

This is an inventory, not a claim that every image or deck is from Tag Force or cleared for redistribution. The assets remain local to the user's personal installation.

## Runtime use

Godot can load the imported images from `res://assets/local_legacy/cards/<card-id>.jpg`. Keep card identity separate from image paths: card IDs are stable keys, while display names, stats, and effect rules must come from the duel engine's card database/scripts when integrated.
