# Agents Guide

This repository contains `Sidewing`, a GTK4 desktop bar written in Vala. It runs local executable plugins, parses xbar-style output, and renders a slim bar window for multi-monitor Linux desktop setups.

## Current Scope

- Target platform: Linux desktop environments. The bar window needs X11; on Wayland (Pantheon), a wingpanel indicator shows the plugins and this app only runs them
- Toolkit/language: GTK4 + Vala
- Build system: Meson + Ninja
- Plugin model: local unsandboxed scripts in the user data directory

Dependencies (pkg-config): `gtk4`, `gtk4-x11`, `gio-2.0`, `glib-2.0`, `gobject-2.0`, `gee-0.8`, `json-glib-1.0`, `x11`. Vala targets glib 2.68.

## Build / Run

```sh
meson setup build          # first time only
meson compile -C build     # incremental build
./build/src/sidewing       # run
```

`Makefile` wraps the same commands (`make`, `make run`, `make rebuild`, `make distclean`, `make restart`).

Unit tests for GTK-free code (`bar-placement`, `xbar-parser`, `plugin-json`) live in `tests/` and run with `meson test -C build`. The rest is verified with `meson compile -C build` plus manual exercise of plugin discovery, bar rendering, menu actions, variable editing, and monitor placement.

## Architecture

Sidewing loads local executable "plugins," parses xbar-style stdout, and renders a translucent bar with per-plugin popover menus.

Runtime flow (all wired in `src/application.vala`):

1. `MonitorManager` picks a monitor (prefers non-primary, falls back to primary) and watches maximized-window state on X11 to toggle the bar between translucent and opaque styles.
2. `PluginManager` scans `~/.local/share/sidewing/plugins/` for executables whose filenames encode refresh intervals (`name.10s.sh`, `name.5m.py`, etc.). Unmatched filenames are ignored. On first run the bundled `examples/plugins/` are copied in if the directory is empty.
3. For each plugin, `PluginManager` schedules a refresh timer that invokes `PluginRunner`. The runner sets `SIDEWING=1`, `XBAR=1`, `SIDEWING_PLUGIN_PATH`, `SIDEWING_PLUGIN_DIR`, `SIDEWING_DISPLAY` (`indicator` or `bar`, kept in step with the bar window by `Application.sync_bar_window`, which reruns all plugins when it changes), merges in values from the plugin's `<plugin>.vars.json` sidecar (managed by `VariablesStore`, derived from xbar `<xbar.var>` metadata), and runs the plugin with its own directory as cwd.
4. `XbarParser` splits stdout on `---`: every non-empty line before it is a bar title (`ParsedPluginState.bar_items`, each with its own metadata); lines after become menu items. `BarWindow` shows several titles in turn on a 3-second timer. `--` prefixes indent nested items. Pipe-delimited metadata supports `href=`, `shell=`, `paramN=`, `terminal=true`, `refresh=true`, `disabled=true`, `length=N`, `icon=<symbolic name>` and `color=warning|error` on title lines (the cut rule is `ParsedItem.display_title`).
5. `MenuBuilder` turns the parsed model into a GTK popover menu; `ActionDispatcher` executes item actions (open URL, run shell command, trigger refresh) and `ActionDispatcher.activate_item` is the one code path for clicking an item, shared by the bar menu and the D-Bus `Activate` method. `terminal=true` launches the command inside a detected terminal emulator (`$TERMINAL`, then a fallback list: `x-terminal-emulator`, `gnome-terminal`, `konsole`, `xfce4-terminal`, `alacritty`, `kitty`, `wezterm`, `foot`, `tilix`, `xterm`); the wrapper waits on Enter so the user can read output before the window closes. Each plugin popover ends with a footer separator + `Refresh` button + (when the plugin declares `<xbar.var>`) `Edit Variables…` button. Items whose only effect is `refresh=true` (no `shell=`/`href=`) are hidden — the footer covers them.
6. `VariablesEditor` builds a generated form from `<xbar.var>` metadata: text fields for `string`/`number`, switch for `boolean`, dropdown for `select`. Variables whose name matches `TOKEN`/`SECRET`/`PASSWORD`/`API_KEY` are masked. Save writes via `VariablesStore.write_values` and triggers `plugin_manager.refresh_record`.
7. `BarWindow` draws the bar, extends plugin/settings button hit targets to the top screen edge, and dismisses popovers on focus loss (X11 workaround). The app menu exposes: open plugins folder, toggle autostart, toggle reserve-space, reload.
8. `DesktopIntegration` writes the desktop entry and autostart file (autostart goes through a systemd user unit). `SettingsStore` persists user config under `~/.config/sidewing/config.ini`. `LogService` is the shared logger. `CliRunner` handles non-GUI CLI invocations (e.g. running a single plugin from the terminal for debugging).
9. `PluginJson` (`src/plugin-json.vala`, GTK-free) serialises the plugin records to JSON: per plugin `id` (plugin path), `name`, `titles` (from `PluginRecord.get_display_titles`, the same list the bar rotates, except that an icon-only title is replaced by the plugin name so that an indicator without icon support still shows text), `title_styles` (parallel to `titles`, objects with optional `icon`, `color` and `icon_only`; `icon_only` is `true` where the title was empty and has an icon, and tells the indicator to hide the text; added next to `titles` so older indicators keep working), `has_variables`, and `items`, the menu tree. Each item has `id` (child indices joined by `/`, such as `4` or `4/1`, counted among all siblings so that hiding an item never renumbers the others), `kind` (`text` or `separator`), `title` (plain text, no markup), `disabled`, `actionable` and `children`. Refresh-only items are hidden (`ParsedItem.is_refresh_only`, shared with `MenuBuilder`) and their children move up one level. `PluginJson.find_item` maps an item id back to its `ParsedItem` with the same tree.
10. `PluginsDBusService` (`src/dbus-service.vala`) exports `com.vandragt.Sidewing.Plugins` at `/com/vandragt/Sidewing` on the application's own session-bus connection (bus name `com.vandragt.sidewing`). Methods: `GetPlugins() -> s` (the JSON), `GetIndicatorPlugins() -> s` (empty array in bar mode or auto on X11), `Activate(s plugin_id, s item_id, s action_key)` (validates the displayed action fingerprint), `Refresh(s plugin_id)`, `EditVariables(s plugin_id)`, `OpenPluginsFolder()`. Signal: `Changed()`, emitted when the serialized plugin snapshot changes. Unknown plugin or item ids, and separators and disabled items, return a `DBusError.INVALID_ARGS` error. The wingpanel indicator runs inside wingpanel's process, so it never runs plugin code: it reads the JSON and calls these methods, and every action runs in this app.
11. Display mode (`display_mode` in `config.ini`: `auto`, `bar`, `indicator`; `DisplayMode` in `src/settings-store.vala`) is applied by `Application.sync_bar_window`. `bar` creates the `BarWindow`. `indicator` creates none and calls `hold()` so the app stays alive. `auto` on X11 behaves as `bar`. `auto` on Wayland (GDK display type `GdkWaylandDisplay`) watches the bus name `com.vandragt.Sidewing.Indicator` with `Bus.watch_name`: no bar window is created until the first answer from the bus, the window is closed when the name appears, and a new one is created when the name vanishes. `BarWindow.close_request` disconnects its `PluginManager` and `SettingsStore` handlers and stops its X11 tracking, so a closed bar leaves nothing running. Mode changes are logged through `LogService`.

Shared types live in `src/models.vala`. `src/build-config.vala.in` is configured by Meson into `build-config.vala` and exposes build-time constants.

## Important Paths

- `src/application.vala`: app startup and high-level wiring
- `src/bar-window.vala`: bar window rendering and placement
- `src/plugin-manager.vala`: plugin discovery and scheduling
- `src/plugin-runner.vala`: plugin execution
- `src/xbar-parser.vala`: xbar text parsing
- `src/menu-builder.vala`: GTK menu construction from parsed items, including the popover footer (Refresh + Edit Variables…)
- `src/action-dispatcher.vala`: menu action handling, including `terminal=true` terminal-emulator launching
- `src/plugin-json.vala`: GTK-free JSON serialisation of plugins and menu trees, and item id lookup
- `src/dbus-service.vala`: the `com.vandragt.Sidewing.Plugins` D-Bus interface for the wingpanel indicator
- `src/variables-store.vala`: read/write `<plugin>.vars.json` sidecars and export them as env vars
- `src/variables-editor.vala`: GTK form generated from `<xbar.var>` metadata
- `src/models.vala`: shared data models
- `src/desktop-integration.vala`: user desktop entry and autostart integration
- `examples/plugins/`: bundled example plugins (installed to `${datadir}/sidewing/examples/plugins`)
- `data/`: `.desktop` launcher and AppStream metainfo, installed system-wide
- `debian/`: Debian source package (built via `dh --buildsystem=meson`)
- `flatpak/com.vandragt.sidewing.yaml`: Flatpak manifest (uses `org.gnome.Platform//46`, builds `libgee` from source)
- `.github/workflows/release.yml`: builds `.deb` + `.flatpak` on tag push and uploads to the matching GitHub Release
- `docs/sidewing-spec.md`: broader behavior/spec reference
- `docs/implementation-plan.md`: planned architecture / outstanding work

## Platform / Scope Constraints

- The bar window is X11 only — do not assume Wayland APIs exist. Maximized-window tracking, focus-loss dismissal, and reserve-space all use X11 paths. Wayland (Pantheon) is served by the wingpanel indicator through the D-Bus interface, not by the bar window.
- Plugin env vars were renamed `STABA_*` → `SIDEWING_*`; existing plugin scripts referencing `STABA_*` need updating.
- Plugin PATH resolution is tricky: user tools (e.g. `gh`) may only be on PATH from interactive zsh setup. Don't rely on `zsh -lc` alone — may need to merge env, login-shell, interactive-shell, and `.profile` sources.
- README.md documents user-facing plugin semantics; consult it before changing parser or runner behavior.
- Example plugins under `examples/plugins/` are shipped as product surface and useful for manual verification.

## Working Notes

- Preserve existing Vala style and naming in touched files.
- After rebuilding, use `make restart` to swap the running binary — the in-app "Reload" only re-runs plugins, it does not reload the binary.
- When debugging plugin shell commands, do not trust `zsh -lc` alone for `PATH`. User tools like `gh` may come from interactive shell setup in `.zshrc` or sourced files such as `shell.zsh`, so plugin PATH resolution may need to merge environment, login-shell, interactive-shell, and `.profile` sources.
