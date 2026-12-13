# Side Browse (left sidebar web page)

Right-clicking the tab pill in the left sidebar (e.g. "Intelligence") switches the
sidebar to **Side Browse**, which shows a web page full-frame. Right-click the
pill again to go back. The header row has a refresh button on the left and an
edit button on the right.

## Manage the sites

Click the pencil (top right) to open the **Web links** grid. Each tile is a site;
click it to show that site in the sidebar, click the small pencil on a tile to
edit it, or use **Add site** (`+`) to create one. The dialog has `Name`, `URL`,
`Cancel` and `Save changes` (plus `Remove` when editing). Everything is stored in
`~/.config/illogical-impulse/config.json`:

```json
"sidebar": {
    "portfolio": {
        "sites": [
            { "name": "Portfolio", "url": "https://your-portfolio.example" },
            { "name": "X", "url": "https://x.com" }
        ],
        "current": 0,
        "zoom": 1,
        "unloadOnClose": true
    }
}
```

The JSON key is still `portfolio` for backwards compatibility; the UI and code
call the feature **Side Browse**.

- `current` — index of the site shown in the sidebar.
- `zoom` — optional, 1 = 100%.
- `unloadOnClose` — default `true`. Destroys the embedded browser when Side Browse
  is not on screen (see memory below). Set `false` to keep it alive for instant
  reopening, at the cost of keeping the browser memory allocated.

Changes apply immediately, no restart needed. Sites configured with the older
single `url` key are migrated into `sites` the first time the page opens, and
`url` is cleared.

Web logins survive restarts: the embedded browser uses the persistent
`portfolio` profile in `~/.local/share/quickshell/QtWebEngine/portfolio`.

## Memory behaviour

The sidebar uses QtWebEngine (Chromium), so a loaded page costs one Chromium-tab
worth of memory. Measured here (PSS, software rendering, 3 quiet states):

| State | WebEngine children | `qs` itself |
| --- | --- | --- |
| Never opened | none | ~890 MiB |
| Portfolio page visible | ~400 MiB (renderer ~330 MiB) | — |
| X visible | ~390 MiB | — |
| Left Side Browse / sidebar closed (`unloadOnClose: true`) | ~100 MiB (zygotes only; renderer and audio utility are gone) | ~1040 MiB (WebEngine core stays mapped) |

So unloading really does destroy the page's renderer on every site switch, tab
switch and sidebar close. Compared to leaving the page loaded, that frees
~200–300 MiB; ~100–150 MiB of Chromium code and zygotes stay inside `qs` until
the shell restarts. Reopening/reloading takes a few seconds because the page has
to be fetched again.

Switching between sites destroys the previous web view before the new one is
created, so only the site you are looking at has a renderer. If you prefer
instant switching, set `sidebar.portfolio.unloadOnClose` to `false` (the view is
then kept alive while the sidebar is hidden; switching sites still replaces it).

## How it is wired

| Piece | Path |
| --- | --- |
| Sidebar (master copy) | `~/.config/hypr/custom/shell-ii/modules/ii/sidebarLeft/` |
| Page + web view | `.../sidebarLeft/sideBrowse/SideBrowsePage.qml` |
| Site grid | `.../sidebarLeft/sideBrowse/SideBrowseSiteGrid.qml` |
| Add/edit dialog | `.../sidebarLeft/sideBrowse/SideBrowseSiteEditor.qml` |
| Header refresh/edit buttons | `.../sidebarLeft/SidebarLeftContent.qml` |
| Right-click plumbing | `.../modules/common/widgets/ToolbarTabBar.qml` |
| Deployed copy (regenerated) | `~/.config/quickshell/ii/` |
| Settings | `~/.config/illogical-impulse/config.json` (`sidebar.portfolio`) |
| Chromium argv shim | `~/.config/hypr/custom/lib/libqsargs.so` (source + build script next to it) |
| `qs` wrapper that enables the shim | `~/.local/bin/qs` |

The rest of the folder is grouped by feature: `aiChat/`, `anime/`,
`translator/`, `sideBrowse/`, and `shared/` for widgets used by more than one
page. The two top-level files are the sidebar shell (`SidebarLeft.qml`) and its
content host (`SidebarLeftContent.qml`).

Quickshell constructs `QGuiApplication` with `argc = 0`, which makes QtWebEngine
abort ("Argument list is empty"). The `qs` wrapper preloads `libqsargs.so`, which
restores a valid argument list. Without the wrapper the whole shell would crash
the first time the page loads.

Also: do not set `WebEngineView.backgroundColor` in `SideBrowsePage.qml`.
QtWebEngine 6.14 + Quickshell segfaults (SIGTRAP in
`WebContentsAdapter::initialize`) when it is assigned a QML color.

And never assign `WebEngineView.url` directly (for example when handling a new
window request): that breaks the `url:` binding and switching sites silently
stops working. The view is created inside a `Loader`; the loader is deactivated
to release the renderer.

## Dev loop

```sh
~/.config/hypr/custom/scripts/shell-dev.sh deploy    # master -> live (hot reload)
~/.config/hypr/custom/scripts/shell-dev.sh restart   # hard restart
~/.config/hypr/custom/scripts/shell-dev.sh save "msg"
```

Edit files in `~/.config/hypr/custom/shell-ii`, never in `~/.config/quickshell/ii`
(the dots-hyprland updater syncs that directory with `rsync --delete`).

## Other ways to toggle it

- Keybind target: `hyprctl dispatch global quickshell:sidebarLeftPortfolioToggle`
- IPC: `qs -c ii ipc call sidebarLeft sideBrowseToggle`
  (legacy alias: `... ipc call sidebarLeft portfolioToggle`)

## After every dots-hyprland update (`git pull && ./install.sh`)

The installer replaces `~/.config/quickshell/ii` wholesale (`rsync --delete`), so
your changes disappear from the live copy. `~/.config/hypr/custom` (this master
repo, the shim) and `~/.config/illogical-impulse/config.json` are kept.

Do **not** run `deploy` right after an update: master is a full snapshot of the
old upstream, so deploying would silently roll back the update. Instead:

```sh
# 1. only if Qt / qt6-webengine / quickshell packages changed
~/.config/hypr/custom/scripts/build-qs-shim.sh

# 2. record the new upstream, then replay your commits on top
~/.config/hypr/custom/scripts/shell-dev.sh rebase

# 3. pick up the result
~/.config/hypr/custom/scripts/shell-dev.sh restart
```

`rebase` copies the freshly installed `quickshell/ii` into the `upstream` branch
and rebases the `local` branch (your changes) onto it. If upstream touched the
same lines, it stops with a conflict in one of:

- `modules/common/widgets/ToolbarTabBar.qml` (`tabRightClicked` signal + `altAction`)
- `modules/ii/sidebarLeft/SidebarLeftContent.qml` (state, header buttons, imports, Loader)
- `modules/ii/sidebarLeft/SidebarLeft.qml` (IPC + global shortcut)
- `modules/common/Config.qml` (`sidebar.portfolio`)
- `modules/ii/sidebarLeft/sideBrowse/` (new folder, usually conflict-free)
- `modules/ii/sidebarLeft/shared/` (moved widgets; upstream may add files next to the old paths)

Keep both sides (new upstream + the Side Browse hunks), then:

```sh
git -C ~/.config/hypr/custom/shell-ii add -A
git -C ~/.config/hypr/custom/shell-ii rebase --continue
~/.config/hypr/custom/scripts/shell-dev.sh deploy
```

Finally verify: right-click the tab pill, "Side Browse" loads, shell stays alive,
and switching tabs or sites drops the old renderer (`ps -eo args | grep
'[Q]tWebEngineProcess'`). The three things that must still exist afterwards:

1. `~/.config/hypr/custom/lib/libqsargs.so`
2. `~/.local/bin/qs` (wrapper, must stay ahead of `/usr/bin/qs` in `PATH`)
3. `"sidebar": { "portfolio": { "sites": [...], "current": ..., "unloadOnClose": true } }`
   in `~/.config/illogical-impulse/config.json`

## If the page stops working after a dots/Qt update

1. Rebuild the shim: `~/.config/hypr/custom/scripts/build-qs-shim.sh`
2. `~/.config/hypr/custom/scripts/shell-dev.sh deploy`
3. Check `qs -c ii ipc show` still lists `sidebarLeft sideBrowseToggle`.

If the shell ever dies on opening the page, start it without Side Browse
(`GlobalStates.sidebarLeftOpen` stays open on the normal tab) or temporarily empty
`sidebar.portfolio.sites` in `config.json`.

Some heavy sites (X in particular) can stay on their own loading splash for a
long time under QtWebEngine's software rendering, even though the process is
alive and its JavaScript is running ("Failed to create WebGPU Context Provider"
in the log). That is the site's app shell, not the sidebar. A static site such as
a portfolio loads normally; a Chromium-based browser with GPU acceleration does
not have this problem.

