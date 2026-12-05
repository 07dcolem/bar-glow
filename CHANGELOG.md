# Changelog

## 1.4.7

- When Follow wallpaper or Auto contrast is on and ImageMagick is not at
  `/usr/bin/magick`, the panel names the imagemagick package. Other
  wallpaper failures still say the wallpaper could not be read.
- When Warm with night light is on and hyprsunset is not at
  `/usr/bin/hyprsunset`, the panel names the hyprsunset package. The glow
  is not warmed.

## 1.4.6

- The bar logo is a little larger so it matches neighboring icons, and
  the bands are slightly thicker at bar size. The panel glyph is unchanged.

## 1.4.5

- The bar chip and the panel hero draw the logo glyph: a bar pill with
  three fading bands. On the bar the glyph uses the bar foreground, or
  the glow color when Tint the bar icon is on. In the panel it uses the
  theme accent.
- README and logo packaging: logo files under `assets/`, the settings
  screenshot at `assets/screenshot.png`, and the marketplace card at
  `preview.png`.

## 1.4.4

- Addresses the Omarchy 4.6 issues that left the bar with no glow. The
  shell no longer ships `qs.Ui.ScreenMoveRemap`. Naming it kept the
  service from loading, so no wash was drawn. Hyprland 0.57 moves the
  layer with the monitor, so the wash stays mapped.

## 1.4.3

- Wallpaper sampling admits a bounded still before ImageMagick runs. The
  file has to be a regular non-symlink of at most 64MiB whose header is
  JPEG, PNG, GIF, BMP, TIFF, or WEBP. A video never reaches the decoder.
  ImageMagick reads a private copy of those bytes, and delegate programs
  are not on PATH.

## 1.4.2

- Wallpaper sampling caps ImageMagick's disk cache at 512MiB, refuses an
  image wider or taller than 16384 px, and accepts one frame. A second
  frame is refused before the average is read.

## 1.4.1

- Theme colors are read as `Commons.Color`. Qt 6.12's `QtQuick.Color`
  singleton was shadowing the bare `Color` name, so the wash, glyphs, and
  settings panel lost the Omarchy palette.

## 1.4.0

- Hide in clear mode, off by default. While it is on, the wash is not
  drawn when the bar background is clear. The saved on/off value stays,
  and the glyph color stays. Glassy and opaque still show the glow.
  The switch is the first row under Reading, above Auto contrast.
- Saved looks do not store this switch. Save current look still stores
  colors, opacity, bloom, and the look toggles.
- README rewritten: one settings table, the shell.json keys, and a
  shorter install, remove, and confirm path.

## 1.3.1

- Preset names and hex codes are typed into a plain line that exists only
  while that row is open. The line does not read the clipboard. Paste is
  not available there; type the name or the hex code.

## 1.3.0

- Settings panel matches the quiet KeyboardPanel rhythm. Glow and glyph
  colors are compact rows (live swatch, hex, a few theme presets). The
  full saturation field opens in a nested card on that row. Escape or a
  click on the rest of the panel closes only the card.
- A faint background tint behind the controls follows the glow and glyph
  colors, and brightens briefly when a setting or color changes.
- Built-in looks: Subtle wash, Strong contrast, Accent only, and Theme
  only. Save current look stores up to eight named presets on the plugin
  entry. `x` removes the saved preset under the cursor.
- Sample under bar reads the wallpaper strip behind the bar (ImageMagick
  `identify`, then a crop) and sets the glow plus a contrasting glyph.
  Follow wallpaper, nested under that action, repeats the sample when the
  wallpaper changes.
- Auto contrast, night-light warmth, and bar-icon tint are off by default.
  Auto contrast and night light adjust the live glow without rewriting the
  saved hue. Theme changes crossfade the wash over 420ms.
- While the panel is open, `-` and `=` nudge opacity. Arrows move, Enter
  activates, Escape closes. Undo steps back through changes made since
  the panel opened. Ctrl+Z does the same. That history is not kept after
  the panel closes.

## 1.2.5

- Settings open without the bar icon. Matt Rich's overlay request in
  [#1](https://github.com/07dcolem/bar-glow/pull/1) shaped this update.
  The plugin is also an `overlay`, so hiding the chip and leaving
  `bar-glow` enabled still opens the panel with
  `omarchy-shell shell toggle bar-glow` or `omarchy-shell bar-glow toggle`.
  Those commands use the existing top-left fallback. Clicking the chip,
  when it is on the bar, still anchors the panel to the icon.
- With the chip on the bar, settings are still written only to that bar
  entry. With the chip hidden, they are written to the `plugins[]` entry.
  The service reads `shell.json`, so either place reaches the glow.
- Glyph color is owned by the glow service. Hiding the chip keeps the
  forced color, including theme-follow. The previous bar text color comes
  back when the glow is off, force-glyphs is off, or the plugin is removed
  or disabled.

## 1.2.4

- The on/off switch, theme-follow, and glyph toggle update the glow and bar
  glyphs on the click. Settings are read from the shell's published bar
  config and written with `updateEntryInline`.
- Glyph color overrides `bar.text` in the theme shell values, so the bar's
  own color binding stays intact. Assigning `Color.bar.text` had broken that
  binding until the shell was restarted.
- Panel open/close IPC goes through the plugin shell's `summon` / `hide` /
  `toggle`.
- Glow and glyph colors use a saturation/value field and a hue bar. Hex is
  still there for an exact value.

## 1.2.3

- Panel IPC (`toggle` / `open` / `close`) lives on the service so it is not
  stolen by a second `IpcHandler` on the same `bar-glow` target.
- Settings persist only to the bar layout when the chip is on the bar, so
  `omarchy plugin remove` does not leave a leftover `plugins[]` entry.

## 1.2.2

- Public packaging: author `07dcolem`, copyright Dylan Coleman, install URL,
  and an explicit no-warranty notice. Plugin behavior unchanged.

## 1.2.1

- Plugin id is `bar-glow` (no personal namespace). IPC target is `bar-glow`.

## 1.2.0

- Settings panel on the bar (Omarchy `KeyboardPanel`): opacity, bloom, glow
  color, glyph color, and a force-glyph toggle.
- **Use theme colors** button plus `followTheme`, so glow and glyphs track
  the active Omarchy theme.
- HSV + hex color pickers with presets.
- Service reads settings from `bar.layout` or `plugins[]`.

## 1.1.0

- Replaced the inner-edge drop shadow with a full-width glow behind the bar.
- Forced white glyphs so the glow stays readable on any wallpaper.

## 1.0.0

- Initial inner-edge drop shadow service.
