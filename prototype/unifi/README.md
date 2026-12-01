# UniFi Traffic Monitor (Prototyp)

Menüleisten-App für macOS, die den aktuellen Internet-Traffic deiner UniFi Dream Machine Pro als Live-Graph der letzten 20 Sekunden zeigt (Download blau, Upload orange).

## Voraussetzungen

- macOS 14 oder neuer
- Xcode 15 oder neuer (oder die Xcode Command Line Tools)
- Ein lokaler API-Key deiner UDM Pro

## API-Key erstellen

1. Öffne UniFi Network auf deiner UDM Pro.
2. Gehe zu **Settings > Control Plane > Integrations**.
3. Klicke auf **Create API Key** und kopiere den Schlüssel. Er wird nur einmal angezeigt.

## Datenzugriff vorab testen

Prüfe im Terminal, ob die UDM Pro Werte liefert:

```bash
curl -sk -H "X-API-Key: DEIN_KEY" \
  https://192.168.1.1/proxy/network/api/s/default/stat/health \
  | jq '.data[] | select(.subsystem=="www") | {down: .["rx_bytes-r"], up: .["tx_bytes-r"]}'
```

## App starten

```bash
cd UniFiTrafficMonitor
swift run
```

Alternativ öffnest du `Package.swift` in Xcode und drückst **Run**.

In der Menüleiste erscheint `↓ –  ↑ –`. Klicke darauf, trage Host und API-Key ein und wähle **Speichern und starten**.

## Messmodi

- **Rate-Feld (stat/health):** Die UDM Pro liefert `rx_bytes-r` und `tx_bytes-r` (Bytes pro Sekunde) direkt.
- **Zähler-Differenz (stat/device):** Die App liest die kumulierten Byte-Zähler des Gateway-Uplinks und rechnet die Differenz pro Sekunde selbst aus.

Die Anzeige **Neue Werte** unten rechts zeigt, wie viele Abfragen einen geänderten Wert geliefert haben. Liegt sie deutlich unter der Gesamtzahl, aktualisiert die UDM Pro seltener als einmal pro Sekunde. Dann probierst du den anderen Modus aus.

## Bekannte Einschränkungen

- Beide Endpunkte gehören zur inoffiziellen Legacy-API und können sich mit Firmware-Updates ändern.
- Der API-Key liegt in `UserDefaults`, nicht im Schlüsselbund.
- Die App akzeptiert das selbstsignierte Zertifikat der UDM Pro, aber nur für den eingetragenen Host.
- Über `swift run` gestartet, ist die App nicht signiert und hat kein eigenes App-Bundle.
