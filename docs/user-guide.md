# WellenBieger user guide

WellenBieger shows the traffic of your internet line live in the macOS menu bar: download and upload of the last 20 seconds, read directly from your UniFi console instead of your Mac. Requires macOS 14 Sonoma or later.

> The UI tests generate the screenshots in this guide from recorded traffic. Until a screenshot exists, its image is missing.

[Deutsche Version](benutzerhandbuch.md)

## Set up

You need a UniFi console with UniFi Network 9.0.120 or later in your local network and an API key. WellenBieger is tested with recorded responses of a UniFi Dream Machine Pro. Other consoles are community-supported, without warranty.

Create the key in UniFi Network under **Settings > Control Plane > Integrations**. It's shown only once.

1. Click the WellenBieger icon in the menu bar and then **Settings…**. WellenBieger has no Dock icon.

   ![Popover before the setup](screenshots/en-light/01-not-set-up.png)

2. Enter the address of the console, for example its host name, and the API key. Click **Connect**. macOS may ask once for access to your local network. Allow it, or WellenBieger can't reach the console.

   ![Settings](screenshots/en-light/02-settings.png)

3. macOS usually doesn't know the console's certificate. WellenBieger then shows its SHA-256 fingerprint. Click **Trust Certificate** only if it belongs to your console. The API key is sent only after that. If the certificate changes later, or if you change the address or the key, WellenBieger asks again.

   ![Certificate confirmation](screenshots/en-light/03-certificate.png)

4. Enter the bandwidth of your line for download and upload in Mbit/s. It's the maximum of the graph. Without both values, WellenBieger shows only numbers.

To try the app without a console, click **Start demo** or turn on **Demo mode** in the settings. The demo replays recorded traffic.

## Graph

Click the menu bar item to open the graph of the last 20 seconds. Download is blue and above the line, upload is orange and below it. Each direction has its own maximum: if the graph reaches the edge, the line is full. A gap means that WellenBieger got no values for more than five seconds.

![Graph of the last 20 seconds](screenshots/en-light/04-popover.png)

## Menu bar

The menu bar shows a small graph or the current download (↓) and upload (↑) in Mbit/s.

## Menu

Right-click the menu bar item, or click **More** (…) in the graph, to open the menu:

![Menu](screenshots/en-light/07-menu.png)

- **Graph** and **Numbers** set what the menu bar shows.
- **Settings…** opens the settings.
- **Give feedback** opens a new issue on GitHub in your browser, with the app and macOS versions filled in.
- **Quit** closes the app.

## Solve problems

Without a connection, the graph turns gray, and the numbers show a dash. WellenBieger keeps trying once per second, or every 30 seconds if the console rejects the API key.

### No connection

![No connection](screenshots/en-light/05-no-connection.png)

- Check that your Mac is in the same network as the console and that the address is correct.
- Open **System Settings > Privacy & Security > Local Network** and allow access for WellenBieger.
- Open the settings. If WellenBieger shows a certificate there, it wants you to confirm it.

### No new values

The console answers, but repeats the same values. UniFi consoles pause their measurement at times: on a UDM Pro, pauses of up to 45 seconds were measured. The graph continues by itself with the next new value. Until then, the numbers show a dash.

### Sign-in failed

![Sign-in failed](screenshots/en-light/06-sign-in-failed.png)

The console rejects the API key. Create a new key and enter it in the settings.

### Still stuck?

Ask setup questions in [GitHub Discussions](https://github.com/appbieger/wellenbieger-app/discussions) and report bugs with **Give feedback**. There is no email support.

## Privacy

WellenBieger only talks to your console. The address, the API key, and the confirmed certificate are stored in the Keychain of your Mac. **Remove Connection** in the settings deletes them. The app has no tracking and no analytics, and it keeps no traffic history.
