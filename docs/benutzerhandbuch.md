# WellenBieger-Benutzerhandbuch

WellenBieger zeigt den Datenverkehr deiner Internetleitung live in der macOS-Menüleiste: Download und Upload der letzten 20 Sekunden, direkt aus deinen UniFi-Konsolen und FRITZ!Boxen statt aus deinem Mac gelesen. Erfordert macOS 14 Sonoma oder neuer.

> Die UI-Tests erzeugen die Screenshots in diesem Handbuch aus aufgezeichnetem Datenverkehr. Solange es einen Screenshot noch nicht gibt, fehlt das Bild.

[English version](user-guide.md)

## Einrichten

Du brauchst eines davon in deinem lokalen Netz:

- **UniFi:** eine UniFi-Konsole mit UniFi Network 9.0.120 oder neuer und einen API-Schlüssel. Den Schlüssel legst du in UniFi Network unter **Settings > Control Plane > Integrations** an. Er wird nur einmal angezeigt. WellenBieger ist mit einer UniFi Dream Machine Pro getestet.
- **FRITZ!Box:** eine FRITZ!Box, die Statusinformationen über UPnP überträgt. Ein Kennwort brauchst du nicht. Schalte die Einstellung in der FRITZ!Box ein, falls sie aus ist. WellenBieger ist mit aufgezeichneten Antworten einer FRITZ!Box 5530 Fiber mit FRITZ!OS 8.25 getestet.

Andere Geräte werden von der Community unterstützt, ohne Gewähr.

1. Öffne WellenBieger. Beim ersten Start erscheinen die Einstellungen mit **Verbindungen**. WellenBieger hat kein Dock-Symbol, es sitzt in der Menüleiste. Du kannst auch dort auf das Symbol klicken und direkt **UniFi …** oder **FRITZ!Box …** wählen. Siehst du das Symbol nicht, zum Beispiel weil die Menüleiste voll ist, öffne WellenBieger noch einmal im Finder oder über Spotlight: Dann erscheinen die Einstellungen.

   ![Popover vor dem Einrichten](screenshots/de-light/01-not-set-up.png)

2. Klick in den Einstellungen unter **Verbindungen** auf **Verbindung hinzufügen** und wähle die Art des Routers. Hast du sie schon in der Menüleiste gewählt, entfällt das. Die neue Verbindung öffnet sich in einem eigenen Fenster. Gib seine Adresse, zum Beispiel seinen Hostnamen, und bei UniFi den API-Schlüssel ein. Bei einer FRITZ!Box steht `fritz.box` schon drin. Klick auf **Hinzufügen**. WellenBieger verbindet sich und schließt das Fenster, sobald der Router antwortet. **Abbrechen** verwirft die neue Verbindung. macOS fragt möglicherweise einmal nach dem Zugriff auf dein lokales Netz. Erlaube ihn, sonst erreicht WellenBieger den Router nicht.

   ![Einstellungen für eine FRITZ!Box](screenshots/de-light/08-fritzbox.png)

   ![Einstellungen](screenshots/de-light/02-settings.png)

3. Meist kennt macOS das Zertifikat des Routers nicht. WellenBieger zeigt dann den SHA-256-Fingerabdruck. Klick nur auf **Zertifikat vertrauen**, wenn er zu deinem Router gehört. WellenBieger verbindet sich erst danach und schließt das Fenster, sobald der Router antwortet. WellenBieger merkt sich deinen Router. Eine FRITZ!Box kann sich ein neues Zertifikat ausstellen, zum Beispiel bei einer neuen Internetverbindung. Solange der Schlüssel darin gleich bleibt, fragt WellenBieger nicht erneut. Es fragt wieder, wenn der Router einen anderen Schlüssel zeigt oder wenn du die Adresse änderst. Ein anderer API-Schlüssel für dieselbe Adresse braucht keine neue Bestätigung. Fragt es unterwegs in einem fremden Netz, antwortet dort ein anderes Gerät: Vertrau ihm nicht.

   ![Zertifikat bestätigen](screenshots/de-light/03-certificate.png)

4. Öffne die Verbindung später mit dem Info-Knopf (ⓘ), um ihr einen Namen zu geben und festzulegen, ob sie in der Menüleiste erscheint. Unter **Bandbreite** ist bei einer FRITZ!Box **Automatisch vom Router** eingeschaltet: WellenBieger nimmt die Bandbreite, die sie meldet. Eine UniFi-Konsole meldet keine. Trag bei ihr die Bandbreite deiner Leitung für Download und Upload in Mbit/s ein, sonst siehst du nur Zahlen. Sie ist das Maximum des Graphen. **OK** übernimmt die Änderungen und verbindet sich neu, wenn du Adresse oder Schlüssel geändert hast. **Abbrechen** nimmt alle Änderungen zurück, auch eine neue Adresse oder einen neuen Schlüssel, die WellenBieger schon ausprobiert hat. Ein Zertifikat, das du für dieselbe Adresse bestätigt hast, bleibt bestätigt.

Die Liste zeigt jede Verbindung mit einem farbigen Punkt für ihren Zustand: grün, wenn sie verbunden ist, orange, während sie sich verbindet oder keine neuen Werte kommen, rot, wenn der Router nicht erreichbar ist oder die Anmeldung ablehnt, und grau vor der Anmeldung. Der Schalter in jeder Zeile blendet sie in der Menüleiste ein oder aus, der Info-Knopf (ⓘ) öffnet sie wieder. Du kannst beliebig viele Verbindungen hinzufügen, auch mehrere der gleichen Art. Zieh sie in die gewünschte Reihenfolge, oder klick mit der rechten Maustaste auf eine und wähl **Nach oben** oder **Nach unten**. Um eine zu löschen, öffne sie und klick auf **Verbindung entfernen …**. **Weboberfläche** oben im Fenster öffnet die UniFi-Konsole oder die FRITZ!Box in deinem Browser.

Um die App ohne Router auszuprobieren, klick auf **Demo starten** oder füg in den Einstellungen eine Verbindung **Demo** hinzu. Sie spielt aufgezeichneten Datenverkehr ab und läuft neben deinen anderen Verbindungen. **Eigenen Router verbinden** unter dem Graphen der Demo führt zu deinem Router. Die Demo kannst du danach in den Einstellungen entfernen.

## Allgemeine Einstellungen

Unter **Allgemein** schaltest du **Beim Anmelden öffnen** ein, damit WellenBieger mit deinem Mac startet, und legst fest, was die Menüleiste zeigt: einen Graphen oder Zahlen. **Alle Einstellungen zurücksetzen …** löscht nach einer Rückfrage alle Verbindungen, ihre Anmeldedaten im Schlüsselbund und bestätigte Zertifikate. WellenBieger startet danach wie beim ersten Mal, auch **Beim Anmelden öffnen** ist dann aus. **WellenBieger beenden** schließt die App.

Unter **Über** findest du die Version und Links zur Website, zu diesem Handbuch, zu **Feedback geben** und zur Datenschutzerklärung.

![Allgemeine Einstellungen](screenshots/de-light/09-general.png)

## Graph

Klick auf den Eintrag in der Menüleiste, um die Graphen der letzten 20 Sekunden zu öffnen, einen je Verbindung. Bei mehreren Verbindungen hat jede eine eigene Fläche mit ihrem Namen und den aktuellen Werten in Mbit/s, und das Maximum jeder Richtung steht am Rand ihres Graphen. Halt den Zeiger über einen Graphen, um den Zeitraum zu sehen. Ist ein Router nicht erreichbar oder lehnt er die Anmeldung ab, öffnet **Verbindung prüfen …** ihn in den Einstellungen. Ohne bekannte Bandbreite tut **Bandbreite eintragen …** dasselbe. Der Verkehr wird nicht addiert: Hängt ein Router hinter dem anderen, zeigen beide denselben Verkehr. Der Download ist blau und steht über der Linie, der Upload ist rot und steht darunter. Jede Richtung hat ihr eigenes Maximum: Reicht der Graph bis an den Rand, ist die Leitung voll. Eine Lücke bedeutet, dass WellenBieger länger als fünf Sekunden keine Werte bekam. Eine FRITZ!Box liefert etwa alle drei Sekunden einen neuen Wert. Deshalb hat ihr Graph weniger Punkte und läuft etwa drei Sekunden hinterher.

![Graph der letzten 20 Sekunden](screenshots/de-light/04-popover.png)

## Menüleiste

Die Menüleiste zeigt einen kleinen Graphen oder den aktuellen Download (↓) und Upload (↑) in Mbit/s. Mehrere Verbindungen stehen in der Reihenfolge der Einstellungen nebeneinander, getrennt durch einen dünnen Strich. Die Namen zeigt das Popover. Um die Graphen auch in der Menüleiste auseinanderzuhalten, trag im Fenster der Verbindung ein **Kürzel in der Menüleiste** mit bis zu vier Zeichen ein, zum Beispiel `LTE`. Es steht neben dem Graphen. Die Zahlen tragen dieses Kürzel, sonst das Symbol der Geräteart, bei zwei Geräten gleicher Art mit einer Nummer. Blendet macOS den Eintrag aus, weil die Menüleiste voll ist, schalte bei einigen Verbindungen **In der Menüleiste zeigen** aus.

## Menü

Klick mit der rechten Maustaste auf den Eintrag in der Menüleiste oder im Graphen auf das Zahnrad (⚙︎), um das Menü zu öffnen. Ein Klick auf das Zahnrad öffnet die Einstellungen.

![Menü](screenshots/de-light/07-menu.png)

- **Einstellungen …** öffnet die Einstellungen.
- **Feedback geben** öffnet im Browser ein neues Issue auf GitHub, in dem die App- und die macOS-Version schon eingetragen sind.
- **Beenden** schließt die App.

## Probleme lösen

Ohne Verbindung wird der Graph grau, in der Menüleiste auch gestrichelt, und statt der Zahlen steht ein Strich. WellenBieger versucht es jede Sekunde erneut. Lehnt der Router die Anmeldung ab, nur alle 30 Sekunden. Klick im Popover auf **Verbindung prüfen …**: Das Fenster der Verbindung sagt, was nicht stimmt und was du tun kannst.

### Keine Verbindung

![Keine Verbindung](screenshots/de-light/05-no-connection.png)

- Prüf, ob dein Mac im selben Netz wie der Router ist und ob die Adresse stimmt.
- Prüf bei einer FRITZ!Box, ob unter **Heimnetz > Netzwerk > Netzwerkeinstellungen** die Option **Statusinformationen über UPnP übertragen** eingeschaltet ist.
- Öffne **Systemeinstellungen > Datenschutz & Sicherheit > Lokales Netzwerk** und erlaube WellenBieger den Zugriff.
- Öffne die Einstellungen. Zeigt WellenBieger dort ein Zertifikat, musst du es bestätigen.

### Keine neuen Werte

Der Router antwortet, wiederholt aber dieselben Werte. UniFi-Konsolen setzen die Messung zeitweise aus: An einer UDM Pro wurden Pausen von bis zu 45 Sekunden gemessen. Mit dem nächsten neuen Wert läuft der Graph von selbst weiter. Bis dahin steht statt der Zahlen ein Strich.

### Anmeldung fehlgeschlagen

![Anmeldung fehlgeschlagen](screenshots/de-light/06-sign-in-failed.png)

Der Router lehnt die Anmeldung ab. Leg bei UniFi einen neuen API-Schlüssel an und trag ihn in den Einstellungen ein.

### Hilft das nicht?

Stell Fragen zur Einrichtung in den [GitHub Discussions](https://github.com/appbieger/wellenbieger-app/discussions) und melde Fehler mit **Feedback geben**. Support per E-Mail gibt es nicht.

## WellenBieger entfernen

1. Klick in den Einstellungen unter **Allgemein** auf **Alle Einstellungen zurücksetzen …**. Das löscht auch die Anmeldedaten im Schlüsselbund, die sonst auf deinem Mac bleiben.
2. Klick dort auf **WellenBieger beenden**.
3. Leg WellenBieger aus dem Ordner **Programme** in den Papierkorb. Den API-Schlüssel kannst du in UniFi Network löschen.

## Datenschutz

WellenBieger spricht nur mit deinem Router. Adresse, API-Schlüssel (bei UniFi) und bestätigtes Zertifikat liegen im Schlüsselbund deines Macs, getrennt für jede Verbindung. Wenn du eine Verbindung entfernst, werden sie gelöscht. Namen, Bandbreiten und die Reihenfolge der Verbindungen stehen in den Einstellungen der App. Die App enthält kein Tracking und keine Analyse und speichert keinen Verlauf des Datenverkehrs.
