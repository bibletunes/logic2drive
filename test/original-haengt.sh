#!/bin/zsh -f
# Test zu 0.9.3: Die Zip ist bestätigt in Drive, aber Drive meldet für das Originalpaket dauerhaft „lädt hoch“ und
# legt nichts an. Das Paket ist nicht umbenannt, und es liegt keine leere Datei daneben (Studio-Mac, 22.12.2026).
# Erwartet: Nach der Frist kommt das Original in den Sicherungsordner, mit einer einzigen Meldung.
#
#   zsh -f test/original-haengt.sh <Vorlage.logicx> [Arbeitsordner]
#
# Läuft lokal, ohne Google Drive und ohne Logic, etwa vier Minuten. Was Drive über eine Datei meldet, steht im
# Haken-Ordner (LOGIC2DRIVE_TEST_UPLOAD), welche Projekte in Logic offen sind, in LOGIC2DRIVE_TEST_LOGIC_OFFEN.
setopt null_glob; zmodload zsh/datetime
V="${1:?Vorlage fehlt}"; S="${2:-$(mktemp -d)}"; T="$S/original-haengt"; DATEN="$T/daten"; D="$T/drive"; H="$T/haken"; SI="$T/sicherung"
B="${LOGIC2DRIVE_APP:-${0:A:h:h}/build/Logic2Drive.app}/Contents/MacOS/Logic2Drive"
[[ -x $B && -d $V ]] || { print -r -- "STOPP: App oder Vorlage fehlt ($B)"; exit 1; }
rm -rf -- "$T"; mkdir -p "$DATEN" "$D" "$H" "$T/arbeit" "$SI"
export LOGIC2DRIVE_SPRACHE=de LOGIC2DRIVE_DATEN="$DATEN" LOGIC2DRIVE_STILL=1 LOGIC2DRIVE_UNGEPACKT_AUTO=1
export LOGIC2DRIVE_TEST_UPLOAD="$H" LOGIC2DRIVE_TEST_LOGIC_OFFEN=""
einstellungen() {      # $1: weitere Felder
  print -r -- "{\"ordner\":[\"$D\"],\"arbeitsordner\":\"$T/arbeit\",\"sicherungsordner\":\"$SI\",\"ruheSekunden\":6,\"stabilSekunden\":3,\"hintergrund\":true,\"wachKarenzSekunden\":0,\"scanAbstandSekunden\":0$1}" > "$DATEN/einstellungen.json"
}
L="$DATEN/protokoll.log"
ok=0; schlecht=0
pruefe() { if eval "$2"; then print -r -- "  ok: $1"; (( ok++ )); else print -r -- "  FEHLER: $1"; (( schlecht++ )); fi; }
warte() { local bis=$(( EPOCHSECONDS + $2 )); while (( EPOCHSECONDS < bis )); do eval "$1" && return 0; sleep 1; done; print -r -- "  Zeitüberschreitung bei: $1"; return 1; }
zahl() { local n=$(grep -cE -- "$1" "$L" 2>/dev/null); print -r -- ${n:-0}; }
gesichert() { local f=("$SI"/*/"$1.logicx"(N/)); (( ${#f} == 1 )); }
leer() { [[ -f "$DATEN/auftraege.json" ]] && ! grep -q '"id"' "$DATEN/auftraege.json"; }
alt() { find "$1" -exec touch -t 202612010900 {} +; }      # Aufnahme von vor langer Zeit
starte() { "$B" --lauf >> "$T/helfer.out" 2>&1 & HP=$!; }
stoppe() { kill $HP 2>/dev/null; wait $HP 2>/dev/null; HP=; }
HP=; trap '[[ -n $HP ]] && kill $HP 2>/dev/null' EXIT

print -r -- "O1 Zip bestätigt, Original hängt: Frist 25 Sekunden"
einstellungen ',"originalFristSekunden":25,"spaetSekunden":120'
for n in Haengt Normal Frueher; do cp -R "$V" "$D/$n.logicx"; print -r -- hoch > "$H/$n.logicx.zip"; done
alt "$D/Frueher.logicx"
print -r -- laedt > "$H/Haengt.logicx"; print -r -- laedt > "$H/Normal.logicx"
cp -R "$D/Haengt.logicx" "$T/vorher.logicx"
starte
warte '(( $(zahl "Drive lädt das Original von (Haengt|Normal) noch hoch, das Aufräumen wartet") == 2 ))' 90
print -r -- hoch > "$H/Normal.logicx"       # Gegenprobe: Hier wird Drive doch noch fertig
pruefe "Zip ist entstanden und in Ordnung" 'unzip -tqq "$D/Haengt.logicx.zip"'
sleep 8
pruefe "vor Ablauf der Frist liegt das Original noch im Ordner" '[[ -d "$D/Haengt.logicx" ]] && ! gesichert Haengt'
pruefe "der Auftrag nennt die Restzeit" 'grep -q "ich warte noch höchstens 1 Minute" "$DATEN/auftraege.json"'
warte 'leer && gesichert Haengt && gesichert Normal' 180
pruefe "nach der Frist liegt das Original in der Sicherung, nicht mehr im Drive-Ordner" 'gesichert Haengt && [[ ! -e "$D/Haengt.logicx" ]]'
pruefe "es ist unverändert" 'diff -rq "$T/vorher.logicx" "$SI"/*/Haengt.logicx'
pruefe "die Zip liegt noch da" 'unzip -tqq "$D/Haengt.logicx.zip"'
pruefe "die Auftragsliste ist leer" 'leer'
pruefe "das Protokoll nennt den Ablauf der Frist einmal" '(( $(zahl "Drive hat das Original von Haengt nach 1 Minute nicht fertig") == 1 ))'
pruefe "genau eine Meldung zu Haengt, mit dem Ort des Originals" '(( $(zahl "MELDUNG: .*„Haengt“") == 1 && $(zahl "MELDUNG: „Haengt“ liegt jetzt als Zip in Google Drive\. Das ungepackte Original hat .* im Sicherungsordner \(....-..-../Haengt\.logicx\)") == 1 ))'
pruefe "keine Stunden-Meldung" '(( $(zahl "über einer Stunde") == 0 ))'
pruefe "Gegenprobe: Normal wird weggeräumt, mit der gewöhnlichen Meldung" 'gesichert Normal && (( $(zahl "MELDUNG: „Normal“ liegt jetzt als Zip in Google Drive\.$") == 1 && $(zahl "Original von Normal nach") == 0 ))'
zeit() { local z=$(grep -E -- "$1" "$L" | head -1 | cut -c1-19); strftime -r '%Y-%m-%d %H:%M:%S' "$z"; }
pruefe "Gegenprobe: vorher 30 Sekunden Ruhe" '(( $(zeit "genommen: Normal,") - $(zeit "Original von Normal noch hoch") >= 30 ))'
pruefe "späte Aufnahme: eine Mitteilung, nur für die alte" '(( $(zahl "MELDUNG: .*noch nicht gesichert") == 1 && $(zahl "MELDUNG: Die Aufnahme „Frueher“ war noch nicht gesichert") == 1 ))'
pruefe "späte Aufnahme: Zeile im Protokoll, nur für die alte" '(( $(zahl "war beim Start noch nicht gesichert") == 1 && $(zahl "Frueher.logicx war beim Start noch nicht gesichert") == 1 ))'
pruefe "späte Aufnahme wird gesichert" 'gesichert Frueher && [[ -f "$D/Frueher.logicx.zip" ]]'
stoppe

print -r -- "O2 Auftrag aus einer älteren Version, Vorgabe 30 Minuten"
einstellungen ""
cp -R "$V" "$D/Alter Auftrag.logicx"; print -r -- hoch > "$H/Alter Auftrag.logicx.zip"; print -r -- laedt > "$H/Alter Auftrag.logicx"
starte
warte 'grep -q "ich warte noch höchstens 30 Minuten" "$DATEN/auftraege.json"' 90
pruefe "ohne Einstellung gelten 30 Minuten" 'grep -q "ich warte noch höchstens 30 Minuten" "$DATEN/auftraege.json"'
stoppe
pruefe "der gespeicherte Auftrag enthält keine neuen Felder" '! grep -qE "fristAbgelaufen|sicherungsPfad" "$DATEN/auftraege.json"'
sed -i '' -E 's/("paketUploadSeit" : )[0-9.]+/\11000/' "$DATEN/auftraege.json"
# Zugleich mehrere alte Aufnahmen, dazu eine alte mit Zip daneben und eine unter „Aussortiert“: Die zählen nicht.
mkdir -p "$D/Aussortiert"
for n in Alt1 Alt2 Alt3 Alt4 "Mit Zip" "Aussortiert/Weg"; do cp -R "$V" "$D/$n.logicx"; alt "$D/$n.logicx"; print -r -- hoch > "$H/${n:t}.logicx.zip"; done
print -r -- hoch > "$H/Mit Zip.logicx"; print -r -- x > "$D/Mit Zip.logicx.zip"
starte
warte 'gesichert "Alter Auftrag" && gesichert Alt1 && gesichert Alt4 && leer' 180
pruefe "er wird sofort abgeschlossen, das Original liegt in der Sicherung" 'gesichert "Alter Auftrag" && (( $(zahl "MELDUNG: „Alter Auftrag“ .*nach 30 Minuten nicht fertig hochgeladen") == 1 ))'
pruefe "mehrere späte Aufnahmen: eine Mitteilung mit drei Namen" '(( $(zahl "MELDUNG: 4 Aufnahmen waren noch nicht gesichert: „Alt1“, „Alt2“, „Alt3“ und 1 weitere\. ") == 1 && $(zahl "MELDUNG: .*noch nicht gesichert") == 2 ))'
pruefe "Pakete mit Zip daneben und unter „Aussortiert“ bleiben liegen" '[[ -d "$D/Mit Zip.logicx" && -d "$D/Aussortiert/Weg.logicx" ]] && ! gesichert Weg'
stoppe

print -r -- "--- Protokoll"; grep -E "MELDUNG|Original|genommen|Auftragsliste" "$L" | cut -c12- | sed 's/^/    /'
print -r -- "Ergebnis: $ok ok, $schlecht Fehler"
(( schlecht == 0 ))
