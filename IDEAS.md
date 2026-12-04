# Ideas

Ideas that are out of scope for the MVP in `docs/roadmap.md`.

- FRITZ!Box: test the old box the developer owns.
- FRITZ!Box through TR-064, for boxes that transmit no status information over UPnP (see ADR 0016).
- Find a FRITZ!Box through SSDP.
- Several streams of one router at once.
- More WAN lines, such as a Starlink or LTE backup.
- Switch ports as streams.
- A separate menu bar item per stream, told apart by a short label or a color.
- A large window with several graphs that you can arrange freely.
- Full screen for a wall monitor, for example in an IT department.
- iOS and Apple TV versions.
- A longer history than 20 seconds, which needs a local cache.
- Ping and latency.
- Traffic by type or device, where the router provides it.
- Plugins by third parties.
- Per-stream colors.
- Auto-range scale as a clearly marked fallback.
- UniFi over the cloud (Site Manager connector), without access to the local network. The connector forwards to the same local API, so the plugin could stay as it is. Measured on a UDM Pro on 2026-12-04 over ten minutes with `scripts/test-unifi-cloud.sh`: a request takes 0.73 s (median, at most 1.45 s), Site Manager limited none of 356 requests, but the values stood still 41 % of the time, five times for 30 s, against 19 % locally on 2026-12-01. Before an ADR, measure locally and through the cloud at the same time, to see whether the pauses come from the console or the cloud.
- Setup assistant that describes each step exactly, checks it, and says what to do next (console reachable, certificate confirmed, API key created and valid, throughput available).
- A compact list in the popover, one row with a small graph per connection, for four and more connections.
- A monochrome template graph for the menu bar, which takes the color of the menu bar like Apple's own items.
- Show a disconnected graph in the menu bar with a dashed line, not only in gray.
