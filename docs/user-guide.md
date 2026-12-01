# User guide

WellenBieger lives in the menu bar and has no Dock icon. It shows the traffic of your internet line, read from your UniFi console.

## Set up

You need a UniFi console in your local network and an API key. Create the key in UniFi Network under **Settings > Control Plane > Integrations**.

1. Click the menu bar item and then **Settings…**.
2. Enter the address of the console, for example its host name, and the API key. Click **Connect**.
3. macOS usually doesn't know the console's certificate. WellenBieger then shows its SHA-256 fingerprint. Click **Trust Certificate** only if it belongs to your console. The API key is sent only after that. If the certificate changes later, WellenBieger asks again.
4. Enter the bandwidth of your line for download and upload in Mbit/s.

The address, the API key, and the confirmed certificate are stored in the Keychain of your Mac. **Remove Connection** deletes them.

To try the app without a console, click **Start demo** or turn on **Demo mode** in the settings. The demo replays recorded traffic.

## Menu bar

The menu bar shows a small graph or the current download (↓) and upload (↑) in Mbit/s. Without a connection, the graph turns gray and the numbers show a dash.

## Graph

Click the menu bar item to open the graph of the last 20 seconds. Download is blue and above the line, upload is orange and below it. Each direction has its own maximum, the bandwidth of your line: if the graph reaches the edge, the line is full. Without a connection, the graph turns gray and says so.

## Menu

Right-click the menu bar item, or click **More** (…) in the graph, to open the menu:

- **Graph** and **Numbers** set what the menu bar shows.
- **Settings…** opens the settings.
- **Give feedback** opens a new issue on GitHub in your browser, with the app and macOS versions filled in.
- **Quit** closes the app.
