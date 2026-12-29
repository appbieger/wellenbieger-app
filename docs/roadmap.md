# Roadmap

## MVP

Version 1 does one thing: it shows the main WAN line of one UniFi console live in the menu bar.

- **UniFi only**, tested with a UniFi Dream Machine Pro. Sign-in with address and API key, both stored in the Keychain (see [ADR 0014](adr/0014-read-unifi-throughput-from-the-official-local-api.md)).
- **One stream:** the main WAN line, selected automatically.
- **Menu bar:** a mini graph or numbers for upload and download. A right-click opens a menu to switch between them, a left-click opens the popover.
- **Popover:** a smooth graph of the last 20 seconds, download and upload in fixed colors.
- **Scale:** taken from the router, otherwise set manually. No auto-range (see [ADR 0011](adr/0011-scale-the-graph-manual-then-router.md)).
- **Connection lost:** the display turns gray and says that there is no connection. No notifications.
- **Simulator:** replays recorded responses of the UDM Pro for tests, demo mode, and screenshots (see [ADR 0012](adr/0012-simulate-devices-with-recorded-responses.md)).
- **Give feedback** menu item and **Quit** command.
- All texts in German and English.

The plugin model with connections, trees, and streams exists in the code from the start (see [ADR 0009](adr/0009-model-connections-trees-and-streams.md)), but only the UniFi plugin ships.

## Version 1.1

Version 1.0.0 is in App Review and stays UniFi only. Version 1.1 brings everything below and is released as soon as Apple has approved 1.0.0.

- **FRITZ!Box plugin** through IGD, without a password, (see [ADR 0016](adr/0016-read-fritzbox-throughput-through-igd.md)).
- **Several connections in parallel**, such as a UniFi console and a FRITZ!Box, in the settings, the popover, and the menu bar (see [ADR 0017](adr/0017-run-several-connections-in-parallel.md)).
- **Demo as a device** in the list of connections, instead of a mode (see [ADR 0018](adr/0018-make-the-demo-a-device.md)).
- **Clearer layout for several connections:** a panel per connection in the popover with the limits at the edge of the graph, a thin line between the graphs in the menu bar, and a connection list like the VPN pane of System Settings, with a sheet per connection.
- **Settings instead of the More menu:** a click on the gear in the popover opens the settings, a right-click on it shows **Settings…**, **Give Feedback**, and **Quit**, as the right-click menu of the menu bar item does. The menu bar style is only a setting.
- **Open at Login** in the general settings, through `SMAppService`.
- **One way to commit a connection:** OK (or Add for a new one) connects with changed values, and Cancel removes a connection that was just added. Errors in the popover lead to the connection in the settings.
- **About tab** with the version and links, including **Give Feedback**, and **Reset…** in the general settings, which deletes all connections and their credentials.
- **Automatic bandwidth switch:** the manual bandwidth fields appear only when **Automatically from the router** is off.
- **Short label per connection** in the menu bar, next to its graph or numbers, so two lines can be told apart.
- **Help for every error:** the connection sheet says what went wrong and what to do next, such as turning on UPnP status information in the FRITZ!Box.
- **Open the web interface** of the router from its connection sheet.
- **Dashed graph without a connection** in the menu bar, so the state doesn't depend on the gray color alone.
- **Smoother first setup:** trusting the certificate finishes the setup, a UniFi console asks for the bandwidth at once, and an address copied from the browser works.
- **Guided first start:** the first start opens the settings, the popover offers UniFi and FRITZ!Box directly, and the demo has a button to connect an own router.
- **Settings on small screens:** a tall connection sheet scrolls, and its buttons stay visible.
- **Corrected API key** without confirming the same certificate again (see [ADR 0022](adr/0022-bind-a-confirmed-certificate-to-the-address.md)).
- **Quit in the general settings**, for users who don't try a right-click.
- **Way back to a hidden app:** opening the running app again shows the settings, for example when the menu bar item is behind the notch.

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

- **Vendor API:** The UniFi throughput comes from the official local API (see [ADR 0014](adr/0014-read-unifi-throughput-from-the-official-local-api.md)). A firmware update can still change it. The simulator can't detect that, so an optional test runs against the developer's own devices.
- **Update rate of a FRITZ!Box:** A FRITZ!Box 5530 Fiber changes its counters every 3 seconds (see [ADR 0016](adr/0016-read-fritzbox-throughput-through-igd.md)).
- **Update rate of a UniFi console:** Measured on a UDM Pro on 2026-12-01 over ten minutes. The console changes its values every 1 to 2 seconds, but pauses at times: 19 % of the time, mostly for 5 to 10 seconds, at most for 30 seconds, and 45 seconds in another run. The official `statistics/latest` endpoint gives the same values with the same pauses, and an open event stream doesn't prevent them. The app treats a value repeated for more than five seconds as no new value.
