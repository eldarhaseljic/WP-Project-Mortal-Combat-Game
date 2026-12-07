# Mortal Kombat (Lite) — iPhone port

Single-player (vs AI), iPhone-only, landscape. Swift + SpriteKit, ported from the Windows (Win32/GDI) game in [`../windows`](../windows).

## Build

```bash
brew install xcodegen          # once
cd ios
xcodegen generate              # creates MortalKombatLite.xcodeproj from project.yml
open MortalKombatLite.xcodeproj
```

Set your signing team in Xcode, pick an iPhone simulator/device, and run.

## Layout

| Path | What |
| --- | --- |
| `Sources/App` | SwiftUI entry point + `SKView` host |
| `Sources/Game` | Fighter state machine, AI, scenes (menu / fight), touch controls, sprite/move data |
| `Sources/Engine` | Texture/sprite-sheet loading, audio |
| `GameAssets` | Converted assets (transparent PNG sprite sheets, JPEG arenas/menus, AAC audio) |
| `Tools/ConvertAssets.swift` | Regenerates the PNG/JPEG assets from the original BMPs |
| `MortalKombatLiteTests` | Unit tests (sprite data, fighter state machine, AI) |

## Regenerating assets

The Windows game draws sprites from a `*_black.bmp` + `*_white.bmp` pair (SRCPAINT/SRCAND blits). The tool merges each pair into one PNG with real alpha:

```bash
swiftc -O Tools/ConvertAssets.swift -o /tmp/convert_assets
/tmp/convert_assets "$PWD/../windows" "$PWD/GameAssets"
for f in ../windows/sounds/*.wav; do afconvert -f m4af -d aac -b 96000 "$f" "GameAssets/Sounds/$(basename "$f" .wav).m4a"; done
```

## Port notes

- Game rules/timings come straight from the original: 25 ticks/s, 100 HP, 3 damage per hit (1 if blocked), 130 px melee range, 90 s round, per-move hit frames, stun/knock-down reactions.
- The human is always the left fighter (original "player one" sheets); the AI picks a random fighter and uses the "player two" sheets.
- Controls: ◀ ▶ walk; COMBO / PUNCH / KICK / KNEE / FLY / BLOCK map to the original Q W E R T S keys.
- The title screen's "EXIT" button cycles AI difficulty (Easy / Normal / Hard) instead — iOS apps don't quit themselves.
- Not ported: the walking "hover" dust effect and the unused `warrior_win` sheets.
