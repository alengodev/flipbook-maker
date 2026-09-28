# Waibel Blätterkatalog

Statisches Flipbook auf Basis von [page-flip](https://github.com/Nodlik/StPageFlip) (MIT-Lizenz). Es braucht keinen Server und keine Datenbank, der ganze Ordner wird einfach auf den Webspace kopiert.

## Inhalt des Ordners

| Datei / Ordner | Zweck |
|---|---|
| `index.html` | Die Blätteransicht mit Header, Footer und Zoom. Enthält auch den Suchtext (wird von `build.sh` aktualisiert) |
| `build.sh` | Erzeugt aus einem PDF die Seitenbilder |
| `pages/` | Seitenbilder für die Blätteransicht (1240 px breit), **wird von `build.sh` erzeugt** |
| `large/` | Hochauflösende Seitenbilder für den Zoom (250 dpi), **wird von `build.sh` erzeugt** |
| `pages.js` | Liste der Seiten und der Leerseiten (`BLANK`), **wird von `build.sh` erzeugt** |
| `katalog.pdf` | Verkleinerte PDF-Version für den Download-Link im Footer, **wird von `build.sh` erzeugt** |
| `assets/logo.png` | Logo im Header |
| `assets/page-flip.browser.js` | Blätter-Bibliothek |

## Neues PDF verarbeiten

### 1. Voraussetzungen (einmalig, Mac)

```bash
brew install poppler imagemagick ghostscript
```

Prüfen, ob beides da ist:

```bash
pdftoppm -v && magick -version
```

### 2. Build starten

Im Ordner `flipbook` ausführen:

```bash
./build.sh /Pfad/zum/neuen-katalog.pdf
```

Das dauert bei 25 Seiten etwa eine Minute. Am Ende steht die Anzahl der erzeugten Seiten und die Ordnergrößen in der Ausgabe.

Was das Script macht:
- Jede PDF-Seite wird als Bild gerendert.
- **Doppelseiten** (Breite über 900 pt, z. B. A3 quer) werden in eine linke und eine rechte Seite geteilt.
- **Einzelseiten** (z. B. A4 hoch) bleiben eine Seite.
- Alle Bilder werden als WebP gespeichert, einmal klein (`pages/`) und einmal groß (`large/`).
- Das PDF wird für den Download verkleinert und als `katalog.pdf` in den Ordner gelegt (siehe unten).
- Die Seitenliste wird in `pages.js` geschrieben.
- Der Text aus dem PDF wird in `index.html` für Suchmaschinen eingesetzt.

Die alten Inhalte von `pages/` und `large/` werden dabei ersetzt. Du musst vorher nichts löschen.

### 3. Lokal ansehen

Doppelklick auf `index.html` genügt. Alternativ mit einem lokalen Server:

```bash
python3 -m http.server 8000
```

Dann `http://localhost:8000` im Browser öffnen.

### 4. Hochladen

Den **ganzen Ordner** auf den Webspace kopieren (mindestens `index.html`, `pages.js`, `katalog.pdf`, `assets/`, `pages/` und `large/`). `build.sh` und diese README werden online nicht gebraucht.

Beim Ersetzen eines bestehenden Katalogs kann der Browser noch alte Bilder im Cache haben. Dann hilft ein hartes Neuladen (Cmd + Shift + R) oder ein neuer Ordnername auf dem Server (z. B. `katalog-bergbahnen-2027`).

## Optionen für `build.sh`

**Zoom-Auflösung ändern** (zweites Argument, Standard 250 dpi). Weniger dpi bedeuten kleinere Dateien, mehr dpi einen schärferen Zoom:

```bash
./build.sh katalog.pdf 200
```

**Titelseiten.** Eine Titelseite steht immer rechts, links daneben bleibt eine leere, unsichtbare Seite. So haben alle Seiten, auch die Titelseite, denselben Blättereffekt. Die Leerseiten werden in der Seitenanzeige nicht mitgezählt und am Handy übersprungen.

Das Script erkennt Titelseiten **automatisch**: Eine Einzelseite (z. B. A4 hoch) ist eine Titelseite, wenn sie die erste PDF-Seite ist oder direkt auf eine Doppelseite folgt. Mehrere Einzelseiten hintereinander werden normal gepaart. Bei diesem Katalog sind das PDF-Seite 1 (Winter) und 9 (4 Seasons).

Wenn die Erkennung bei einem PDF falsch liegt, kannst du die Titelseiten selbst angeben:

```bash
COVERS="1" ./build.sh katalog.pdf          # nur PDF-Seite 1 ist Titelseite
COVERS="1 13" ./build.sh katalog.pdf       # zweite Broschüre beginnt auf PDF-Seite 13
```

## Text für Suchmaschinen

`build.sh` liest mit `pdftotext` den Text jeder PDF-Seite aus und setzt ihn in `index.html` zwischen die Markierungen `<!-- SEO-START -->` und `<!-- SEO-END -->` ein. Dort steht er als normales HTML (Überschrift „Seite 4–5“ plus Absätze), für Besucher unsichtbar, aber für Suchmaschinen und Screenreader lesbar. Bei jedem Build wird dieser Block neu geschrieben, du musst nichts von Hand ändern.

- Die Markierungen dürfen nicht gelöscht werden, sonst wird kein Text eingesetzt (das Script gibt dann einen Hinweis aus).
- Der Text stammt aus dem PDF. Seiten, die nur aus Bildern bestehen, haben keinen Text. Dafür wäre OCR nötig.
- Die Reihenfolge des Textes folgt dem PDF und kann bei mehrspaltigen Seiten etwas durcheinander sein. Für die Suche ist das unkritisch.
- Titel und Beschreibung der Seite sollten zusätzlich passend gesetzt werden: `<title>` und `<h1>` in `index.html`.
- Der PDF-Download-Link im Footer hilft zusätzlich, denn Suchmaschinen indexieren auch das PDF selbst.

**Download-PDF verkleinern.** Das PDF für den Download-Link wird mit Ghostscript verkleinert: Die Bilder werden auf 110 dpi heruntergerechnet, Text und Vektorgrafiken bleiben unverändert scharf und durchsuchbar. Bei diesem Katalog schrumpft es von 10,5 auf 4,9 MB. Für Druck ist die Datei nicht gedacht.

```bash
PDF_DPI=150 ./build.sh katalog.pdf                  # bessere Bildqualität, größere Datei (ca. 7 MB)
PDF_DPI=100 PDF_JPEGQ=70 ./build.sh katalog.pdf     # kleiner (ca. 4,4 MB)
PDF_DPI=0 ./build.sh katalog.pdf                    # Original unverändert (10,5 MB)
```

Ist Ghostscript nicht installiert, kopiert das Script das Original und gibt einen Hinweis aus.

## Wichtig für das PDF

- **Aufbau:** Das Script erwartet, dass die erste Seite eine Einzelseite (Titel) ist und danach Doppelseiten oder Einzelseiten folgen. Ein PDF, das ganz aus einzelnen A4-Seiten besteht, wird als Buch mit einzelnen Seiten dargestellt, die paarweise nebeneinander stehen.
- **Seitenverhältnis:** Die Ansicht ist auf A4 hoch eingestellt (`PAGE_W`/`PAGE_H` in `index.html`). Bei einem anderen Format, z. B. Quer- oder Quadratformat, müssen diese beiden Werte angepasst werden.
- **Links im PDF** werden nicht übernommen, die Seiten sind Bilder. Der Text ist nicht markierbar und nicht durchsuchbar.

## Anpassen

- **Logo:** `assets/logo.png` ersetzen (Höhe im Header 40 px, am Handy 32 px).
- **Farbe:** `--brand` am Anfang von `index.html` ändern (aktuell `#6b2a7d`).
- **PDF-Download:** Der Link im Footer (`#pdfLink` in `index.html`) zeigt auf `katalog.pdf`. Der Dateiname, den Besucher beim Speichern bekommen, steht im Attribut `download="Waibel-Katalog-Bergbahnen-2026.pdf"` und kann dort geändert werden. Zum Entfernen den `<a id="pdfLink" …>`-Block löschen.
- **Titel im Header:** In `index.html` den Text „Bergbahnen 2026“ und den `<title>` ändern.
- **Direkt zu einer Seite:** `index.html#20` öffnet Seite 20.

## Bedienung

| Aktion | Desktop | Handy |
|---|---|---|
| Blättern | Ecke ziehen, Klick auf Seite, Pfeil-Buttons, Pfeiltasten | Wischen, Pfeil-Buttons |
| Zum Anfang / Ende | Pos1 / Ende | – |
| Zoom öffnen | Lupen-Button oder Taste `Z` | Lupen-Button |
| Im Zoom vergrößern | `+` / `−`, Klick auf die Seite, Strg/Cmd + Mausrad | `+` / `−`, Pinch |
| Im Zoom verschieben | Mit der Maus ziehen | Wischen |
| Zoom schließen | `Esc` oder ✕ | ✕ |

## Fehlersuche

- **Leere Seite / „Katalog wird geladen“:** `pages.js` oder `pages/` fehlt auf dem Server, oder die Pfade stimmen nicht. Im Browser die Entwicklerkonsole öffnen und nach 404-Fehlern suchen.
- **Doppelseiten sind falsch gepaart oder eine Titelseite steht links:** Titelseiten mit `COVERS` von Hand angeben (siehe oben).
- **`command not found: pdftoppm` oder `magick`:** Voraussetzungen installieren (Schritt 1).
- **Seiten sehen unscharf aus:** Zoom-dpi erhöhen oder in `build.sh` den Wert `SMALL` (Breite der Blätterbilder, Standard 1240) vergrößern.
