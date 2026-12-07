# Sidewing

Sidewing is a GTK4 desktop bar for elementary OS-style multi-monitor setups. It runs local executable plugins, parses [xbar-style](https://github.com/matryer/xbar) output, and renders the result in a slim bar window on a selected display.

Current target:

- elementary OS 8 / Linux desktop environments with X11
- GTK4 + Vala
- local, unsandboxed script plugins

Sidewing discovers and runs plugins, schedules refreshes from xbar-style filenames, renders a translucent bar, and opens per-plugin popover menus with a built-in variables editor. See [Current Limitations](#current-limitations) for scope boundaries.

<img width="392" height="223" alt="image" src="https://github.com/user-attachments/assets/87284b40-2c1b-46ac-b92a-f8b047667c72" />



## What It Does

- Scans a plugins directory for executable files with xbar-style refresh intervals such as `clock.5s.sh` or `disk.1m.py`
- Runs each plugin on its own refresh schedule
- Shows the pre-`---` lines as the bar label, one after another when there are several
- Uses lines after `---` as menu items
- Supports menu separators, disabled items, basic nested indentation, `href=...`, `shell=...`, `paramN=...`, `refresh=true`, `length=...`, and, on bar titles, `icon=...` and `color=warning|error`
- Adds a right-aligned app menu with plugin-folder, desktop-entry, autostart, reserve-space, and refresh-all actions
- Seeds the user plugin directory with bundled example plugins on first launch
- Prefers a non-primary monitor and falls back to the primary monitor if needed
- Uses a Wingpanel-inspired translucent bar that becomes opaque when the selected monitor has a maximized window
- Dismisses open plugin menus when the bar loses focus so popovers do not linger on X11
- Extends plugin and settings button hit targets to the top edge of the bar for easier pointer access

## Current Limitations

The implementation is narrower than the long-term spec.

- The bar window is X11 only; on Wayland, plugin titles and menus appear in wingpanel through the Sidewing indicator (see [Display mode](#display-mode))
- Unsupported xbar metadata is ignored
- Maximized-window tracking, focus-loss menu dismissal, and reserve-space behavior are implemented for X11 only

## Install

Prebuilt artifacts are attached to each [GitHub Release](https://github.com/svandragt/sidewing/releases).

### elementary OS / Ubuntu / Debian

Download the latest `.deb` and install it (apt resolves the runtime libs):

```sh
sudo apt install ./sidewing_*.deb
```

### Other Linux (Flatpak)

Download `sidewing.flatpak` and run:

```sh
flatpak install --user sidewing.flatpak
flatpak run com.vandragt.sidewing
```

The Flatpak uses `--filesystem=host` and `--share=network` so plugin scripts can read host files and reach the network — Sidewing's plugin model is incompatible with a strict sandbox.

### From source

See [Build Requirements](#build-requirements) and [Build](#build) below.

## Build Requirements

You need:

- `meson`
- `ninja`
- `valac`
- GTK4 development files
- `gtk4-x11`
- `glib-2.0`
- `gio-2.0`
- `gobject-2.0`
- `gee-0.8`
- `x11`

On Debian/Ubuntu-based systems that usually means packages along these lines:

```sh
sudo apt install meson ninja-build valac libgtk-4-dev libgee-0.8-dev libx11-dev
```

If `gtk4-x11` is packaged separately on your distro, install that too.

## Build

```sh
meson setup build
meson compile -C build
```

## Run

```sh
./build/src/sidewing
```

The app stores its state under:

- Config: `~/.config/sidewing/config.ini`
- Autostart entry: `~/.config/autostart/com.vandragt.sidewing.desktop`
- User data: `~/.local/share/sidewing/`
- Desktop entry: `~/.local/share/applications/com.vandragt.sidewing.desktop`
- Plugins directory: `~/.local/share/sidewing/plugins/`

On first launch, `Sidewing` copies the example plugins from [`examples/plugins`](./examples/plugins/) into the user plugins directory if that directory is empty.

From the bar app menu you can:

- open the plugins folder
- enable or disable autostart for the current user session (managed via a systemd user unit)
- toggle whether the bar should reserve space for maximized windows on X11
- reload (rediscover the plugins directory and refresh all plugins)

To reload a running bar without the menu, run:

```sh
sidewing reload
```

This asks the running instance to rediscover the plugins directory and refresh
every plugin, the same as the menu action. It exits non-zero if no bar is
running. The reload is exposed as a GApplication action, so
`gapplication action com.vandragt.sidewing reload` works too — handy for a
keybinding or a script that has just installed a new plugin.

Each plugin's own popover ends with a footer containing a **Refresh** button and, when the plugin declares variables, an **Edit Variables…** button that opens a generated form (see [Plugin Variables](#plugin-variables)).

On X11, Sidewing also detects whether the selected monitor currently has a maximized window. That state is checked when the bar appears and then polled periodically so the bar can switch between its translucent and opaque styles as window state changes.

## Display mode

The bar window needs X11. On elementary OS with Wayland, the window manager cannot place it, so the plugin titles and menus appear in wingpanel instead, once the Sidewing wingpanel indicator is installed. Sidewing keeps running the plugins and handles every click.
For a native build, install the Wingpanel and GTK 3 development packages and configure Meson with `-Dindicator=enabled`. Meson installs the module into Wingpanel’s system indicator directory. It loads the next time Wingpanel starts. On a Debian-based Pantheon system with the Wingpanel development package available, build both packages with `dpkg-buildpackage -Ppkg.sidewing.indicator -us -uc -b`.

To choose where the titles appear, set `display_mode` in the `[general]` section of `~/.config/sidewing/config.ini`:

```ini
[general]
display_mode=auto
```

- `auto` (default) shows the bar on X11. On Wayland, it hides the bar while the wingpanel indicator is running and shows it again when the indicator stops.
- `bar` always shows the bar.
- `indicator` never shows the bar. Sidewing keeps running in the background for the indicator.

Restart Sidewing after you change the setting.

## Plugin Naming

Plugins must be executable files whose filenames encode the refresh interval:

```text
name.10s.sh
name.5m.py
name.1h.rb
name.1d.sh
```

Supported interval suffixes:

- `s` seconds
- `m` minutes
- `h` hours
- `d` days

If the filename does not match that pattern, the file is ignored.

## Plugin Output

Sidewing follows the xbar text protocol loosely.

Basic structure:

```text
Visible title
---
Menu item
Another item | href=https://example.com
Refresh now | refresh=true
Disabled item | disabled=true
--Indented child
```

Current behavior:

- Every non-empty line before `---` is a bar title, each with its own metadata
- With several titles, the bar shows them in turn and switches every 3 seconds
- One title shows without a timer
- Output without `---` has no menu items, and every line is a title
- Lines after `---` become menu items
- `---` inside the menu becomes a separator
- Leading `--` increases indentation depth for menu items
- Metadata is parsed from the `|` section

Currently recognized metadata:

- `href="..."`
- `shell="..."`
- `param1="..."`, `param2="..."`, ...
- `terminal=true` (runs the command inside a detected terminal emulator: honours `$TERMINAL`, then falls back through `x-terminal-emulator`, `gnome-terminal`, `konsole`, `xfce4-terminal`, `alacritty`, `kitty`, `wezterm`, `foot`, `tilix`, `xterm`)
- `refresh=true` (items whose only effect is `refresh=true` are hidden — the popover footer's Refresh button covers that case)
- `disabled=true`
- `length=N` (on a title line, keeps the first `N` characters and adds `…` when the title is longer; counts characters, not bytes; ignored when `N` is not a positive whole number)
- `icon=NAME` (on a title line, shows the symbolic icon `NAME` from your icon theme, such as `drive-harddisk-symbolic`, before the title text; with empty text, only the icon shows)
- `color=warning` or `color=error` (on a title line, colours the icon and text; other `color=` values are ignored on title lines). Example: `257G | icon=drive-harddisk-symbolic color=warning`

Environment variables set for plugins:

- configured `<xbar.var>` values from `<plugin>.vars.json`
- `SIDEWING=1`
- `XBAR=1`
- `SIDEWING_PLUGIN_PATH`
- `SIDEWING_PLUGIN_DIR`
- `SIDEWING_DISPLAY`: `indicator` when the wingpanel indicator shows the plugins, otherwise `bar`. Use it to print a shorter title in wingpanel. `sidewing run` always passes `bar`, so to test the `indicator` branch, run the plugin script directly with `SIDEWING_DISPLAY=indicator`.

This renamed the older `STABA_*` variables. Existing plugins that read those names need to be updated.

Plugins run with their own directory as the current working directory.

## Plugin Variables

Sidewing supports xbar-style variable metadata in plugin comments:

```text
# <xbar.var>string(VAR_NAME="Sidewing"): Display name.</xbar.var>
# <xbar.var>number(VAR_COUNT=3): Number of rows.</xbar.var>
# <xbar.var>boolean(VAR_VERBOSE=false): Show extra detail?</xbar.var>
# <xbar.var>select(VAR_STYLE="normal"): Style preset. [compact, normal, loud]</xbar.var>
```

When a plugin with variables is discovered, Sidewing creates a sidecar file next to it:

```text
plugin.1m.sh.vars.json
```

That JSON file stores the current values and Sidewing exports them as environment variables before each plugin run.

Each plugin popover footer includes a **Refresh** button. Plugins that declare any `<xbar.var>` metadata also get an **Edit Variables…** button that opens a generated form: text fields for `string` and `number`, a switch for `boolean`, a dropdown for `select`. Variables whose name contains `TOKEN`, `SECRET`, `PASSWORD`, or `API_KEY` are masked. Saving writes the sidecar JSON and refreshes the plugin so the new values take effect immediately. The sidecar can still be edited by hand if preferred.

## Examples

Bundled examples live in [`examples/plugins`](./examples/plugins/):

- [`action-demo.30s.sh`](./examples/plugins/action-demo.30s.sh)
- [`clock.10s.sh`](./examples/plugins/clock.10s.sh)
- [`available-memory.10s.sh`](./examples/plugins/available-memory.10s.sh)
- [`available-disk-space.1m.sh`](./examples/plugins/available-disk-space.1m.sh)
- [`public-ip.5m.sh`](./examples/plugins/public-ip.5m.sh)
- [`github-assigned-prs.5m.sh`](./examples/plugins/github-assigned-prs.5m.sh)
- [`variable-demo.1m.sh`](./examples/plugins/variable-demo.1m.sh)

The GitHub example requires the `gh` CLI and an authenticated session.

## Project Layout

```text
src/
  application.vala
  bar-window.vala
  monitor-manager.vala
  plugin-manager.vala
  plugin-runner.vala
  xbar-parser.vala
  menu-builder.vala
  action-dispatcher.vala
examples/plugins/
docs/
```

## Status

Related design and planning docs:

- [`docs/sidewing-spec.md`](./docs/sidewing-spec.md)
- [`docs/implementation-plan.md`](./docs/implementation-plan.md)
