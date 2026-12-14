# OmaNotes

A quick-note scratchpad for [Omarchy](https://omarchy.org/) that opens under its
bar icon and remembers where you place it. Toggle it with a keybind or left/right
click on the bar icon, type, close — your text is still there next time.

![OmaNotes open over a Tokyo Night desktop](screenshots/hero.jpg)

## Features

- Notes autosave to disk as you type (debounced, and flushed on close).
- Rich text: bold (`Ctrl+B`), italic (`Ctrl+I`), underline (`Ctrl+U`), and font size (`Ctrl+=`/`Ctrl+-`) via the in-panel toolbar or keyboard shortcuts.
- Opens anchored under its bar icon on whichever edge the Omarchy bar is docked to (`top`/`bottom`/`left`/`right`).
- Right-click and drag anywhere on the note card to move it freely across the screen; use **Restore position** in settings to re-dock under the bar icon.
- Drag any of the 8 edges or corners to resize, plus width/height steppers in settings.
- Configurable note background color and in-panel keybind recorder.
- Monochrome note icon in the bar that toggles the scratchpad on left or right click.
- **Pin button**: keeps the panel open while using other windows.

## Screenshots

Settings live behind the gear; the bar icon stays monochrome like the rest of
the bar. Screenshots use Omarchy's Tokyo Night theme.

![Settings panel](screenshots/settings.jpg)

![The OmaNotes icon in the bar](screenshots/bar.png)

## Install

```
omarchy plugin add https://github.com/thepathless/omanotes.git --enable
```

Add the bar icon (optional):

```
omarchy bar put omanotes --section right
```

Add a keybind, e.g. in `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + R", "Toggle OmaNotes", "omarchy-shell shell toggle omanotes")
```

## State files

- `~/.local/state/omarchy/omanotes/notes.txt` — your notes (rich text).
- `~/.local/state/omarchy/omanotes/settings.json` — font size, position, keybind, size, background color.

## License

MIT — see [LICENSE](LICENSE).
