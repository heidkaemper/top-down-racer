# Voxel Racer

A top-down couch racer for the family: voxel cars, up to four players in split screen, bots, items and paint cannons. In-game texts are German.

**Play in the browser:** https://heidkaemper.github.io/top-down-racer/
(quick preview with reduced graphics; the native version runs best)

## Tech stack

- [Godot 4.7.2](https://godotengine.org/), GDScript, Forward+ renderer
- Web preview: Godot web export (WebGL), deployed to GitHub Pages

## Run natively

1. Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) (standard, not .NET).
2. Clone the repo and run:
   ```bash
   godot --path game
   ```
   Or open `game/project.godot` in the Godot editor and press F5.

## Controls

One player can use the keyboard; with more players everyone needs a gamepad.

| | Keyboard | Gamepad |
|---|---|---|
| Throttle / brake | W / S or ↑ / ↓ | right / left trigger |
| Steer | A / D or ← / → | left stick or d-pad |
| Paint cannon | Space | A |
| Item | E | B |
| Drift | Shift | right shoulder |
| Pause | Esc | Start |

## Credits

Music and sound effects by MintoDog, Adiutorium, Kenney, Scribe, qubodup, audible-edge and artisticdude, mostly CC0, some CC-BY 3.0. Details: [CREDITS.md](CREDITS.md).
