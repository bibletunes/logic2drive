#!/bin/zsh -f
# Tests zu „Ungepacktes Projekt einpacken“ (0.9.0), lokal ohne Google Drive und ohne Logic.
#
#   zsh -f test/ungepackt.sh [Arbeitsordner]
#
# Ein ungepackt in Drive gespeichertes Projekt kommt auf anderen Macs als einzelne Datei „Name.logicx“ an, ein
# tar-Archiv. Geprüft wird der Weg von Hand (--packe-ungepackt) mit Archiv-Datei, Paket, Namenszusätzen, belegtem
# Namen, Fehlerfällen und Umlaut, danach der automatische Weg mit --lauf in einem beobachteten Testordner. Dort
# bestätigt niemand den Upload: Geprüft wird nur, dass die Zip entsteht, „Aussortiert“ ausgelassen wird und mit
# ausgeschaltetem Schalter nichts passiert.
#
# LOGIC2DRIVE_TESTARCHIV nennt eine echte Archiv-Datei von Drive (wird nur kopiert, nie verändert). Fehlt sie,
# laufen die Fälle mit einer selbst gebauten tar-Datei.
setopt null_glob; zmodload zsh/datetime
S="${1:-$(mktemp -d)}"; T="$S/ungepackt"; DATEN="$T/daten"; X="$T/x"; D="$T/drive"
B="${LOGIC2DRIVE_APP:-${0:A:h:h}/build/Logic2Drive.app}/Contents/MacOS/Logic2Drive"
ECHT="${LOGIC2DRIVE_TESTARCHIV:-}"
[[ -x $B ]] || { print -r -- "STOPP: App fehlt ($B)"; exit 1; }
rm -rf -- "$T"; mkdir -p "$DATEN" "$X" "$D" "$T/arbeit" "$T/sicherung"
export LOGIC2DRIVE_SPRACHE=de LOGIC2DRIVE_DATEN="$DATEN" LOGIC2DRIVE_STILL=1
einstellungen() {      # $1: beobachteter Ordner oder leer
  local o=""; [[ -n $1 ]] && o="\"$1\""
  print -r -- "{\"ordner\":[$o],\"arbeitsordner\":\"$T/arbeit\",\"sicherungsordner\":\"$T/sicherung\",\"ruheSekunden\":6,\"stabilSekunden\":3,\"hintergrund\":true,\"wachKarenzSekunden\":0,\"scanAbstandSekunden\":0}" > "$DATEN/einstellungen.json"
}
einstellungen ""
ok=0; schlecht=0
pruefe() { if eval "$2"; then print -r -- "  ok: $1"; (( ok++ )); else print -r -- "  FEHLER: $1"; (( schlecht++ )); fi; }
warte() { local bis=$(( EPOCHSECONDS + $2 )); while (( EPOCHSECONDS < bis )); do eval "$1" && return 0; sleep 1; done; print -r -- "  Zeitüberschreitung bei: $1"; return 1; }
merke() { zeile=$(wc -l < "$DATEN/protokoll.log" 2>/dev/null | tr -d ' '); [[ -n $zeile ]] || zeile=0; }
seit() { tail -n +$(( zeile + 1 )) "$DATEN/protokoll.log" 2>/dev/null | grep -qE "$1"; }
heisst() { local f; for f in "$1"/*(DN:t); do [[ $f == "$2" ]] && return 0; done; return 1; }
tmpLeer() { [[ -z $(print -l "$DATEN"/tmp/*(DN)) ]]; }
# Einpacken von Hand. Setzt $erste (erste Zeile der Ausgabe), $aus (alles) und $code.
packe() { aus=$("$B" --packe-ungepackt "$1" 2>&1); code=$?; erste="${aus%%$'\n'*}"; }
# Zip auspacken wie der Finder; setzt $wurzeln (die obersten Einträge).
auspacken() { rm -rf -- "$2"; mkdir -p "$2"; ditto -x -k "$1" "$2"; wurzeln=("$2"/*(DN:t)); }
keineAppleDouble() { [[ -z $(find "$1" -name '._*' -print -quit) ]] && ! unzip -Z1 "$2" 2>/dev/null | grep -v '^__MACOSX/' | grep -q '/\._'; }
# Stand eines Ordners: Namen, Größen, Prüfsummen. Für „nichts verändert“.
stand() { (cd "$1" && find . -type f -print0 | sort -z | xargs -0 md5 -r; find . | sort) | md5 -q; }

# Mini-Projekt mit allem, woran der Helfer ein Projekt erkennt. Die erweiterten Attribute sorgen dafür, dass
# tar AppleDouble-Begleitdateien (._name) anlegt, wie sie in Drives Archiven stecken.
mini() {
  mkdir -p "$1/Alternatives/000" "$1/Resources" "$1/Media/Audio Files"
  print -r -- "ProjectData $2" > "$1/Alternatives/000/ProjectData"
  print -r -- '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict/></plist>' > "$1/Resources/ProjectInformation.plist"
  head -c 65536 /dev/urandom > "$1/Media/Audio Files/x.aif"
  print -r -- "$2" > "$1/Resources/merkmal-$2.txt"
  xattr -w de.bibletunes.test "$2" "$1/Alternatives/000/ProjectData"
  xattr -w de.bibletunes.test "$2" "$1/Media/Audio Files/x.aif"
}
# tar-Datei wie von Drive: oberster Ordner mit beliebigem Namen, darin das Projekt. $1 Ziel, $2 Merkmal, $3 Wurzel.
archiv() {
  local w="$X/bau"; rm -rf -- "$w"; mkdir -p "$w"; mini "$w/${3:-27661967}" "$2"
  [[ -n ${4:-} ]] && eval "$4"      # Zusatz, etwa eine Verknüpfung
  (cd "$w" && tar -cf "$1" "${3:-27661967}") 2>/dev/null; rm -rf -- "$w"
}
# Inhalt eines tar zum Vergleich auspacken; setzt $kwurzel auf den obersten Ordner.
kontrolle() { rm -rf -- "$2"; mkdir -p "$2"; tar -xf "$1" -C "$2"; local k=("$2"/*(/DN)); kwurzel="$k[1]"; }
OE=$'\xc3\xb6'; OTREMA=$'o\xcc\x88'

print -r -- "U1 Archiv-Datei von Drive, außerhalb beobachteter Ordner"
mkdir -p "$X/a"; A1="$X/a/Episode_17.logicx"
if [[ -n $ECHT && -f $ECHT ]]; then
  cp "$ECHT" "$A1"; print -r -- "  (echte Archiv-Datei: ${ECHT:t}, $(( $(stat -f %z "$A1") / 1048576 )) MB)"
else
  archiv "$A1" u1; print -r -- "  (selbst gebaute Archiv-Datei, LOGIC2DRIVE_TESTARCHIV nicht gesetzt)"
fi
pruefe "Vorbedingung: Datei ist ein tar (ustar ab Byte 257)" '[[ $(dd if="$A1" bs=1 skip=257 count=5 2>/dev/null) == ustar ]]'
m1=$(md5 -q "$A1"); merke; packe "$A1"
pruefe "Ausgabe: OK mit Pfad der Zip" '[[ $code == 0 && $erste == "OK $X/a/Episode_17.logicx.zip" ]]'
pruefe "Zip liegt daneben, unzip -t in Ordnung" '[[ -f "$X/a/Episode_17.logicx.zip" ]] && unzip -tqq "$X/a/Episode_17.logicx.zip"'
auspacken "$X/a/Episode_17.logicx.zip" "$X/a-aus"
pruefe "oberster Ordner heißt wie die Zip ohne .zip" '(( ${#wurzeln} == 1 )) && [[ $wurzeln[1] == Episode_17.logicx ]]'
pruefe "ausgepackt ist es ein Projekt" '[[ -f "$X/a-aus/Episode_17.logicx/Alternatives/000/ProjectData" && -d "$X/a-aus/Episode_17.logicx/Resources" ]]'
pruefe "keine ._-Dateien" 'keineAppleDouble "$X/a-aus" "$X/a/Episode_17.logicx.zip"'
kontrolle "$A1" "$X/a-kontrolle"
pruefe "Inhalt gleich dem tar-Inhalt" '[[ -n $kwurzel ]] && diff -rq -x "._*" -x .DS_Store "$kwurzel" "$X/a-aus/Episode_17.logicx"'
pruefe "Original unverändert vorhanden" '[[ -f $A1 && $(md5 -q "$A1") == $m1 ]]'
pruefe "Ergebnis sagt, dass das Original liegen bleibt" '[[ $aus == *"nicht beobachtet"* ]]'
pruefe "kein Auftrag angelegt" '! grep -q "\"id\"" "$DATEN/auftraege.json" 2>/dev/null'
pruefe "Arbeitsordner unter tmp aufgeräumt" 'tmpLeer'
pruefe "Protokoll nennt es" 'seit "Ungepacktes Projekt eingepackt: Episode_17.logicx -> Episode_17.logicx.zip"'

print -r -- "U2 Paket-Ordner"
mkdir -p "$X/b"; mini "$X/b/Paket Test.logicx" u2; ditto "$X/b/Paket Test.logicx" "$X/b-vorher"
packe "$X/b/Paket Test.logicx"
pruefe "Ausgabe: OK mit Pfad der Zip" '[[ $code == 0 && $erste == "OK $X/b/Paket Test.logicx.zip" ]]'
auspacken "$X/b/Paket Test.logicx.zip" "$X/b-aus"
pruefe "oberster Ordner heißt wie die Zip" '(( ${#wurzeln} == 1 )) && [[ $wurzeln[1] == "Paket Test.logicx" ]]'
pruefe "Inhalt gleich dem Paket" 'diff -rq -x .DS_Store "$X/b-vorher" "$X/b-aus/Paket Test.logicx"'
pruefe "Paket unverändert an seinem Platz" 'diff -rq "$X/b-vorher" "$X/b/Paket Test.logicx"'

print -r -- "U3 Namen mit Zusatz hinter .logicx"
mkdir -p "$X/c"; archiv "$X/c/Name3.logicx-Mac Studio" u3; archiv "$X/c/Name4.logicx.pkgf" u4 synology_download.logicx
packe "$X/c/Name3.logicx-Mac Studio"
pruefe "„Name3.logicx-Mac Studio“ wird zu Name3.logicx.zip" '[[ $erste == "OK $X/c/Name3.logicx.zip" && -f "$X/c/Name3.logicx.zip" ]]'
auspacken "$X/c/Name3.logicx.zip" "$X/c-aus3"
pruefe "darin der Ordner Name3.logicx mit dem Projekt" '[[ $wurzeln[1] == Name3.logicx && -f "$X/c-aus3/Name3.logicx/Resources/merkmal-u3.txt" ]]'
packe "$X/c/Name4.logicx.pkgf"
pruefe "„Name4.logicx.pkgf“ wird zu Name4.logicx.zip" '[[ $erste == "OK $X/c/Name4.logicx.zip" && -f "$X/c/Name4.logicx.zip" ]]'
auspacken "$X/c/Name4.logicx.zip" "$X/c-aus4"
pruefe "Wurzel „synology_download.logicx“ im tar spielt keine Rolle" '[[ $wurzeln[1] == Name4.logicx && -f "$X/c-aus4/Name4.logicx/Resources/merkmal-u4.txt" ]]'

print -r -- "U4 Zielname schon belegt"
mkdir -p "$X/d"; archiv "$X/d/Belegt.logicx" u5; print -r -- "andere Zip" > "$X/d/Belegt.logicx.zip"; mb=$(md5 -q "$X/d/Belegt.logicx.zip")
packe "$X/d/Belegt.logicx"
K4=("$X/d/Belegt – Stand "*.logicx.zip(N))
pruefe "vorhandene Zip nicht überschrieben" '[[ $(md5 -q "$X/d/Belegt.logicx.zip") == $mb ]]'
pruefe "neue Zip als eigene Fassung daneben" '[[ $code == 0 ]] && (( ${#K4} == 1 )) && [[ $erste == "OK $K4[1]" ]]'
pruefe "Ergebnis nennt den anderen Namen" '[[ $aus == *"Der Name war schon vergeben"* ]]'
auspacken "$K4[1]" "$X/d-aus"
pruefe "oberster Ordner trägt trotzdem den Projektnamen" '[[ $wurzeln[1] == Belegt.logicx ]]'

print -r -- "U5 Fehlerfälle: nichts wird verändert"
mkdir -p "$X/e" "$X/e/Ordner ohne Projekt"
: > "$X/e/Leer.logicx"
print -r -- "Das ist kein Archiv, nur Text, der lang genug ist, damit er über Byte 262 hinausreicht. ${(l:300::x:)}" > "$X/e/Text.logicx"
rm -rf -- "$X/bau"; mkdir -p "$X/bau/27661967"; print -r -- "nur eine Notiz" > "$X/bau/27661967/notiz.txt"; (cd "$X/bau" && tar -cf "$X/e/Ohne.logicx" 27661967); rm -rf -- "$X/bau"
archiv "$X/e/Link.logicx" u6 27661967 'ln -s /etc/hosts "$w/27661967/Media/Audio Files/hosts.aif"'
mini "$X/e/LinkPaket.logicx" u7; ln -s /etc/hosts "$X/e/LinkPaket.logicx/Media/Audio Files/hosts.aif"
pruefe "Vorbedingung: tar mit Verknüpfung enthält sie" 'tar -tvf "$X/e/Link.logicx" | grep -q "^l"'
vorher=$(stand "$X/e")
packe "$X/e/Leer.logicx";   pruefe "0-Byte-Datei: FEHLER" '[[ $code == 1 && $erste == "FEHLER "*"leer (0 Byte)"* ]]'
packe "$X/e/Text.logicx";   pruefe "kein tar: FEHLER" '[[ $code == 1 && $erste == "FEHLER "*"weder ein Logic-Projekt noch ein Archiv"* ]]'
packe "$X/e/Ohne.logicx";   pruefe "tar ohne Projekt: FEHLER" '[[ $code == 1 && $erste == "FEHLER "*"kein Logic-Projekt"* ]]'
packe "$X/e/Link.logicx";   pruefe "tar mit Verknüpfung: FEHLER" '[[ $code == 1 && $erste == "FEHLER "*"Verknüpfungen"* ]]'
packe "$X/e/LinkPaket.logicx"; pruefe "Paket mit Verknüpfung: FEHLER" '[[ $code == 1 && $erste == "FEHLER "*"Verknüpfungen"* ]]'
packe "$X/e/Ordner ohne Projekt"; pruefe "gewöhnlicher Ordner: FEHLER" '[[ $code == 1 && $erste == "FEHLER "*"kein Logic-Projekt"* ]]'
packe "$X/e/Fehlt.logicx";  pruefe "nicht vorhanden: FEHLER" '[[ $code == 1 && $erste == "FEHLER "*"nicht da"* ]]'
pruefe "keine Zip entstanden" '[[ -z $(print -l "$X"/e/*.zip(N)) ]]'
pruefe "nichts im Ordner verändert" '[[ $(stand "$X/e") == $vorher ]]'
pruefe "Arbeitsordner unter tmp aufgeräumt" 'tmpLeer'

print -r -- "U6 Umlaut im Namen (zerlegt geschrieben)"
mkdir -p "$X/f"; archiv "$X/f/H${OTREMA}rspiel.logicx" u8
packe "$X/f/H${OTREMA}rspiel.logicx"
pruefe "OK" '[[ $code == 0 && $erste == OK* ]]'
pruefe "Zip trägt den zusammengesetzten Umlaut" 'heisst "$X/f" "H${OE}rspiel.logicx.zip"'
auspacken "$X/f/H${OE}rspiel.logicx.zip" "$X/f-aus"
pruefe "oberster Ordner auch" '[[ $wurzeln[1] == "H${OE}rspiel.logicx" ]]'

print -r -- "U7 Auftragsliste einer älteren Version bleibt lesbar"
cat > "$DATEN/auftraege.json" <<JSON
[{"art":"arbeit","arbeitsPfad":"$T/arbeit/Alt.logicx","gesehenInLogic":true,"id":"ALT-1","konflikt":false,"meldung":"x","name":"Alt","originalZip":"$X/Alt.logicx.zip","phase":"ruhe","quelleZip":"$X/Alt.logicx.zip","ruheSeit":1,"stabil":0,"wurzelName":"Alt.logicx","basisMD5":"x","abdruckBeimOeffnen":"x"}]
JSON
merke; mkdir -p "$X/g"; archiv "$X/g/Neu.logicx" u9; packe "$X/g/Neu.logicx"
pruefe "Liste geladen, nichts beiseitegelegt" '[[ $code == 0 ]] && ! seit "nicht lesbar" && [[ -z $(print -l "$DATEN"/auftraege.unlesbar*(N)) ]]'
pruefe "der alte Auftrag ist noch da, ohne neue Felder" 'grep -q "\"ALT-1\"" "$DATEN/auftraege.json" && ! grep -q "\"archiv\"" "$DATEN/auftraege.json"'
print -r -- '[]' > "$DATEN/auftraege.json"

print -r -- "U8 Von Hand im beobachteten Ordner: Ablage-Auftrag für die Archiv-Datei"
einstellungen "$D"; archiv "$D/Beobachtet.logicx" u10
packe "$D/Beobachtet.logicx"
pruefe "OK, Zip daneben" '[[ $code == 0 && $erste == "OK $D/Beobachtet.logicx.zip" ]]'
pruefe "Ablage-Auftrag mit archiv=true wartet auf den Upload" 'python3 -I -c "import json,sys; a=json.load(open(sys.argv[1])); sys.exit(0 if any(x.get(\"archiv\") and x[\"phase\"]==\"hochladen\" and x[\"paket\"].endswith(\"Beobachtet.logicx\") for x in a) else 1)" "$DATEN/auftraege.json"'
pruefe "Ergebnis sagt, was mit dem Original passiert" '[[ $aus == *"kommt die Archiv-Datei in den Sicherungsordner"* ]]'
pruefe "Archiv-Datei liegt noch (Upload nicht bestätigt)" '[[ -f "$D/Beobachtet.logicx" ]]'
packe "$D/Beobachtet.logicx"
pruefe "zweiter Versuch während des Auftrags: FEHLER" '[[ $code == 1 && $erste == "FEHLER "*"schon eingepackt"* ]]'
rm -f -- "$D/Beobachtet.logicx" "$D/Beobachtet.logicx.zip"; print -r -- '[]' > "$DATEN/auftraege.json"

print -r -- "U9 Automatisch (--lauf, Schalter ein)"
archiv "$D/Auto.logicx" u11
mkdir -p "$D/Unter/Tiefer"; archiv "$D/Unter/Tiefer/Tief.logicx" u12
mkdir -p "$D/Aussortiert/2025" "$D/aussortiert"; archiv "$D/Aussortiert/2025/Alt.logicx" u13; mini "$D/Aussortiert/AltPaket.logicx" u14; archiv "$D/aussortiert/Klein.logicx" u15
archiv "$D/Schon.logicx" u16; print -r -- "vorhandene Zip" > "$D/Schon.logicx.zip"; ms=$(md5 -q "$D/Schon.logicx.zip")
: > "$D/Stub.logicx"
print -r -- "kein Archiv ${(l:300::x:)}" > "$D/Notiz.logicx"
merke
LOGIC2DRIVE_UNGEPACKT_AUTO=1 "$B" --lauf > "$T/helfer.out" 2>&1 &
HP=$!; trap 'kill $HP 2>/dev/null' EXIT
warte '[[ -f "$D/Auto.logicx.zip" && -f "$D/Unter/Tiefer/Tief.logicx.zip" ]]' 90
pruefe "Archiv-Datei wird erkannt und zur Zip" 'seit "Ungepacktes Projekt erkannt: Auto.logicx" && unzip -tqq "$D/Auto.logicx.zip"'
auspacken "$D/Auto.logicx.zip" "$X/auto-aus"
pruefe "Zip enthält das Projekt unter seinem Namen" '[[ $wurzeln[1] == Auto.logicx && -f "$X/auto-aus/Auto.logicx/Resources/merkmal-u11.txt" ]]'
pruefe "auch in Unterordnern" '[[ -f "$D/Unter/Tiefer/Tief.logicx.zip" ]]'
pruefe "Archiv-Datei bleibt bis zur Upload-Bestätigung liegen" '[[ -f "$D/Auto.logicx" ]] && grep -q "\"archiv\" : true" "$DATEN/auftraege.json"'
sleep 12
pruefe "unter „Aussortiert“ nichts eingepackt (Archiv, Paket, kleingeschrieben)" '[[ -z $(print -l "$D"/Aussortiert/**/*.zip(N) "$D"/aussortiert/*.zip(N)) ]] && ! seit "erkannt: (Alt|Klein|AltPaket)"'
pruefe "Zip daneben schon da: nicht noch einmal eingepackt" '[[ $(md5 -q "$D/Schon.logicx.zip") == $ms && -z $(print -l "$D"/Schon\ –\ Stand*(N)) ]] && seit "Schon.logicx liegt ungepackt im Drive-Ordner, die Zip daneben gibt es schon"'
pruefe "0-Byte-Datei und Nicht-tar bleiben unbeachtet" '! seit "(Stub|Notiz)" && [[ ! -e "$D/Stub.logicx.zip" && ! -e "$D/Notiz.logicx.zip" ]]'
archiv "$D/Neben.logicx" u17
packe "$D/Neben.logicx"
pruefe "von Hand neben der laufenden App: Zip ja, Auftrag nein" '[[ $code == 0 && $aus == *"andere Instanz"* ]]'
warte 'seit "Neben.logicx liegt ungepackt im Drive-Ordner, die Zip daneben gibt es schon"' 20
pruefe "die laufende App packt sie danach nicht noch einmal" '[[ -z $(print -l "$D"/Neben\ –\ Stand*(N)) ]]'
kill $HP 2>/dev/null; wait $HP 2>/dev/null

print -r -- "U10 Automatisch (--lauf, Schalter aus)"
print -r -- '[]' > "$DATEN/auftraege.json"
archiv "$D/Aus.logicx" u18
merke
LOGIC2DRIVE_UNGEPACKT_AUTO=0 "$B" --lauf >> "$T/helfer.out" 2>&1 &
HP=$!
sleep 15
pruefe "Archiv-Datei bleibt, wie sie ist" '[[ -f "$D/Aus.logicx" && ! -e "$D/Aus.logicx.zip" ]] && ! seit "erkannt: Aus.logicx"'
kill $HP 2>/dev/null; wait $HP 2>/dev/null

print -r -- "=== Ergebnis (lokal, ohne Drive und Logic): $ok bestanden, $schlecht fehlgeschlagen"
print -r -- "--- Protokoll (Ende)"; cut -c12- "$DATEN/protokoll.log" | tail -25
(( schlecht == 0 ))
