# Example Plugins

These example plugins are intended to ship with `Sidewing` as Linux-friendly references for common status items.

Included examples:

- [action-demo.30s.sh](./action-demo.30s.sh)
- [clock.10s.sh](./clock.10s.sh)
- [public-ip.5m.sh](./public-ip.5m.sh)
- [available-memory.10s.sh](./available-memory.10s.sh)
- [available-disk-space.1m.sh](./available-disk-space.1m.sh)
- [github-assigned-prs.5m.sh](./github-assigned-prs.5m.sh)
- [service-status.5m.sh](./service-status.5m.sh)
- [variable-demo.1m.sh](./variable-demo.1m.sh)

Notes:

- They are written for Linux and avoid macOS-specific commands.
- The GitHub example requires the `gh` CLI and an authenticated session.
- The service-status example needs `curl` and `jq`. It rolls up the health of several developer services (GitHub, Zenhub, Claude, Atlassian, Cloudflare, OpenAI, and Slack) into one traffic light. Add a service by appending a `name|URL` line to the `SERVICES` list; append `|slack` for Slack's status API, or leave the kind off for any Atlassian Statuspage site. Append `|statuspage-incidents` to a Statuspage site's `/api/v2/incidents/unresolved.json` URL to go green when it has no open incident; Cloudflare uses this because it lists every data centre as a component, so its overall status reports an outage on most days.
- The public IP example uses `https://api.ipify.org`; network failure is handled as a normal plugin error state.
- Variable-backed plugins get a `<plugin>.vars.json` sidecar created next to the plugin when Sidewing discovers them.

To try them manually by executing the scripts directly:

```sh
chmod +x examples/plugins/*.sh
./examples/plugins/action-demo.30s.sh
./examples/plugins/clock.10s.sh
./examples/plugins/public-ip.5m.sh
./examples/plugins/available-memory.10s.sh
./examples/plugins/available-disk-space.1m.sh
./examples/plugins/github-assigned-prs.5m.sh
./examples/plugins/service-status.5m.sh
./examples/plugins/variable-demo.1m.sh
```

To run one through Sidewing's CLI runner:

```sh
meson compile -C build
./build/src/sidewing run examples/plugins/action-demo.30s.sh
```

You can pass either a path like `examples/plugins/action-demo.30s.sh` or a plugin filename from `~/.local/share/sidewing/plugins/`.
