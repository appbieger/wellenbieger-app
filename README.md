# WellenBieger

WellenBieger shows your internet traffic live in the macOS menu bar: upload and download of the last 20 seconds as a graph, read directly from your router instead of your Mac.

**Works with FRITZ!Box and UniFi:**

- **FRITZ!Box** that transmits status information over UPnP. No password needed. Comes to the Mac App Store with version 1.1.
- **UniFi** console with an internet port, such as a UniFi Dream Machine, with UniFi Network 9.0.120 or later and a local API key.

You can show several routers at the same time. The [user guide](docs/user-guide.md) explains the setup.

> **Status:** In development. The first version isn't released yet.

## Get the app

Requires macOS 14 Sonoma or later.

- **Mac App Store:** A signed build with automatic updates, available as a paid download.
- **Build from source:** Free. Clone this repository and build it with Xcode. See [Build from source](#build-from-source).

## Build from source

Open `WellenBieger.xcodeproj`, select the **WellenBieger** scheme, and press **Run**.

Run all tests with **Product > Test** or:

```sh
xcodebuild test -project WellenBieger.xcodeproj -scheme WellenBieger -destination platform=macOS
```

The UI tests need macOS's Automation Mode. If your Mac asks for a password to turn it on, the UI tests are skipped instead of waiting for the dialog. To run them unattended, allow Automation Mode without a password once:

```sh
sudo automationmodetool enable-automationmode-without-authentication
```

GitHub Actions runs all tests, the UI tests included, on every push to `main` and on every pull request.

Record new snapshot reference images only for intended UI changes, on the macOS version of the CI runner. The sandboxed app can't write them, so recording runs without entitlements. The test run reports a failure while recording:

```sh
TEST_RUNNER_SNAPSHOT_TESTING_RECORD=all xcodebuild test -project WellenBieger.xcodeproj -scheme WellenBieger -destination platform=macOS -only-testing:WellenBiegerSnapshotTests CODE_SIGN_ENTITLEMENTS=
```

Test a plugin against your own device and measure how often its values change. The scheme `WellenBiegerDeviceTests` isn't part of the normal tests and never runs in GitHub Actions:

```sh
scripts/test-unifi-device.sh
scripts/test-fritzbox-device.sh
```

## Feedback

Report bugs and request features in [GitHub Issues](https://github.com/appbieger/wellenbieger-app/issues). Ask setup questions in [GitHub Discussions](https://github.com/appbieger/wellenbieger-app/discussions). There is no email support.

## Documentation

- [Website](https://wellenbieger.com/)
- [User guide](docs/user-guide.md) · [Benutzerhandbuch](docs/benutzerhandbuch.md)
- [Roadmap](docs/roadmap.md)
- [Architecture decision records](docs/adr/)

## License

WellenBieger is an independent project and isn't affiliated with Ubiquiti Inc. or FRITZ! GmbH (formerly AVM).

The source code is licensed under the [MIT License](LICENSE).

The name "WellenBieger" and the app icon are **not** covered by the MIT License. You may not use them to publish or distribute your own build of this app, for example in the Mac App Store.
