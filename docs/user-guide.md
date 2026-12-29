# WellenBieger user guide

WellenBieger shows the traffic of your internet line live in the macOS menu bar: download and upload of the last 20 seconds, read directly from your UniFi consoles and FRITZ!Boxes instead of your Mac. Requires macOS 14 Sonoma or later.

> The UI tests generate the screenshots in this guide from recorded traffic. Until a screenshot exists, its image is missing.

[Deutsche Version](benutzerhandbuch.md)

## Set up

You need one of these in your local network:

- **UniFi:** a UniFi console with UniFi Network 9.0.120 or later and an API key. Create the key in UniFi Network under **Settings > Control Plane > Integrations**. It's shown only once. WellenBieger is tested with a UniFi Dream Machine Pro.
- **FRITZ!Box:** a FRITZ!Box that transmits status information over UPnP. You need no password. Turn on the option in the FRITZ!Box if it's off. WellenBieger is tested with recorded responses of a FRITZ!Box 5530 Fiber with FRITZ!OS 8.25.

Other devices are community-supported, without warranty.

1. Open WellenBieger. On the first start, the settings appear with **Connections**. WellenBieger has no Dock icon: it lives in the menu bar. You can also click its icon there and choose **UniFi…** or **FRITZ!Box…** directly. If you don't see the icon, for example because the menu bar is full, open WellenBieger again in the Finder or with Spotlight: the settings appear.

   ![Popover before the setup](screenshots/en-light/01-not-set-up.png)

2. In the settings, under **Connections**, click **Add Connection**, and choose the kind of router. If you chose it in the menu bar, this step is already done. The new connection opens in a sheet. Enter its address, for example its host name, and for UniFi the API key. For a FRITZ!Box, `fritz.box` is already filled in. Click **Add**. WellenBieger connects and closes the sheet once the router answers. **Cancel** discards the new connection. macOS may ask once for access to your local network. Allow it, or WellenBieger can't reach the router.

   ![Settings for a FRITZ!Box](screenshots/en-light/08-fritzbox.png)

   ![Settings](screenshots/en-light/02-settings.png)

3. macOS usually doesn't know the router's certificate. WellenBieger then shows its SHA-256 fingerprint. Click **Trust Certificate** only if it belongs to your router. WellenBieger connects only after that and closes the sheet once the router answers. WellenBieger remembers your router. A FRITZ!Box can issue itself a new certificate, for example with a new internet connection. As long as the key in it stays the same, WellenBieger doesn't ask again. It asks again if the router shows another key, or if you change the address. Another API key for the same address needs no new confirmation. If it asks while you're in another network, another device answers there: don't trust it.

   ![Certificate confirmation](screenshots/en-light/03-certificate.png)

4. Open the connection later with the info button (ⓘ) to give it a name and to choose whether it appears in the menu bar. Under **Bandwidth**, **Automatically from the router** is on for a FRITZ!Box: WellenBieger uses the bandwidth it reports. A UniFi console reports none. Enter the bandwidth of your line for download and upload in Mbit/s, or you see only numbers. It's the maximum of the graph. **OK** saves the changes and connects again if you changed the address or the key. **Cancel** undoes all changes, also a new address or key that WellenBieger already tried. A certificate you confirmed for the same address stays confirmed.

The list shows each connection with a colored dot for its state: green when connected, orange while connecting or when the values stop, red when the router can't be reached or rejects the sign-in, and gray before the sign-in. The switch in each row shows or hides it in the menu bar, and the info button (ⓘ) opens it again. You can add as many connections as you like, also several of the same kind. Drag them into the order you want, or right-click one and choose **Move Up** or **Move Down**. To delete one, open it and click **Remove Connection…**. **Web Interface** at the top of the sheet opens the UniFi console or the FRITZ!Box in your browser.

To try the app without a router, click **Start Demo**, or add a **Demo** connection in the settings. It replays recorded traffic and runs next to your other connections. **Connect Your Router** below the graph of the demo leads to your own router. You can then remove the demo in the settings.

## General settings

Under **General**, turn on **Open at Login** to start WellenBieger with your Mac, and choose what the menu bar shows: a graph or numbers. **Reset All Settings…** deletes all connections, their credentials in the Keychain, and confirmed certificates, after a confirmation. WellenBieger then starts as on the first launch, and **Open at Login** is off. **Quit WellenBieger** closes the app.

Under **About**, you find the version and links to the website, this guide, **Give Feedback**, and the privacy policy.

![General settings](screenshots/en-light/09-general.png)

## Graph

Click the menu bar item to open the graphs of the last 20 seconds, one for each connection. With several connections, each has its own panel with its name and the current rates in Mbit/s, and the maximum of each direction stands at the edge of its graph. Hold the pointer over a graph to see the time span. If a router can't be reached or rejects the sign-in, **Check Connection…** opens it in the settings. Without a known bandwidth, **Enter Bandwidth…** does the same. Traffic isn't added up: if one router is behind the other, both show the same traffic. Download is blue and above the line, upload is red and below it. Each direction has its own maximum: if the graph reaches the edge, the line is full. A gap means that WellenBieger got no values for more than five seconds. A FRITZ!Box gives a new value about every three seconds, so its graph has fewer points and runs about three seconds behind.

![Graph of the last 20 seconds](screenshots/en-light/04-popover.png)

## Menu bar

The menu bar shows a small graph or the current download (↓) and upload (↑) in Mbit/s. With several connections, they stand side by side in the order of the settings, separated by a thin line. The popover shows the names. To tell the graphs apart in the menu bar too, enter a **Menu Bar Label** of up to four characters in the connection's sheet, such as `LTE`. It stands next to the graph. The numbers show this label, or else the symbol of each kind of device, with a number if you have two of the same kind. If macOS hides the item because the menu bar is full, turn off **Show in the menu bar** for some connections.

## Menu

Right-click the menu bar item or the gear (⚙︎) in the graph to open the menu. A click on the gear opens the settings.

![Menu](screenshots/en-light/07-menu.png)

- **Settings…** opens the settings.
- **Give Feedback** opens a new issue on GitHub in your browser, with the app and macOS versions filled in.
- **Quit** closes the app.

## Solve problems

Without a connection, the graph turns gray, in the menu bar also dashed, and the numbers show a dash. WellenBieger keeps trying once per second, or every 30 seconds if the router rejects the sign-in. Click **Check Connection…** in the popover: the connection's sheet says what went wrong and what to do next.

### No connection

![No connection](screenshots/en-light/05-no-connection.png)

- Check that your Mac is in the same network as the router and that the address is correct.
- For a FRITZ!Box, check that **Transmit status information over UPnP** is on under **Home Network > Network > Network Settings**.
- Open **System Settings > Privacy & Security > Local Network** and allow access for WellenBieger.
- Open the settings. If WellenBieger shows a certificate there, it wants you to confirm it.

### No new values

The router answers, but repeats the same values. UniFi consoles pause their measurement at times: on a UDM Pro, pauses of up to 45 seconds were measured. The graph continues by itself with the next new value. Until then, the numbers show a dash.

### Sign-in failed

![Sign-in failed](screenshots/en-light/06-sign-in-failed.png)

The router rejects the sign-in. For UniFi, create a new API key and enter it in the settings.

### Still stuck?

Ask setup questions in [GitHub Discussions](https://github.com/appbieger/wellenbieger-app/discussions) and report bugs with **Give Feedback**. There is no email support.

## Remove WellenBieger

1. In the settings, under **General**, click **Reset All Settings…**. This also deletes the sign-in details in the Keychain, which otherwise stay on your Mac.
2. Click **Quit WellenBieger** there.
3. Move WellenBieger from the **Applications** folder to the Trash. You can delete the API key in UniFi Network.

## Privacy

WellenBieger only talks to your router. The address, the API key for UniFi, and the confirmed certificate are stored in the Keychain of your Mac, separately for each connection. Removing a connection deletes them. Names, bandwidths, and the order of the connections are stored in the settings of the app. The app has no tracking and no analytics, and it keeps no traffic history.
