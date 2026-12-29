# Architecture


## Core model

`WellenBieger/Core` holds the logic without UI (see [ADR 0009](adr/0009-model-connections-trees-and-streams.md)):

- A `Connection` is one sign-in with one plugin. It has a state and a tree of `StreamNode`s, whose leaves are `Stream`s.
- A plugin delivers a `Reading` per stream: either a rate from the device or byte counters.
- `RateCalculator` turns readings into `Sample`s with download and upload in bits per second. It skips values a device repeats for more than five seconds, counter resets, clock changes, and gaps of more than five seconds, so a gap shows no value instead of a wrong one. The stream's point of view decides which direction is download.

## Plugins

- A `Plugin` declares its sign-in fields, signs in, and delivers readings. It reports problems as a `PluginError`, which maps to a connection state (see [ADR 0013](adr/0013-report-plugin-errors-with-a-reason.md)).
- A plugin sends its requests through a `Transport`: `NetworkTransport` for a real device, or a `Simulator` that replays a recording (see [ADR 0012](adr/0012-simulate-devices-with-recorded-responses.md)).
- `NetworkTransport` accepts a certificate the system rejects only for the configured host and only if the user confirmed it or another certificate with the same public key (see [ADR 0020](adr/0020-remember-the-key-of-a-confirmed-certificate.md)). It doesn't follow redirects, so the API key never reaches another address.
- `UniFiPlugin` finds the gateway through the official Network Integration API and reads its `statistics/latest` (see [ADR 0014](adr/0014-read-unifi-throughput-from-the-official-local-api.md)).
- `FritzBoxPlugin` reads byte counters and the bandwidth over IGD, without a password (see [ADR 0016](adr/0016-read-fritzbox-throughput-through-igd.md)). It sets its own poll interval and graph delay, because the box counts every three seconds.
- `DemoPlugin` is a device without a sign-in that replays the recorded UniFi console (see [ADR 0018](adr/0018-make-the-demo-a-device.md)).
- `PluginKind` lists the plugins the user can choose from and creates them.
- `WellenBiegerDeviceTests` runs the plugins against real devices, started by `scripts/test-unifi-device.sh` and `scripts/test-fritzbox-device.sh`, which pass the address and the key through the environment. `scripts/adopt-ci-snapshots.sh` takes the snapshot images of the CI runner after a run in which they failed, because reference images come from its macOS version. `scripts/test-unifi-cloud.sh` measures the UniFi plugin through the cloud connector of Site Manager, with a Site Manager API key.
- `scripts/record-unifi-fixtures.sh` records the simulator's responses from a real console, locally or through the Site Manager connector, and keeps only the fields the plugin reads. `scripts/record-fritzbox-fixtures.sh` does the same for a FRITZ!Box.

## User interface

- `TrafficMonitor` polls the stream at the interval of its plugin, once per second by default, and keeps the samples of the last 20 seconds in a `SampleWindow`.
- `MenuBarLabel` draws the mini graphs, and the numbers of several connections, as one image, because `MenuBarExtra` shows only text and images in the menu bar.
- `PopoverView` renders the graph one new value behind the clock, so new samples slide in. It stops while the popover is closed, which `WindowVisibility` reports. `TrafficGraph` scales each direction to its own bandwidth (see [ADR 0011](adr/0011-scale-the-graph-manual-then-router.md)).
- `MenuBarExtra` has no right-click menu. `AppMenu` watches the app's own clicks on the status item window and opens an `NSMenu`.
- `AppSession` holds the list of connections and runs them all (see [ADR 0017](adr/0017-run-several-connections-in-parallel.md)). A `ConnectionController` runs one connection with its own credentials and monitor, and asks for a confirmation when the monitor reports an untrusted certificate. Connections from before ADR 0017 keep their Keychain item.
- The form of a connection is built from the `signInFields` of its plugin. `KeychainStore` keeps all values and the confirmed certificate of a connection in one Keychain item. A change of the address drops the confirmed certificate, another API key keeps it (see [ADR 0022](adr/0022-bind-a-confirmed-certificate-to-the-address.md)). `CappedHeight` keeps the buttons of the sheet above the Dock on a small screen.
- `AppSettings` keeps the list of connections, with names and manual scales, in `UserDefaults`.
- `MenuBarLabel` passes SwiftUI's `openSettings` to `AppMenu`, because an `NSMenu` can't open the `Settings` scene.
- `ScreenshotMode` (debug builds only) shows fixed states for `ScreenshotUITests`. The graph stands still, so an unchanged screen gives an unchanged image and CI commits nothing.
