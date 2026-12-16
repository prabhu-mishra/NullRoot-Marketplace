# NullRoot-Marketplace

Themes, wallpapers, plugins and widgets for [NullRoot-Shell](https://github.com/prabhu-mishra/NullRoot-Shell).

NullRoot ships small. Everything extra lives here, and you take only what you like:
open **Settings → Marketplace** in NullRoot (1.19 or newer), pick something, press **Install**.
Everything you install can be removed again from the same page (it goes to the Trash).

## What's here

| Kind | Installs to | Then |
|---|---|---|
| Theme | `~/.config/nullroot/themes/<id>` | Settings → Appearance → Themes, or **Use it** on its card |
| Wallpaper | `~/Pictures/Wallpapers/` | the wallpaper picker (Super + Shift + W) |
| Plugin | `~/.config/nullroot/plugins/<id>` | switch it on in Settings → Plugins |
| Widget | `~/.config/nullroot/plugins/<id>` | switch it on in Settings → Plugins, then add it from the widget gallery |

From a terminal: `python3 ~/NullRoot-Shell/scripts/market.py fetch`, then `install <id>` or `remove <id>`.

## How it stays small and safe

- **Big files are not in git.** Wallpapers are attached to a [release](../../releases) and checked
  against their sha256 when you download them. Only a small preview lives in the repo.
- **Only the folder you install is downloaded**, not the whole repo.
- **Items from other repos are pinned** to one commit, so they can't change after they were reviewed.
- **Every plugin and widget is read before it's merged.** They run code on your computer, so the
  shell asks once more before installing one.

## Add yours

1. Fork this repo and make a folder `items/<themes|wallpapers|plugins|widgets>/<your-id>/`
   (`id`: lowercase letters, digits and `-`).
2. Put an `item.json` in it:

   ```json
   {
     "id": "my-theme",
     "kind": "theme",
     "name": "My Theme",
     "author": "you",
     "version": "1.0.0",
     "license": "CC-BY-4.0",
     "description": "One or two lines about it.",
     "tags": ["dark"],
     "preview": "items/themes/my-theme/preview.jpg",
     "source": { "path": "items/themes/my-theme" }
   }
   ```

   - **Theme:** the folder also has `theme.json` (`name`, `dark`, `seed`, `scheme`, `font`,
     `rounding`, `wallpaper`) and its wallpaper as a JPG (about 2560 px wide is plenty).
   - **Plugin / widget:** the folder is the plugin, with its `plugin.json`
     (see `plugins/template` in NullRoot-Shell). Or keep it in your own repo and use
     `"source": { "repo": "https://github.com/you/your-plugin", "ref": "<full commit hash>" }`.
     Popups that open from the bar use `BarPopup`, so Esc or a click anywhere else closes them
     (the check refuses `PopupWindow` and `HyprlandFocusGrab`; mark a hover tip with `// hover tip`).
   - **Wallpaper:** only `item.json` and `preview.jpg` (640 px). Attach the full picture to your
     pull request; it's added to a release and the item points at it with
     `"source": { "url": "…", "sha256": "…", "file": "name.png" }`.
3. Run `python3 tools/build.py --check`, then open a pull request.

**Rules:** only things you made or that are under a free licence that allows sharing
(say which in `license`). No fan art or pictures you found online, no AI copies of other
artists' work, and no plugins that send your data anywhere without saying so.

## Licence

The marketplace code (`tools/`) is MIT. Each item has its own licence, shown on its card and in its `item.json`.
