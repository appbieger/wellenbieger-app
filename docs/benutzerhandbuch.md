# WellenBieger-Benutzerhandbuch

WellenBieger zeigt den Datenverkehr deiner Internetleitung live in der macOS-Menüleiste: Download und Upload der letzten 20 Sekunden, direkt aus deiner UniFi-Konsole statt aus deinem Mac gelesen. Erfordert macOS 14 Sonoma oder neuer.

> Die UI-Tests erzeugen die Screenshots in diesem Handbuch aus aufgezeichnetem Datenverkehr. Solange es einen Screenshot noch nicht gibt, fehlt das Bild.

[English version](user-guide.md)

## Einrichten

Du brauchst eine UniFi-Konsole mit UniFi Network 9.0.120 oder neuer in deinem lokalen Netz und einen API-Schlüssel. WellenBieger ist mit aufgezeichneten Antworten einer UniFi Dream Machine Pro getestet. Andere Konsolen werden von der Community unterstützt, ohne Gewähr.

Den Schlüssel legst du in UniFi Network unter **Settings > Control Plane > Integrations** an. Er wird nur einmal angezeigt.

1. Klick in der Menüleiste auf das WellenBieger-Symbol und dann auf **Einstellungen …**. WellenBieger hat kein Dock-Symbol.

   ![Popover vor dem Einrichten](screenshots/de-light/01-not-set-up.png)

2. Gib die Adresse der Konsole, zum Beispiel ihren Hostnamen, und den API-Schlüssel ein. Klick auf **Verbinden**. macOS fragt möglicherweise einmal nach dem Zugriff auf dein lokales Netz. Erlaube ihn, sonst erreicht WellenBieger die Konsole nicht.

   ![Einstellungen](screenshots/de-light/02-settings.png)

3. Meist kennt macOS das Zertifikat der Konsole nicht. WellenBieger zeigt dann den SHA-256-Fingerabdruck. Klick nur auf **Zertifikat vertrauen**, wenn er zu deiner Konsole gehört. Der API-Schlüssel wird erst danach gesendet. Ändert sich das Zertifikat später oder änderst du Adresse oder Schlüssel, fragt WellenBieger erneut.

   ![Zertifikat bestätigen](screenshots/de-light/03-certificate.png)

4. Trag die Bandbreite deiner Leitung für Download und Upload in Mbit/s ein. Sie ist das Maximum des Graphen. Ohne beide Werte zeigt WellenBieger nur Zahlen.

Um die App ohne Konsole auszuprobieren, klick auf **Demo starten** oder schalte in den Einstellungen den **Demo-Modus** ein. Die Demo spielt aufgezeichneten Datenverkehr ab.

## Graph

Klick auf den Eintrag in der Menüleiste, um den Graphen der letzten 20 Sekunden zu öffnen. Der Download ist blau und steht über der Linie, der Upload ist orange und steht darunter. Jede Richtung hat ihr eigenes Maximum: Reicht der Graph bis an den Rand, ist die Leitung voll. Eine Lücke bedeutet, dass WellenBieger länger als fünf Sekunden keine Werte bekam.

![Graph der letzten 20 Sekunden](screenshots/de-light/04-popover.png)

## Menüleiste

Die Menüleiste zeigt einen kleinen Graphen oder den aktuellen Download (↓) und Upload (↑) in Mbit/s.

## Menü

Klick mit der rechten Maustaste auf den Eintrag in der Menüleiste oder im Graphen auf **Mehr** (…), um das Menü zu öffnen:

![Menü](screenshots/de-light/07-menu.png)

- **Graph** und **Zahlen** legen fest, was die Menüleiste zeigt.
- **Einstellungen …** öffnet die Einstellungen.
- **Feedback geben** öffnet im Browser ein neues Issue auf GitHub, in dem die App- und die macOS-Version schon eingetragen sind.
- **Beenden** schließt die App.

## Probleme lösen

Ohne Verbindung wird der Graph grau, und statt der Zahlen steht ein Strich. WellenBieger versucht es jede Sekunde erneut. Lehnt die Konsole den API-Schlüssel ab, nur alle 30 Sekunden.

### Keine Verbindung

![Keine Verbindung](screenshots/de-light/05-no-connection.png)

- Prüf, ob dein Mac im selben Netz wie die Konsole ist und ob die Adresse stimmt.
- Öffne **Systemeinstellungen > Datenschutz & Sicherheit > Lokales Netzwerk** und erlaube WellenBieger den Zugriff.
- Öffne die Einstellungen. Zeigt WellenBieger dort ein Zertifikat, musst du es bestätigen.

### Keine neuen Werte

Die Konsole antwortet, wiederholt aber dieselben Werte. UniFi-Konsolen setzen die Messung zeitweise aus: An einer UDM Pro wurden Pausen von bis zu 45 Sekunden gemessen. Mit dem nächsten neuen Wert läuft der Graph von selbst weiter. Bis dahin steht statt der Zahlen ein Strich.

### Anmeldung fehlgeschlagen

![Anmeldung fehlgeschlagen](screenshots/de-light/06-sign-in-failed.png)

Die Konsole lehnt den API-Schlüssel ab. Leg einen neuen Schlüssel an und trag ihn in den Einstellungen ein.

### Hilft das nicht?

Stell Fragen zur Einrichtung in den [GitHub Discussions](https://github.com/appbieger/wellenbieger-app/discussions) und melde Fehler mit **Feedback geben**. Support per E-Mail gibt es nicht.

## Datenschutz

WellenBieger spricht nur mit deiner Konsole. Adresse, API-Schlüssel und bestätigtes Zertifikat liegen im Schlüsselbund deines Macs. **Verbindung entfernen** in den Einstellungen löscht sie. Die App enthält kein Tracking und keine Analyse und speichert keinen Verlauf des Datenverkehrs.
