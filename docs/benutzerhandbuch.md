# Benutzerhandbuch

WellenBieger sitzt in der Menüleiste und hat kein Dock-Symbol. Die App zeigt den Datenverkehr deiner Internetleitung und liest ihn aus deiner UniFi-Konsole.

## Einrichten

Du brauchst eine UniFi-Konsole in deinem lokalen Netz und einen API-Schlüssel. Den Schlüssel legst du in UniFi Network unter **Settings > Control Plane > Integrations** an.

1. Klick auf den Eintrag in der Menüleiste und dann auf **Einstellungen …**.
2. Gib die Adresse der Konsole, zum Beispiel ihren Hostnamen, und den API-Schlüssel ein. Klick auf **Verbinden**.
3. Meist kennt macOS das Zertifikat der Konsole nicht. WellenBieger zeigt dann den SHA-256-Fingerabdruck. Klick nur auf **Zertifikat vertrauen**, wenn er zu deiner Konsole gehört. Der API-Schlüssel wird erst danach gesendet. Ändert sich das Zertifikat später, fragt WellenBieger erneut.
4. Trag die Bandbreite deiner Leitung für Download und Upload in Mbit/s ein.

Adresse, API-Schlüssel und bestätigtes Zertifikat liegen im Schlüsselbund deines Macs. **Verbindung entfernen** löscht sie.

Um die App ohne Konsole auszuprobieren, klick auf **Demo starten** oder schalte in den Einstellungen den **Demo-Modus** ein. Die Demo spielt aufgezeichneten Datenverkehr ab.

## Menüleiste

Die Menüleiste zeigt einen kleinen Graphen oder den aktuellen Download (↓) und Upload (↑) in Mbit/s. Ohne Verbindung wird der Graph grau, und statt der Zahlen steht ein Strich.

## Graph

Klick auf den Eintrag in der Menüleiste, um den Graphen der letzten 20 Sekunden zu öffnen. Der Download ist blau und steht über der Linie, der Upload ist orange und steht darunter. Jede Richtung hat ihr eigenes Maximum, die Bandbreite deiner Leitung: Reicht der Graph bis an den Rand, ist die Leitung voll. Ohne Verbindung wird der Graph grau, und ein Hinweis erscheint.

## Menü

Klick mit der rechten Maustaste auf den Eintrag in der Menüleiste oder im Graphen auf **Mehr** (…), um das Menü zu öffnen:

- **Graph** und **Zahlen** legen fest, was die Menüleiste zeigt.
- **Einstellungen …** öffnet die Einstellungen.
- **Feedback geben** öffnet im Browser ein neues Issue auf GitHub, in dem die App- und die macOS-Version schon eingetragen sind.
- **Beenden** schließt die App.
