# Roadmap

## MVP

Version 1 does one thing: it shows the main WAN line of one UniFi console live in the menu bar.

- **UniFi only**, tested with a UniFi Dream Machine Pro. Sign-in with address and API key, both stored in the Keychain (see [ADR 0010](adr/0010-read-unifi-throughput-from-the-local-legacy-api.md)).
- **One stream:** the main WAN line, selected automatically.
- **Menu bar:** a mini graph or numbers for upload and download. A right-click opens a menu to switch between them, a left-click opens the popover.
- **Popover:** a smooth graph of the last 20 seconds, download and upload in fixed colors.
- **Scale:** taken from the router, otherwise set manually. No auto-range (see [ADR 0011](adr/0011-scale-the-graph-manual-then-router.md)).
- **Connection lost:** the display turns gray and says that there is no connection. No notifications.
- **Simulator:** replays recorded responses of the UDM Pro for tests, demo mode, and screenshots (see [ADR 0012](adr/0012-simulate-devices-with-recorded-responses.md)).
- **Give feedback** menu item and **Quit** command.
- All texts in German and English.

The plugin model with connections, trees, and streams exists in the code from the start (see [ADR 0009](adr/0009-model-connections-trees-and-streams.md)), but only the UniFi plugin ships.

## Later

Ideas that are out of scope for version 1 live in [IDEAS.md](../IDEAS.md).

## Build order

1. Create the Xcode project `WellenBieger`: SwiftUI app with `MenuBarExtra`, no Dock icon, macOS 14, App Sandbox with outgoing network access.
2. Add the test targets and push once to check the shared tests workflow.
3. Add the core model: `Connection`, `StreamNode`, `Stream`, `Sample`, and the rate calculation, with unit tests.
4. Add the simulator and the UniFi plugin, tested against recorded fixtures.
5. Build the menu bar item and the popover graph on top of the simulator (demo mode).
6. Add settings: address and API key in the Keychain, scale, menu bar style.
7. Test against the real UDM Pro, then measure how often the values change.
8. Add snapshot tests, screenshot UI tests, and the user guide.
9. Fill in the App Store texts and release through the shared pipeline.

## Known risks

- **Unofficial API:** The UniFi throughput comes from an undocumented endpoint. A firmware update can break it. The simulator can't detect that, so an optional test runs against the developer's own devices.
- **Update rate:** Open. Measured on a UDM Pro on 2026-12-01. In one run, the rate field changed 32 times in 60 seconds, every 1.4 seconds in the median. In a later run, the rate field and the gateway's counters both stood still for 45 seconds under the same polling and then went on. While they change, both agree. The console seems to pause its updates at times. Whether an open event stream prevents that is to be measured with `compareWithOpenEventStream`.
