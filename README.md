# Omarchy Breakout

A full-screen, playable Breakout for the [Omarchy](https://omarchy.org/)
desktop — as an [Omarchy Quattro](https://github.com/basecamp/omarchy) shell
plugin.

Instead of a plain grid, **the wall of bricks spells out an Omarchy word**.
Every level is a different word, rendered as bricks in a 5x7 bitmap font:

```
OMARCHY  LINUX  TUX*  NEOVIM  BTOP  LAZYGIT  OPENCODE  HYPRLAND
TERMINAL  LAZYDOCKER  STARSHIP  FASTFETCH  QUICKSHELL  PENGUIN  BREAKOUT
```

(*) The TUX level is a pixel-art penguin wall instead of letters.

![Omarchy Breakout](screenshot.png)

Built entirely in QML as an Omarchy shell plugin (kind: `panel` +
`bar-widget`) — no separate game binary, it runs inside `omarchy-shell`
using Quickshell, with retro synthesized sound effects (WAVs) and a custom
lightweight particle system for every collision.

## Features

- 15 levels, one Omarchy word each, each with its own color identity
- Ball physics with angle-based paddle control, speed ramp-up, classic 1-hit bricks
- Particle bursts on brick breaks, wall sparks, paddle puffs, death bursts,
  and a fireworks finale on victory
- Retro sound effects (paddle, brick pitches, wall, launch, life lost, level
  clear, extra life, game over, victory)
- Score, lives, persistent high score, extra life every 10,000 points
- Pixel-art rendering throughout (5x7 bitmap font scaled for chunky text)
- Mouse or keyboard control, pause (P), restart level (R), exit (Esc)
- Multi-monitor: one independent game per screen
- Runs inside the Omarchy shell — no external dependencies beyond the
  standard Qt/Quickshell stack

## Installation

The plugin lives in `~/.config/omarchy/plugins/<id>/`. Either symlink or copy
the project:

```bash
# symlink (keeps one source of truth)
ln -s "$(pwd)/omarchy-breakout" ~/.config/omarchy/plugins/local.breakout

# or copy
cp -r omarchy-breakout ~/.config/omarchy/plugins/local.breakout
```

Then tell the shell to re-scan plugins:

```bash
omarchy-shell shell rescanPlugins
```

Add the bar button (edit `~/.config/omarchy/shell.json`, `bar.layout.right`):

```json
{ "id": "local.breakout" }
```

Add a keybinding (edit `~/.config/hypr/bindings.lua`):

```lua
o.bind("SUPER + ALT + G", "Omarchy Breakout", "omarchy-shell shell toggle local.breakout")
```

If the bar/panel don't pick up new code, clear the QML cache and restart the
shell (standard for Quickshell component changes):

```bash
rm -rf ~/.cache/quickshell/qmlcache
omarchy restart shell
```

## Playing

| Action | Input |
|--------|-------|
| Start / launch ball | Space or click |
| Move paddle | Mouse, or Left/Right (A/D) |
| Pause | P |
| Restart level | R |
| Exit | Esc or right-click |

## IPC

The plugin registers the `breakout` IPC target on the shell:

```bash
omarchy-shell breakout toggle     # open/close the game
omarchy-shell breakout start      # start a fresh game
omarchy-shell breakout launch     # serve the ball
omarchy-shell breakout restart    # restart the current level
omarchy-shell breakout debug      # JSON game state (handy for debugging)
```

## Project layout

```
manifest.json        # Omarchy plugin manifest (panel + bar-widget)
Breakout.qml         # plugin entry point, per-screen PanelWindows
Game.qml             # the game: physics, bricks, particles, HUD, states
PixelText.qml        # pixel text renderer (5x7 bitmap font)
PixelFont.js         # bitmap font, Tux pixel art, level definitions
Particle.qml         # particle component (driven by the game loop)
BarWidget.qml        # bar button that launches the game
sounds/*.wav         # retro synthesized sound effects
generate-sounds.py   # regenerates the WAVs (pure stdlib Python)
```

The sounds are generated, not recorded: `python3 generate-sounds.py` rebuilds
`sounds/` from scratch.

## License

MIT — see [LICENSE](LICENSE).