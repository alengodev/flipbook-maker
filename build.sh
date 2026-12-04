#!/usr/bin/env bash
# Erzeugt aus einem PDF das komplette, deploybare Flipbook im Ordner output/
# (pages/, large/, pages.js, katalog.pdf, index.html, assets/) und aktualisiert
# dabei auch den Suchmaschinen-Text in der versionierten index.html.
# Aufruf: ./build.sh ../katalog.pdf [dpi der Zoom-Bilder]
# Benötigt: poppler (pdftoppm, pdfinfo, pdftotext), imagemagick (magick), python3, ghostscript (gs, optional)
#
# Jede Option (PDF-Datei, Zoom-dpi, Titelseiten, Download-PDF-Auflösung/-Qualität,
# Titel/Überschrift) kann per Argument/Env-Var gesetzt werden – siehe unten. Fehlt eine,
# wird sie beim Aufruf interaktiv abgefragt, mit sinnvollem Vorschlag (Enter übernimmt ihn).
# Läuft das Skript nicht in einem Terminal (z. B. automatisiert/CI), werden alle fehlenden
# Optionen ohne Nachfrage auf ihren Vorschlag gesetzt.
#
# Doppelseiten (Breite > 900pt) werden in linke/rechte Hälfte geteilt.
# Titelseiten stehen rechts: davor wird eine leere, transparente linke Seite eingefügt.
# So sind alle Seiten "weiche" Seiten mit demselben Blättereffekt (kein showCover).
#
# Titelseiten-Erkennung:
#   Standard (automatisch): Eine Einzelseite ist Titelseite, wenn sie die erste PDF-Seite ist
#   oder direkt auf eine Doppelseite folgt. Mehrere Einzelseiten in Folge werden normal gepaart.
#   Manuell überschreiben:  COVERS="1 9" ./build.sh katalog.pdf
#
# Download-PDF: Bildauflösung mit PDF_DPI (Standard 110), Qualität mit PDF_JPEGQ (Standard 75).
#
# Titel/Überschriften überschreiben (sonst bleibt der bisherige Text in index.html stehen):
#   TITLE  = <title> im <head> (Browser-Tab, Google-Suchergebnis)
#   H1     = <h1> im unsichtbaren SEO-Block (Suchmaschinen/Screenreader)
#   HEADER = sichtbarer Titel neben dem Logo im Header
#   HEADER="Katalog 2027" TITLE="Katalog 2027" H1="Waibel workwear – Katalog 2027" ./build.sh katalog.pdf
#
# output/ enthält am Ende alles, was auf den Webserver muss – sonst nichts.
set -euo pipefail
PDF_ARG="${1:-}"; DPI_ARG="${2:-}"
cd "$(dirname "$0")"

# Fragt interaktiv nach $1 mit Vorschlag $2 (Enter übernimmt ihn). Ohne Terminal an
# stdin (z. B. automatisierter Aufruf) wird der Vorschlag direkt verwendet.
ask() {
  local prompt="$1" default="$2" reply
  if [ -t 0 ]; then
    read -r -p "$prompt [$default]: " reply
    printf '%s' "${reply:-$default}"
  else
    printf '%s' "$default"
  fi
}

PDF="$PDF_ARG"
if [ -z "$PDF" ]; then
  default_pdf=$(ls -t ./*.pdf 2>/dev/null | head -1); default_pdf="${default_pdf#./}"
  PDF=$(ask "PDF-Datei" "$default_pdf")
fi
[ -z "$PDF" ] && { echo "PDF angeben" >&2; exit 1; }

DPI="$DPI_ARG"; [ -z "$DPI" ] && DPI=$(ask "Zoom-Auflösung (dpi)" "250")
Q=80; SMALL=1240   # pages/ = Blätteransicht (SMALL px breit), large/ = Zoom

COVERS="${COVERS:-}"; [ -z "$COVERS" ] && COVERS=$(ask "Titelseiten (auto, oder z.B. '1 9')" "auto")

PDF_DPI="${PDF_DPI:-}"; [ -z "$PDF_DPI" ] && PDF_DPI=$(ask "Download-PDF Auflösung (dpi, 0 = Original)" "110")
PDF_JPEGQ="${PDF_JPEGQ:-}"; [ -z "$PDF_JPEGQ" ] && PDF_JPEGQ=$(ask "Download-PDF JPEG-Qualität" "75")

cur_title=$(sed -n 's:.*<title>\(.*\)</title>.*:\1:p' index.html | head -1)
cur_h1=$(sed -n 's:.*<h1>\(.*\)</h1>.*:\1:p' index.html | head -1)
cur_header=$(sed -n 's:.*<span class="title">\(.*\)</span>.*:\1:p' index.html | head -1)
TITLE="${TITLE:-}"; [ -z "$TITLE" ] && TITLE=$(ask "Seitentitel <title>" "$cur_title")
H1="${H1:-}"; [ -z "$H1" ] && H1=$(ask "Überschrift <h1> (SEO)" "$cur_h1")
HEADER="${HEADER:-}"; [ -z "$HEADER" ] && HEADER=$(ask "Sichtbarer Titel im Header (neben dem Logo)" "$cur_header")
export TITLE H1 HEADER   # müssen für den python3-Schritt unten als Env-Variablen sichtbar sein

OUT=output
rm -rf "$OUT" && mkdir -p "$OUT/pages" "$OUT/large"

# Download-PDF (Link im Footer): Bilder auf PDF_DPI verkleinern, Text und Vektorgrafiken bleiben scharf.
# PDF_DPI=0 kopiert das Original unverändert. Ohne Ghostscript (gs) wird ebenfalls kopiert.
if [ "$PDF_DPI" != "0" ] && command -v gs >/dev/null; then
  # Hinweis: bewusst OHNE -dColorConversionStrategy=/LeaveColorUnchanged – in Kombination mit
  # eingebetteten ICC-Bildprofilen bricht Ghostscript 10.x das Downsampling sonst ab
  # ("Failed to initialise downsample filter, downsampling aborted"). Ohne diese Option
  # übernimmt das /ebook-Preset die Farbkonvertierung; Farben bleiben sichtbar identisch.
  gs -q -dNOPAUSE -dBATCH -dSAFER -sDEVICE=pdfwrite -dCompatibilityLevel=1.5 -dPDFSETTINGS=/ebook \
     -dDetectDuplicateImages=true \
     -dDownsampleColorImages=true -dColorImageResolution="$PDF_DPI" -dColorImageDownsampleThreshold=1.0 \
     -dDownsampleGrayImages=true -dGrayImageResolution="$PDF_DPI" -dJPEGQ="$PDF_JPEGQ" \
     -sOutputFile="$OUT/katalog.pdf" "$PDF"
  echo "katalog.pdf optimiert: $(du -h "$PDF" | cut -f1) -> $(du -h "$OUT/katalog.pdf" | cut -f1)"
else
  cp "$PDF" "$OUT/katalog.pdf"
  [ "$PDF_DPI" != "0" ] && echo "Hinweis: Ghostscript fehlt (brew install ghostscript), katalog.pdf wurde unverändert kopiert."
fi
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
N=$(pdfinfo "$PDF" | awk '/^Pages:/{print $2}')
idx=0; real=0; list=(); blanks=(); lastdim=""; prevwide=0
add() { idx=$((idx+1)); real=$((real+1)); printf -v f "p%03d.webp" "$idx"; magick "$1" -quality $Q "$OUT/large/$f"; magick "$1" -resize ${SMALL}x -quality $Q "$OUT/pages/$f"; list+=("$f"); }
blank() { blanks+=($idx); idx=$((idx+1)); printf -v f "p%03d.webp" "$idx"; magick -size "$1" xc:none -quality $Q "$OUT/large/$f"; magick -size "$1" xc:none -resize ${SMALL}x -quality $Q "$OUT/pages/$f"; list+=("$f"); }
is_cover() {   # $1 = PDF-Seitennummer
  if [ "$COVERS" = "auto" ]; then [ "$1" -eq 1 ] || [ "$prevwide" -eq 1 ]
  else for c in $COVERS; do [ "$c" = "$1" ] && return 0; done; return 1; fi
}
: > "$TMP/map.txt"
for p in $(seq 1 "$N"); do
  W=$(pdfinfo -f "$p" -l "$p" "$PDF" | awk '/^Page +[0-9]+ size:/{print int($4)}')
  pdftoppm -r "$DPI" -png -f "$p" -l "$p" -singlefile "$PDF" "$TMP/pg"
  pdftotext -f "$p" -l "$p" -enc UTF-8 "$PDF" "$TMP/text-$p.txt"
  first=$((real+1))
  if [ "$W" -gt 900 ]; then
    magick "$TMP/pg.png" -crop 50%x100% +repage "$TMP/half-%d.png"
    lastdim=$(magick identify -format '%wx%h' "$TMP/half-0.png")
    add "$TMP/half-0.png"; add "$TMP/half-1.png"
    prevwide=1
  else
    lastdim=$(magick identify -format '%wx%h' "$TMP/pg.png")
    # Titelseite soll rechts stehen (ungerader Index): sonst Leerseite davor
    if is_cover "$p" && [ $((${#list[@]} % 2)) -eq 0 ]; then blank "$lastdim"; fi
    add "$TMP/pg.png"
    prevwide=0
  fi
  echo "$p $first $real" >> "$TMP/map.txt"
done
# Gerade Seitenzahl sicherstellen, damit die letzte Doppelseite vollständig ist
[ $((${#list[@]} % 2)) -eq 1 ] && blank "$lastdim"

{ echo -n "window.PAGES=["; printf '"pages/%s",' "${list[@]}" | sed 's/,$//'; echo "];"; } > "$OUT/pages.js"
echo "window.BLANK=[$(IFS=,; echo "${blanks[*]:-}")];" >> "$OUT/pages.js"

# Text der Seiten für Suchmaschinen in index.html einsetzen (zwischen den SEO-Markierungen),
# optional Titel/Überschrift überschreiben (TITLE/H1 env vars)
python3 - "$TMP" <<'PY'
import sys, os, re, html, pathlib
tmp = pathlib.Path(sys.argv[1]); idx = pathlib.Path("index.html")
parts = []
for line in (tmp / "map.txt").read_text().splitlines():
    p, first, last = map(int, line.split())
    raw = (tmp / f"text-{p}.txt").read_text(encoding="utf-8", errors="replace")
    raw = raw.replace("\f", "")
    paras = [re.sub(r"[ \t]*\n[ \t]*", " ", b).strip() for b in re.split(r"\n\s*\n", raw)]
    paras = [b for b in paras if b]
    if not paras:
        continue
    label = f"Seite {first}" if first == last else f"Seite {first}–{last}"
    body = "\n".join(f"<p>{html.escape(b)}</p>" for b in paras)
    parts.append(f'<section id="s{first}"><h2>{label}</h2>\n{body}\n</section>')
block = "<!-- SEO-START -->\n" + "\n".join(parts) + "\n<!-- SEO-END -->"
s = idx.read_text(encoding="utf-8")
if "<!-- SEO-START -->" not in s:
    print("Hinweis: SEO-Markierungen fehlen in index.html, Text wurde nicht eingesetzt.")
else:
    s = re.sub(r"<!-- SEO-START -->.*?<!-- SEO-END -->", lambda m: block, s, flags=re.S)
    print(f"{len(parts)} Seiten mit Text für Suchmaschinen eingesetzt")

title = os.environ.get("TITLE", "").strip()
if title:
    s = re.sub(r"<title>.*?</title>", lambda m: f"<title>{html.escape(title)}</title>", s, count=1)
    print(f"Titel gesetzt: {title}")

h1 = os.environ.get("H1", "").strip()
if h1:
    s = re.sub(r"<h1>.*?</h1>", lambda m: f"<h1>{html.escape(h1)}</h1>", s, count=1)
    print(f"H1 gesetzt: {h1}")

header = os.environ.get("HEADER", "").strip()
if header:
    s = re.sub(r'<span class="title">.*?</span>', lambda m: f'<span class="title">{html.escape(header)}</span>', s, count=1)
    print(f"Header-Titel gesetzt: {header}")

idx.write_text(s, encoding="utf-8")
PY

# index.html und assets/ sind statisch (kein PDF-Inhalt) – ins Output kopieren,
# damit der Ordner output/ alles für den Server Nötige enthält.
cp index.html "$OUT/index.html"
cp -r assets "$OUT/assets"

echo "$idx Seiten -> $OUT/pages $(du -sh "$OUT/pages" | cut -f1), $OUT/large $(du -sh "$OUT/large" | cut -f1)"
echo "Fertig: $OUT/ enthält das komplette Flipbook zum Hochladen."
