# Changelog

[![Buy Me A Coffee](https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png)](https://www.buymeacoffee.com/bausi2k)

## [Unreleased] – Temperatur, ruhige Einstellungen, Hund spitzt die Ohren

### Temperatur

- Neue Kachel „Temperatur CPU“: heißester CPU-Kern in °C, dazu GPU und die thermische Stufe von macOS; orange ab „erhöht“, rot bei „kritisch“
- Neues Diagramm „Temperatur“ mit CPU und GPU (gestrichelt); Abschnitte mit erhöhter thermischer Stufe sind hinterlegt
- Der Dienst misst die Temperatur bei jedem Snapshot über den SMC (ohne Root); neue Spalten `t_cpu`, `t_gpu`, `t_level`, ältere Daten bleiben ohne Temperatur

### Sonstiges


- Warnung: der wachsame Hund spitzt alle 5 s für 1 s die Ohren (neues Symbol `hixup.dog.alert.ears` mit Ebene „Ohr“), statt als Ganzes zu wackeln; wie im Design vorgesehen

- Beim Auf- und Zuklappen der Feineinstellung blitzt in den Einstellungen kein Rollbalken mehr auf; das Fenster wächst mit dem Inhalt
- Das Einstellungsfenster wächst im Takt der Klapp-Animation nach unten, statt kurz leere Flächen zu zeigen

## [0.11.0] – Eigene Hunde und ruhigere Leistungs-Kachel

### Ruhigere Leistungs-Kachel

- Die Live-Leistung misst standardmäßig alle 3 s und mittelt über 15 s; Füllung und Balken gleiten in 2,5 s zum neuen Wert
- Neue Einstellung „Quick Power Updates“ (Darstellung): der frühere Takt mit Messung jede Sekunde, 5-s-Mittel und 1,2-s-Übergang
- Im ruhigen Modus misst die App im Vordergrund nur noch ein Drittel so oft

### Eigene Hunde

- Eigene Hunde-Symbole im Asset-Katalog statt `dog.fill`: sechs SF Symbols (`hixup.dog.sit`, `hixup.dog.alert`, `hixup.dog.run.1` … `.4`), in Ebenen aufgeteilt
- Alles gut: der Hund sitzt still, ohne Pulsieren; ohne Daten sitzt er blass
- Warnung: der Hund steht wachsam, alle 4 s bewegen sich Rute und Beine
- Kritisch: der Hund galoppiert in vier Phasen (ein Sprung 0,72 s), mit heraushängender Zunge als zweiter Farbe
- Alles nur bei aktiver App und ohne „Bewegung reduzieren“; sonst steht der Hund still in seiner Haltung. VoiceOver nennt die Stimmung

## [0.10.0] – Kennzahl-Kacheln mit Ampel und Füllstand

### Kacheln mit Füllstand

- Die Kennzahl-Kacheln füllen sich dezent von links nach ihrem Wert, in der Zustandsfarbe (grau, orange, rot); Füllung und Mini-Balken gleiten statt zu springen
- Freier Speicher und CPU nach Prozent; Leistung relativ zum Netzteil, am Akku relativ zum Höchstwert im Zeitraum; Alarme ohne Füllung

### Kennzahl-Kacheln mit Ampel

- Der Wert steht rechts unten und größer (34 pt); die Kacheln sind flach, Details stehen links neben dem Wert
- Leistung: dünner Balken mit den Anteilen von CPU, GPU, Neural Engine, RAM und Rest, darunter zwei kurze Zahlenzeilen; Netzteil und der Hinweis zu externen Bildschirmen stehen im Tooltip
- Fix: *CPU gesamt* zeigte „–“, wenn der letzte Diagrammpunkt die erste Messung nach einem Neustart des Dienstes war; jede Kachel nimmt jetzt den neuesten vorhandenen Wert
- Farbe nach Zustand: grau normal, orange über der Schwelle, rot bei anhaltendem Alarm (Speicher knapp oder Speicherdruck kritisch, Gesamt-CPU über Mindestdauer, kritischer Alarm im Zeitraum). Orange und Rot zeigen zusätzlich ein Warnsymbol, VoiceOver nennt den Zustand

### Leistungskachel springt nicht mehr

- Startet die Live-Messung neu, zeigt die Kachel in den ersten Sekunden die Aufteilung des Dienstes; die Zeile ist immer reserviert (notfalls mit Platzhaltern), damit die Kachel ihre Höhe behält

### Dashboard im Hintergrund ruhig

- Der Hund im Dashboard-Kopf bewegt sich nur noch, wenn Hixup aktiv ist und *Bewegung reduzieren* aus ist. Die endlose Animation zwang vorher die ganze Seite bei jedem Bild zu neuem Layout. Gemessen nach dem Fix: 0,5 % CPU-Zeit über 60 s bei offenem Dashboard im Hintergrund

### Leistung aufgeteilt

- **Neue Quelle für die Gesamtleistung:** der SMC-Sensor `PSTR` (jede Sekunde, ohne Root) statt des Akku-Treibers, der nur etwa jede Minute aktualisiert. Ohne SMC-Wert nutzt Hixup den echten Minutenmittelwert des Akku-Treibers statt eines Momentwerts
- **Zweistufig:** Ist die App aktiv und das Dashboard sichtbar, misst die Kachel *Leistung Mac · live* jede Sekunde selbst (gemittelt über 5 s, Gesamtwert und Aufteilung aus demselben Fenster). Im Hintergrund misst nur der Dienst im eingestellten Intervall; Live-Werte kommen nicht in die Datenbank

- Alle Kennzahl-Kacheln sind gleich hoch; die Aufteilung steht kompakt in einer Zeile (*CPU 0,6 · GPU 0,0 · RAM 0,2 · Rest 4,5 W*)
- Die Kachel *Leistung Mac* zeigt darunter die Aufteilung auf CPU, GPU, RAM (und die Neural Engine, wenn sie arbeitet) sowie den Rest für Bildschirm, SSD und Anschlüsse
- Hinweis unter dem Wert: externe Bildschirme zählen nicht mit; dazu Netzteil-Nennleistung oder die Ladeleistung des Akkus
- Der Marker-Bericht hat einen Block *Leistung* mit der höchsten Leistung im Fenster und ihrer Aufteilung
- Quelle der Aufteilung ist Apples Energiemodell (IOReport, ohne Root); fehlt es, bleibt es bei der Gesamtleistung

### Ursachenanalyse P1: Diagnoseberichte, Eigenlast, Anonymisierung

- Tiefenmessung am Marker: Diagnoseberichte von macOS (Hänger, Stocken, Absturz, Speicher-Notabschaltung, CPU-, Aufweck-, Schreib- und Ressourcenberichte) von 5 min vor dem Marker bis zum Ende der Messung; gespeichert werden nur App, Art und Zeit. Interne Telemetrie (Analytics, SFA, proactive_event_tracker) wird ignoriert
- Neuer Befund *Diagnosebericht von macOS* (Mittel), wenn im Fenster ein Hänger, Stocken, Absturz oder eine Speicher-Notabschaltung liegt
- Hixup weist die Dauer und CPU-Zeit der eigenen Tiefenmessung aus (am Gerät 0,7 s), damit die Messung nicht selbst als Ursache erscheint
- Der Bericht ersetzt Benutzer- und Rechnernamen durch ‹Benutzer› und ‹Mac›

### Einstellungen mit Reitern

- Das Einstellungsfenster ist in Reiter gegliedert: Alarme, Messung (mit *Immer erfassen*), Marker, Darstellung, Datenschutz
- Änderungen gelten sofort: Hixup speichert nach 0,5 s ohne weitere Änderung, der Knopf *Sichern* entfällt. Geschrieben wird nur, wenn sich ein Wert wirklich geändert hat

### Ursachenanalyse P1: Bluetooth/WLAN-Konflikt

- Tiefenmessung am Marker: verbundene Bluetooth-Tastaturen, Mäuse/Trackpads und Headsets (nur Anzahl, keine Namen), Headset im Telefonie-Modus (Eingang läuft mit höchstens 16 kHz). Ohne Bluetooth- oder Mikrofon-Freigabe, weil nur Geräteeigenschaften aus IOKit und CoreAudio gelesen werden
- Neuer Befund *Bluetooth/WLAN-Konflikt*: WLAN im 2,4-GHz-Band oder iPhone-Hotspot plus mindestens zwei Bluetooth-Eingabegeräte (Mittel), mit Headset im Telefonie-Modus Hoch; Empfehlung 5-GHz-Netz, Kabel oder Hotspot per USB, Headset über eigenen Dongle

### Immer erfassen: Liste mit +/−

- Die Prozesse unter *Immer erfassen* stehen in einer Liste mit +/− statt in einem Freitextfeld
- **+** wählt aus den laufenden Prozessen (dieselben Namen, die Hixup misst; mit Suche und App-Symbol) oder nimmt einen anderen Namen an; **−** oder die Entf-Taste entfernen die Auswahl. Leere Namen und Duplikate werden ignoriert

### Ursachenanalyse P1: Netzwerk und Funk

- Tiefenmessung am Marker: physische Schnittstelle unter einem VPN mit eigenem Ping zum lokalen Gateway, Erkennung eines iPhone-Hotspots (Netz 172.20.10.0/28, gespeichert wird nur ja/nein) und WLAN-Funkwerte (Band, Kanal, RSSI, Rauschen, Senderate) ohne SSID/BSSID und ohne Ortungsfreigabe
- **Geändert:** *Netzwerkprobleme* bewertet das lokale Gateway (über 20 ms oder über 1 % Verlust) statt des Gateways hinter dem VPN. Beispiel 16.12.: 71 ms durch den Tunnel, lokal 7 ms → kein Befund mehr
- Neuer Befund *VPN-Strecke*: Paketverlust im Tunnel ab 5 % (Mittel) oder doppelte übliche Tunnel-Latenz der letzten 7 Tage (Niedrig, ab 3 früheren VPN-Markern)
- Bericht: WLAN-Zeile, iPhone-Hotspot, VPN-Tunnel-Gateway (nur Info) und lokales Gateway

### Ursachenanalyse P1: CPU-Last je App

- Prozesse merken sich ihre App (äußerste `.app` im Pfad), damit Helfer wie "Google Chrome Helper (Renderer)" zur App zählen
- Marker-Diagnose: Eine App, die zusammen mit ihren Helfern mindestens 15 s über 80 % CPU liegt, ist ein Befund *Hohe CPU-Last* (Mittel), z. B. LaunchBar mit 84 %. Die Alarm-Regel bleibt unverändert bei 200 % / 120 s, es gibt keine zusätzlichen Mitteilungen

### Ursachenanalyse P1: Speicher und Auslagerung

- Neue Messwerte im 5-s-Takt: Pageins und Pageouts pro Sekunde, belegter Swap und der Speicher-Footprint je Prozess; die Top 5 nach Speicher sind immer in der Auswahl (z. B. eine VM ohne CPU-Last)
- Tiefenmessung am Marker: Top 5 nach Footprint über alle Benutzer per `top` (inkl. WindowServer)
- **Geändert:** Speicherknappheit meldet nicht mehr bei wenig freiem Speicher allein. Befund nur bei Speicherdruck *Warnung/kritisch* oder bei anhaltenden Pageins mit wachsendem Swap; wenig freier Speicher bleibt als Info-Zeile im Bericht
- Bericht: neuer Block *Speicher* mit Pageins/Pageouts, komprimiertem Speicher, Swap-Zuwachs und Top Footprint; bei einer VM der Hinweis auf ihre RAM-Einstellung

### Fix: Agent startete aus alter Build-Kopie

- launchd löst den Login-Dienst per Bundle-ID auf und hat den Agent aus `.build/release` statt aus `/Applications` gestartet; neue Agent-Funktionen kamen so nicht an. `scripts/build-release.sh` meldet seine Build-Kopie nach dem DMG-Bau bei LaunchServices ab

### Leistung des ganzen Macs

- Der Agent misst zusätzlich die Leistungsaufnahme des ganzen Macs inklusive Display (`SystemLoad` aus der Akku-Telemetrie `PowerTelemetryData`, ohne Root, auch am Netzteil; Desktop-Macs ohne Akku liefern keinen Wert)
- Kachel "Leistung Mac" und Diagramm "Leistung Mac gesamt" mit der geschätzten Energie der Apps als gestrichelter Linie; ohne Telemetrie bleibt die bisherige Anzeige
- Neue Spalte `sys_power` in der Datenbank; ältere Snapshots haben keinen Wert

### Dashboard mit Charakter

- Neuer Kopf: Hixup als Hund, der zum Status passt (döst, spitzt die Ohren, schlägt an), dazu vier große Zahlen (freier Speicher, CPU gesamt, Energie, Alarme im Zeitraum); neue Marker lassen eine kurze Welle am Hund erscheinen
- Unter jedem Diagramm eine Kennzahlenleiste: Min, Ø, Max und wie lange der Wert jenseits der Schwelle lag (`SeriesSummary`)
- Diagramme und App-Tabelle füllen ihre Zeile gleich hoch, ohne Lücken
- Ereignisse mit Vorschau rechts (mögliche Ursachen); Doppelklick oder "Details…" öffnet das Detailfenster
- Einstellung "Ton beim Setzen" für Marker (Standard an wie bisher)
- "Energie" heißt jetzt "Energie der Apps (geschätzt)": Der Wert ist die Summe der erfassten Apps (CPU-Schätzung des Systems) und nicht die Leistung des ganzen Macs
- Die Schwellen-Beschriftung beim freien Speicher liegt unter der Linie, und unter der App-Tabelle bleibt kein leerer Streifen mehr

### Absturzberichte (Sentry, Opt-in)

- Neue Einstellung "Absturzberichte senden" (Abschnitt Datenschutz, Standard aus): App und Agent melden Abstürze und Hänger an Sentry (EU-Region), ohne Messwerte, Prozessnamen oder persönliche Daten; gilt ab dem nächsten Start
- DSN über die Build-Einstellung `SENTRY_DSN` (lokal in `Config/Local.xcconfig`, im Release über die GitHub-Variable); ohne DSN bleibt Sentry aus
- Release-Workflow lädt die dSYM-Symbole mit `SENTRY_AUTH_TOKEN` hoch, damit Stacktraces lesbar sind

### Fix: Hixup verschwindet ohne Absturz

- macOS hat die App über "Automatic Termination" still beendet, sobald kein Fenster offen war (kein Absturzbericht). App und Agent schalten das jetzt ab (`NSSupportsAutomaticTermination = false` und `AutomaticTerminationGuard` beim Start)

### Dock-App mit Menüleisten-Helfer

- Hixup verhält sich wie Docker Desktop: Mit Menüleisten-Symbol steht die App nur im Dock, solange ein Fenster offen ist; danach läuft sie als Helfer in der Menüleiste weiter. Ohne Menüleisten-Symbol bleibt das Dock-Symbol immer
- Fix: Das Schließen des Dashboards hat die ganze App beendet (SwiftUI beendet Apps mit einem einzigen `Window`); jetzt läuft sie weiter
- Erneutes Öffnen oder Dock-Klick ohne Fenster öffnet das Dashboard
- Ablage-Menü: "Dashboard öffnen" (⌘0) und "Marker setzen" (⌃⌥⌘H)

### App-Icon: hörbarer Hix

- An der Spitze der EKG-Kurve strahlen Schallbögen nach rechts ab (der hörbare "Hix"); ab 64 px drei Bögen, bei 32–63 px zwei, darunter keine, damit kleine Größen lesbar bleiben

## [0.9.0] – Hixup schnüffelt Alarme

Alarme lassen sich wie Marker analysieren (Detailfenster, Tiefenmessung, KI-Bericht), der Empfindlichkeits-Regler läuft über die volle Breite, die README ist auf Stand (Architektur, Weiterarbeiten, offene Punkte).

### Fix: Empfindlichkeits-Regler

- Der Regler in den Einstellungen nutzt jetzt die volle Breite; die Namen Labrador, Border Collie und Dobermann stehen exakt unter den drei Haltepunkten (vorher begann die Spur erst bei rund 55 % der Breite, weil das Formular eine leere Beschriftungsspalte reservierte)

### Alert-Details und KI-Export

- Ein Klick auf einen Alarm im Dashboard öffnet dasselbe Detailfenster wie ein Marker: Auslöser mit Wert und Schwelle, Tiefenmessung, Messwert-Tabelle, mögliche Ursachen und Berichtsvorschau mit Kopieren und Sichern
- Der Agent misst beim Auslösen eines Alarms einmalig Netzwerk, Swap, Thermik und Speicherdruck (`AlertDetailRecorder`) und speichert sie am Alarm (`Alert.system`); die Messung läuft nach der Benachrichtigung und hält sie nicht auf
- Der Bericht unterscheidet Marker ("Nutzer bemerkt Ruckler") und Alarme ("Regel hat ausgelöst"); Speicherdruck-Alarme zeigen Stufennamen statt Zahlen
- `EventStore.setAlertDetail`; `MarkerReportService.report(forAlerts:)` und `insight(forAlert:)`
- Ältere Alarme haben keine Tiefenmessung; der Bericht weist darauf hin
- 255 Tests; Bericht mit einem echten Alarm geprüft

## [0.8.0] – Hixup hört zu

Marker mit Notiz: Nach dem Hotkey fragt ein kleines Feld "Was hakt?", die Notiz lässt sich im Detailfenster ändern und fließt in den KI-Bericht ein.

### Marker mit Notiz

- Nach dem Hotkey (⌃⌥⌘H) erscheint ein kleines Eingabefeld "Was hakt?": Enter speichert, Esc oder 8 s ohne Eingabe schließen es. Der Marker selbst ist sofort gespeichert; das Feld nimmt Tastatureingaben an, ohne die aktive App zu wechseln
- Im Marker-Detailfenster lässt sich die Notiz jederzeit ändern oder entfernen; sie erscheint im KI-Bericht
- `EventStore.setMarkerNote`, `MarkerRecorder.updateNote` (Leerraum entfernt, leer = keine Notiz, höchstens 200 Zeichen)
- 243 Tests

## [0.7.0] – Hixup auf Samtpfoten

Speicherdruck als Alarm und ein deutlich ressourcenschonenderer Betrieb: im Ruhezustand rund 0,3 % CPU und 30 MB statt 2,3 % und 55–75 MB.

### Ressourcenschonender Betrieb

- Gemessen im Ruhezustand (nur Menüleiste): CPU von rund 2,3 % auf rund 0,3 %, Speicher von 55–75 MB auf rund 30 MB (Release-Build); der Hintergrunddienst lag schon bei 0,2 % CPU und 9 MB
- Status und Verlauf werden aus einem einzigen Lesevorgang berechnet (`StatusService.overview`) statt dieselben 120 Snapshots doppelt zu dekodieren
- Datenbankzugriffe laufen im Hintergrund statt im Hauptthread
- Popover und Dashboard aktualisieren nur, solange ihr Fenster tatsächlich sichtbar ist (`WindowVisibility`); sonst alle 20 s nur für das Menüleisten-Symbol; geschlossene Dashboards geben ihre Daten frei
- Diagrammpunkte kommen aus eigenen Spalten (`avail`, `cpu_sum`, `energy_sum`, `sys_cpu`) statt aus dem JSON; ältere Zeilen werden weiter korrekt gelesen (Migration ohne Neuberechnung)
- Die Rangliste im Dashboard nutzt höchstens 120 gleichmäßig verteilte Messpunkte
- Dashboard-Takt je Zeitraum: 1 Std. 10 s, 24 Std. 60 s, 14 Tage 300 s
- Unveränderte Daten lösen keine Neuberechnung der Ansichten mehr aus
- 236 Tests

### Speicherdruck als Alarm

- Der Agent misst den Speicherdruck (`kern.memorystatus_vm_pressure_level`) bei jeder Messung; `Snapshot.memoryPressure` ist optional, alte Daten bleiben lesbar
- Neue Standardregeln "Speicherdruck erhöht" (Warnung, ab Stufe Warnung, Mindestdauer wie der Speicher-Alarm) und "Speicherdruck kritisch" (kritisch, ab Stufe kritisch, Mindestdauer höchstens 30 s)
- Einstellung "Speicherdruck-Alarm" (Feineinstellung, standardmäßig an)
- Popover, Verstöße und Benachrichtigung nennen die Stufe ("Speicherdruck: Warnung") statt Prozentzahlen
- Die Spitzen im Dashboard gewichten hohen Druck mit; die Marker-Einschätzung nutzt den höchsten Druck im Fenster
- 230 Tests; Messwert auf dem Mac geprüft

## [0.6.0] – Hixup schnüffelt

Marker-Details mit Ursachen-Einschätzung und Berichtsvorschau, volle Prozessnamen und Hixup selbst nur noch bei echter Last in der Rangliste.

### Marker-Details und Einschätzung

- Klick auf einen Marker im Dashboard öffnet ein Detailfenster: Tiefenmessung und Messwert-Tabelle, mögliche Ursachen mit Einstufung (Hoch / Mittel / Niedrig) und Begründung, Vorschau des KI-Berichts mit Zeichenzahl sowie Kopieren und Sichern
- Das Fenster erklärt, was an die KI geht: Hixup sendet nichts selbst; der Bericht verlässt die App nur per Kopieren oder Sichern; enthalten sind Prozessnamen, Messwerte und Systemdaten, nicht enthalten Dateiinhalte, Dateinamen und Benutzername
- `MarkerDiagnosis`: regelbasierte Heuristik für Speicherknappheit, CPU-Last, Energie, Thermik, Netzwerk und Hixup selbst; Schwellen aus den Einstellungen; ohne Auffälligkeit erscheint "Keine Ursache in den Messwerten sichtbar"
- Die Einschätzung steht auch im exportierten Bericht ("heuristisch, kann falsch sein") und lässt sich im Detailfenster abschalten
- `MarkerMetrics` teilen sich Bericht und Detailfenster; 215 Tests

### Fix: Prozessnamen und Hixup in der Rangliste

- Prozessnamen kommen aus dem Programmpfad statt aus `proc_name` und sind nicht mehr auf ca. 31 Zeichen gekürzt (z. B. "Google Chrome Helper (Renderer)")
- Hixup und der Hintergrunddienst erscheinen in der Rangliste der ressourcenhungrigsten Apps nur noch, wenn sie selbst auffällig viel verbrauchen
- 195 Tests

## [0.5.0] – Hixup apportiert

Marker mit Tiefenmessung (Speicherdruck, Swap, Thermik, Netzwerk), Export der Marker als Bericht für KI-Analysen, Fokus-Fix und Notarisierungs-Doku.

### Marker-Export für KI-Analysen

- Dashboard → Ereignisse → "Für KI exportieren": erzeugt einen Markdown-Bericht (Zwischenablage oder Datei) für alle Marker des Zeitraums; Rechtsklick auf einen Marker exportiert nur diesen
- Inhalt: Einleitung mit Analyseauftrag, Systeminfos (Modell, Chip, RAM, macOS, Betriebszeit), Messintervall und Schwellen, je Marker die Tiefenmessung (Speicherdruck, Swap, Thermik, Netzwerk), Tabelle "Ø davor / beim Marker / Spitze" für Speicher, CPU und Energie, die fünf ressourcenhungrigsten Apps und Alerts im Fenster von ±5 Minuten, Hinweis auf Messlücken
- Bericht auf Deutsch oder Englisch je nach Spracheinstellung; er enthält nur Prozessnamen und Messwerte
- `MarkerReportBuilder` (rein berechnend) und `MarkerReportService` im Core
- 189 Tests; Bericht mit echten Messdaten geprüft

### Tiefenmessung am Marker

- Beim Setzen eines Markers (Hotkey oder Button) misst Hixup einmalig zusätzliche Werte und speichert sie am Marker: Speicherdruck, Swap-Nutzung, thermischer Zustand, Energiesparmodus sowie Netzwerk (aktive Schnittstelle: WLAN / Ethernet / VPN, Latenz und Paketverlust zum Router und zu 1.1.1.1)
- Der Marker wird sofort gespeichert, die Tiefenmessung (Ping, bis ca. 4 s) folgt im Hintergrund
- Neue Spalte `markers.detail` mit Migration für bestehende Datenbanken
- Hinweis: Für die Internet-Latenz sendet Hixup drei Pings an 1.1.1.1
- 175 Tests; echte Werte auf dem Mac geprüft

### Fix: Fokus-Diebstahl (Ursache)

- SwiftUIs `MenuBarExtra` ruft den Setter von `isInserted` fortlaufend mit dem aktuellen Wert auf; `VisibilityModel` aktivierte dabei jedes Mal die App. Jetzt ist ein unveränderter Wert ein No-op, aktiviert wird nur beim echten Einschalten des Dock-Symbols. Ursache per `lldb`-Backtrace gefunden, Fix per Fokus-Messung bestätigt

- Doku: Schritte zur Notarisierung (`docs/notarization.md`)

## [0.4.0] – Hixup mit Hundeblick

Eigenständige App mit optionalem Dock-Symbol, Deutsch und Englisch, Empfindlichkeit nach Hunderasse, Hunde-Wording sowie aufgeräumtes Popover, Dashboard und Einstellungen.

### Fix: Fokus-Diebstahl

- Hixup holte sich nach dem Start wiederholt den Fokus; der Wechsel zu anderen Apps war kaum möglich. Die Aktivierung läuft nur noch beim bewussten Einschalten des Dock-Symbols, und die Aktivierungsrichtlinie wird nur bei einer Änderung gesetzt

### Einstellungen aufgeräumt

- Gruppen: Alarme (Empfindlichkeit und Feineinstellung), Messung, Immer erfassen, Darstellung (Sprache, Dock, Menüleiste), Marker
- Jede Gruppe mit einer kurzen Erklärung
- 161 Tests

### Dashboard aufgeräumt

- Diagramme im 2×2-Raster (Speicher, CPU, Energie, Ressourcenhungrigste Apps); Schwellenlinien mit Beschriftung (Werte aus den Einstellungen)
- Tooltip beim Überfahren der Diagramme (Wert und Zeit); Alerts als Punkte auf der Kurve statt senkrechter Linien
- Ressourcenhungrigste Apps als Tabelle (Name, CPU, Energie, Speicher)
- Ereignisse nach Tag gruppiert (`DayGrouping`), Filter Alle / Alerts / Marker
- 161 Tests

### Popover aufgeräumt

- Verstöße in einer Zeile: "9 % (Schwelle unter 15 %), seit 1 Min."; ein Chip "Beobachtung" ersetzt "noch kein Alarm"
- Ressourcenhungrigste Apps: nur die Top 3 mit Hauptkennzahl (z. B. "CPU 240 %"); Details per Klick
- Fußbereich getrennt in Aktionen (Marker, Dashboard) und System (Dienst, Einstellungen, Beenden)
- Dauer- und Kennzahl-Texte als getestete Funktionen in `StatusPresentation`
- 158 Tests

### Eigenständige App

- Hixup startet als normale App mit Dock-Symbol und öffnet das Dashboard als Hauptfenster
- Einstellungen: "Im Dock anzeigen" und "Menüleisten-Symbol anzeigen"; der Wechsel gilt sofort (`NSApplication.setActivationPolicy`). Mindestens eines von beiden bleibt aktiv (`AppVisibility`), damit die App erreichbar bleibt
- Ohne Dock-Symbol startet Hixup wie bisher nur in der Menüleiste
- 155 Tests

### Englische Version

- `L10n`: prozessweite Lokalisierung (Deutsch/Englisch) über `.strings`-Dateien im Core; der deutsche Text dient als Schlüssel, fehlende Übersetzungen fallen auf Deutsch zurück
- Einstellungen: Sprache `System` / `Deutsch` / `English`; Wechsel gilt sofort ohne Neustart. `System` folgt der bevorzugten Systemsprache (Fallback Englisch)
- Die Sprache steht in `settings.json` (`language`), damit der Agent Benachrichtigungen in derselben Sprache sendet
- Bereits gespeicherte Alerts behalten die Sprache, in der sie entstanden sind
- 150 Tests (inkl. Prüfung, dass jeder deutsche Schlüssel eine englische Übersetzung hat)

### Hunde-Wording

- "Größte Verursacher" heißt jetzt "Ressourcenhungrigste App" (Popover und Dashboard)
- Statuszeile mit Hundestimmung: "Alles ruhig, Hixup döst." / "Hixup spitzt die Ohren." / "Hixup schlägt an!", dazu die hungrigste App
- Alarm-Benachrichtigungen bleiben sachlich
- 144 Tests

### Empfindlichkeit nach Hunderasse

- `SensitivityLevel`: Labrador (gelassen), Border Collie (Standard), Dobermann (wachsam) setzen alle Schwellen und Mindestdauern auf einmal
- Einstellungen: Schieberegler mit drei Stufen; die Feineinstellung bleibt aufklappbar, abweichende Werte zeigen "Individuell"
- 141 Tests

## [0.3.0] – Regeln, Gesamt-CPU und Spitzen

Konfigurierbare Regel-Schwellen, Gesamt-CPU-Metrik inkl. `kernel_task`, Lastspitzen im Dashboard sowie CI-, Dependabot- und Release-Pipeline.

### Spitzen im Dashboard

- `SnapshotStore.peakSnapshots`: je Zeitabschnitt der Snapshot mit der hoechsten Belastung (CPU, Energie, Speicherdruck) statt jedem n-ten
- Neue Spalte `snapshots.load` (Migration fuer bestehende Datenbanken; alte Zeilen zaehlen als 0)
- Dashboard-Diagramme nutzen Spitzen; Verursacher bleiben aus gleichmaessigen Stichproben berechnet
- 134 Tests

### Gesamt-CPU

- `SystemCPUCollector`: Gesamtauslastung aller Kerne aus `host_processor_info` (Tick-Differenz); erfasst auch Last ohne Prozesszuordnung, etwa `kernel_task`
- `Snapshot.systemCPUPercent` (optional; alte Snapshots bleiben lesbar)
- Neue Metrik und Regel "Gesamt-CPU-Last hoch" (Standard: ueber 90 % fuer 120 s, Warnung), Schwelle in den Einstellungen
- Popover-Kachel und Dashboard-Diagramm zeigen "CPU gesamt" (0 bis 100 %, mit Schwellenlinie); ohne Daten bleibt die Summe der Top-Prozesse als Rueckfall
- 128 Tests; Werte im laufenden Agent gegen `top` geprueft

### Regel-Einstellungen

- Schwellen und Mindestdauern der Standardregeln in den Einstellungen: Speicher knapp (%), Prozess-CPU (%), Prozess-Energie (W), Mindestdauer fuer Speicher und fuer CPU/Energie; Button "Standardwerte"
- `settings.json` bekommt die neuen Felder; aeltere Dateien laufen mit Standardwerten weiter; Werte werden begrenzt
- Der Agent baut die Regeln bei jeder Messung aus den Einstellungen; `RuleEngine.update(rules:)` behaelt den Zustand nur fuer unveraenderte Regeln
- Die App bewertet den Status mit denselben Regeln (`StatusService(evaluatorProvider:)`), damit Popover und Benachrichtigung uebereinstimmen
- 118 Tests; Ende-zu-Ende geprueft: Speicherschwelle auf 90 % loeste im laufenden Agent einen Alarm aus

### Release-Pipeline

- Dependabot (woechentlich) fuer GitHub Actions und Swift-Pakete
- CI (`.github/workflows/ci.yml`): `swift test` und unsignierter Release-Build auf `macos-26`
- `scripts/build-release.sh`: Release-Build und DMG; mit `DEVELOPER_ID`, `TEAM_ID`, `NOTARY_PROFILE` signiert und notarisiert
- Release-Workflow (`release.yml`) baut bei `v*`-Tags ein unsigniertes DMG und legt ein GitHub-Release an
- Notarisierte Verteilung braucht das bezahlte Apple Developer Program (Developer-ID-Zertifikat); bis dahin sind Releases unsigniert
- CI laeuft auf `macos-26`; der Energiezaehler-Test wird auf virtuellen CI-Runnern uebersprungen (dort kein Energy Accounting)

## Einstellungen und Hotkey

- Einstellungsfenster (Popover -> "Einstellungen"): Messintervall (Standard 5 s), Prozesse pro Messung, Aufbewahrung, immer erfasste Prozesse; schreibt `settings.json`, der Agent uebernimmt es bei der naechsten Messung
- Globaler Hotkey ⌃⌥⌘H setzt einen Marker (Carbon `RegisterEventHotKey`, keine Berechtigung noetig); laeuft im Agent, also auch bei beendeter App
- Button "Marker setzen" im Popover
- `MarkerRecorder` und `AgentSettings.parseWatchedNames` im Core, getestet
- 108 Tests; der Hotkey selbst ist nicht automatisch testbar (Tastendruck braucht Bedienungshilfen-Rechte)

## Dashboard

- Dashboard-Fenster (aus dem Popover per "Dashboard öffnen"): Statuskopf, Zeitraum 1 Std. / 24 Std. / 14 Tage
- Diagramme fuer freien Speicher (mit Schwelle), CPU und Energie; Alerts (rot/orange) und Marker (blau) als senkrechte Linien
- Verursacher ueber den gewaehlten Zeitraum als Balkendiagramm
- Ereignisliste: Klick auf einen Alert oder Marker hebt den Zeitpunkt in allen Diagrammen hervor
- `HistoryService` und `SnapshotStore.sampledSnapshots` (SQL-seitig ausgeduennt, max. ca. 400 Punkte); lange Zeitraeume zeigen dadurch Stichproben, kurze Spitzen koennen fehlen
- 103 Tests

## Menueleisten-Popover

- Klick auf das Menueleisten-Symbol zeigt ein Popover: Status mit Ampelfarbe und Schlagzeile, Kacheln mit Verlauf (Speicher, CPU, Energie), ueberschrittene Schwellen, groesste Verursacher mit Balken und Gruenden
- Das Menueleisten-Symbol wechselt bei Warnung und Kritisch die Form (monochromes SF Symbol)
- `StatusService` (Store -> Status und Verlauf) und `StatusPresentation` (Texte, Symbole) im Core, getestet; `StatusModel` aktualisiert die App alle 5 s
- `ActiveViolation` kennt jetzt die Metrik (fuer Einheiten)
- 96 Tests

## Status-Modell

- `StatusEvaluator`: Gesamtstatus (unbekannt, ok, Warnung, kritisch), aktive Regelverstoesse mit Beginn und Dauer, Verursacher-Rangliste
- Prozesse gleichen Namens werden zusammengefasst und ueber 30 s gemittelt; Gruende CPU, Energie, Speicher, Wakeups
- Zustandslos: laesst sich in der App aus der Datenbank ableiten
- 83 Tests; mit echten Daten des Agents geprueft

## Store-Erweiterungen

- SQLite im WAL-Modus (`busy_timeout` 5 s): paralleles Lesen und Schreiben durch App und Agent
- `SQLiteEventStore`: Alerts und manuelle Marker persistent, mit Zeitraumabfrage und Purge
- Gemeinsame `SQLiteDatabase`-Huelle fuer beide Stores
- `AgentRunner` speichert jeden Alert; Fehler beim Speichern verhindern die Notification nicht
- 65 Tests

## Energie-Collector

- Energie (Watt) und Wakeups pro Sekunde je Prozess aus `proc_pid_rusage`
- Auswahl: Top-N nach CPU zusaetzlich Top-N nach Energie, dazu beobachtete Prozesse
- Neue Metrik `highestProcessEnergyWatts` und Standardregel `energy-sustained` (8 W fuer 120 s)
- Alte gespeicherte Snapshots ohne Energiewerte bleiben lesbar
- 53 Tests; Werte mit realer Last geprueft (1 Kern ca. 6 W, 4 Threads ca. 13 W)

## App-Icon

- App-Icon (EKG-Kurve auf Blaugruen-Verlauf) als Asset Catalog fuer App und Agent
- Reproduzierbare Erzeugung per `scripts/make-icon.swift`

## Dienst-Registrierung geprueft

- Login-Item als Dienstmodell bestaetigt: Anmeldung per `SMAppService`, automatischer Neustart nach Absturz, Notification-Zustellung
- Entscheidung: kein LaunchAgent noetig
- Signierung lokal ueber `Config/Local.xcconfig` (Team-ID aus dem `OU`-Feld des Zertifikats)

## Agent und Xcode-Projekt

- `AgentRunner`: messen, speichern, Regeln auswerten, benachrichtigen, taegliche Retention
- `AgentSettings` (JSON): Messintervall, Retention, beobachtete Prozesse, Anzahl Top-Prozesse
- XcodeGen-Projekt mit `HixupApp` (Menueleiste, Dienst-Schalter) und `HixupAgent` (Login-Item, Notifications)
- Bundle-IDs `casa.gruber.hixup` und `casa.gruber.hixup.agent`
- 43 Tests

## Storage und Regeln

- `Snapshot`-Modell und `SQLiteSnapshotStore` (Append, Zeitraumabfrage, Purge)
- `RuleEngine` mit Mindestdauer und Cooldown, `Alert`-Ereignisse mit Verursacher
- Standardregeln fuer knappen Speicher und anhaltend hohe CPU-Last
- 29 Tests; CPU-Berechnung gegen `ps` verifiziert (98,0 % vs. 98,5 %)

## Core Collectors

- Swift Package `HixupCore` (macOS 26+)
- `MemoryCollector`: verfuegbarer Speicher in Prozent, belegt, komprimiert
- `ProcessCollector`: CPU-Last aus Messdifferenz, Top-N plus beobachtete Prozesse
- Tests mit Stubs und gegen das echte System (13 Tests)
