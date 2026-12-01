#!/bin/zsh -f
# „Ungepacktes Projekt einpacken“ (0.9.0) im echten Google Drive und mit Logic. Der lokale Test (ungepackt.sh)
# kann nicht prüfen, was erst nach der Upload-Bestätigung passiert: das Wegräumen des Originals, die neue Regel für
# sauber hochgeladene Pakete und das sofortige Öffnen der neuen Zip.
#
#   LOGIC2DRIVE_APP=<Logic2Drive.app> zsh -f test/ungepackt-drive.sh <Arbeitsordner>
#
# Läuft im Ordner „Meine Ablage/Logic2Drive-Test“ des ersten Drive-Kontos, öffnet und schließt Logic mit einem
# Testprojekt. Die installierte App muss dafür beendet sein: Sie beobachtet das ganze Drive und packt sonst mit.
# Ein echter Platzhalter (Projekt, das ein ANDERER Mac ungepackt abgelegt hat) lässt sich von einem Mac allein
# nicht herstellen; dieser Fall bleibt hier ungeprüft.
setopt null_glob; zmodload zsh/datetime
S="${1:?Aufruf: zsh -f test/ungepackt-drive.sh <Arbeitsordner>}"; mkdir -p -- "$S"; T="${S:A}/ungepackt-drive"; DATEN="$T/daten"; X="$T/x"
B="${LOGIC2DRIVE_APP:-${0:A:h:h}/build/Logic2Drive.app}/Contents/MacOS/Logic2Drive"
ABLAGE=("$HOME"/Library/CloudStorage/GoogleDrive-*/(Meine\ Ablage|My\ Drive)(N))
D="${LOGIC2DRIVE_TESTORDNER:-${ABLAGE[1]:+$ABLAGE[1]/Logic2Drive-Test}}"
V="$HOME/Music/Logic Pro Library.bundle/Projects/Templates/05 Multi-Track Stereo Production.logicx"
[[ -x $B ]] || { print -r -- "STOPP: App fehlt ($B)"; exit 1; }
[[ -n $D ]] || { print -r -- "STOPP: kein Google Drive gefunden"; exit 1; }
[[ -d $V ]] || { print -r -- "STOPP: Vorlagenprojekt von Logic fehlt"; exit 1; }
pgrep -x "Logic Pro" >/dev/null && { print -r -- "STOPP: Logic läuft, Test nicht gestartet"; exit 1; }
pgrep -f 'Logic2Drive.app/Contents/MacOS/Logic2Drive' >/dev/null && { print -r -- "STOPP: Logic2Drive läuft noch (die installierte App erst beenden)"; exit 1; }
mkdir -p -- "$D"
A="$HOME/.Trash/Logic2Drive-Test-$EPOCHSECONDS"
raeume() { local f; for f in "$D"/Ungepackt-Test-*(DN) "$D"/Aussortiert(DN); do mkdir -p "$A"; mv "$f" "$A/"; done; }
raeume
rm -rf -- "$T"; mkdir -p "$DATEN" "$X" "$T/arbeit" "$T/sicherung"
print -r -- "{\"ordner\":[\"$D\"],\"arbeitsordner\":\"$T/arbeit\",\"sicherungsordner\":\"$T/sicherung\",\"ruheSekunden\":6,\"stabilSekunden\":6,\"hintergrund\":true,\"wachKarenzSekunden\":0,\"scanAbstandSekunden\":0}" > "$DATEN/einstellungen.json"
export LOGIC2DRIVE_SPRACHE=de LOGIC2DRIVE_DATEN="$DATEN" LOGIC2DRIVE_STILL=1
ok=0; schlecht=0; HP=""
pruefe() { if eval "$2"; then print -r -- "  ok: $1"; (( ok++ )); else print -r -- "  FEHLER: $1"; (( schlecht++ )); fi; }
warte() { local bis=$(( EPOCHSECONDS + $2 )); while (( EPOCHSECONDS < bis )); do eval "$1" && return 0; sleep 1; done; print -r -- "  Zeitüberschreitung bei: $1"; return 1; }
merke() { zeile=$(wc -l < "$DATEN/protokoll.log" 2>/dev/null | tr -d ' '); [[ -n $zeile ]] || zeile=0; }
seit() { tail -n +$(( zeile + 1 )) "$DATEN/protokoll.log" 2>/dev/null | grep -qE "$1"; }
leer() { ! grep -q '"id"' "$DATEN/auftraege.json" 2>/dev/null; }
gesehen() { grep -q '"gesehenInLogic" : true' "$DATEN/auftraege.json" 2>/dev/null; }
schliesse() { /usr/bin/timeout 25 osascript -e 'with timeout of 20 seconds' -e "tell application \"Logic Pro\" to close (first document whose name contains \"$1\") saving no" -e 'end timeout' >/dev/null 2>&1; }
drin() { unzip -Z1 "$1" 2>/dev/null | grep -qF "$2"; }
start() { LOGIC2DRIVE_UNGEPACKT_AUTO=$1 "$B" --lauf >> "$T/helfer.out" 2>&1 & HP=$!; sleep 1; }
stopp() { [[ -n $HP ]] && { kill $HP 2>/dev/null; wait $HP 2>/dev/null; }; HP=""; }
trap 'stopp' EXIT
# Archiv-Datei wie von Drive: tar mit einem obersten Ordner, der irgendwie heißt, darin das Vorlagenprojekt.
# $1 Ziel, $2 Merkmal, $3 Änderungszeit für touch -t (leer = jetzt).
archiv() {
  local w="$X/bau"; rm -rf -- "$w"; mkdir -p "$w"; ditto "$V" "$w/27661967"
  print -r -- "$2" > "$w/27661967/Resources/merkmal-$2.txt"
  (cd "$w" && tar -cf "$X/neu.tar" 27661967) 2>/dev/null; rm -rf -- "$w"
  [[ -n ${3:-} ]] && touch -t "$3" "$X/neu.tar"
  mkdir -p "${1:h}"; mv "$X/neu.tar" "$1"
}
ALT=202611010900     # lange genug her: Die Ruhezeit für Archiv-Dateien zählt ab dem letzten Sichern

print -r -- "D1 Automatisch: Archiv-Datei im Drive-Ordner, Original kommt nach dem Upload in die Sicherung"
archiv "$D/Ungepackt-Test-A.logicx" d1 $ALT; mA=$(md5 -q "$D/Ungepackt-Test-A.logicx")
archiv "$D/Aussortiert/Ungepackt-Test-X.logicx" d1x $ALT
merke; start 1
warte '[[ -f "$D/Ungepackt-Test-A.logicx.zip" ]]' 120
pruefe "Zip liegt im Drive-Ordner und ist in Ordnung" 'unzip -tqq "$D/Ungepackt-Test-A.logicx.zip"'
pruefe "oberster Ordner heißt wie das Projekt" '[[ $(unzip -Z1 "$D/Ungepackt-Test-A.logicx.zip" | head -1) == Ungepackt-Test-A.logicx/ ]]'
pruefe "das Projekt steckt darin" 'drin "$D/Ungepackt-Test-A.logicx.zip" "Alternatives/000/ProjectData" && drin "$D/Ungepackt-Test-A.logicx.zip" merkmal-d1.txt'
warte '[[ ! -e "$D/Ungepackt-Test-A.logicx" ]] && leer' 300
pruefe "nach der Upload-Bestätigung ist die Archiv-Datei aus dem Drive-Ordner" '[[ ! -e "$D/Ungepackt-Test-A.logicx" ]]'
SA=("$T"/sicherung/*/Ungepackt-Test-A.logicx.tar)
pruefe "sie liegt unverändert als .logicx.tar in der Sicherung" '(( ${#SA} == 1 )) && [[ $(md5 -q "$SA[1]") == $mA ]]'
pruefe "Protokoll und Auftragsliste stimmen" 'seit "Archiv-Datei aus dem Drive-Ordner genommen: Ungepackt-Test-A" && seit "Abgelegt: Ungepackt-Test-A" && leer'
pruefe "keine zweite Fassung entstanden" '[[ -z $(print -l "$D"/Ungepackt-Test-A\ –\ Stand*(N)) ]]'

print -r -- "D2 Automatisch: frisch gesicherte Archiv-Datei wartet (zwölfmal die Ruhezeit seit dem letzten Sichern)"
archiv "$D/Ungepackt-Test-B.logicx" d2; tB=$EPOCHSECONDS
warte 'seit "Ungepacktes Projekt erkannt: Ungepackt-Test-B.logicx"' 40
pruefe "wird erkannt" 'seit "Ungepacktes Projekt erkannt: Ungepackt-Test-B.logicx"'
sleep $(( tB + 35 - EPOCHSECONDS > 0 ? tB + 35 - EPOCHSECONDS : 0 ))
pruefe "35 s nach dem Sichern noch keine Zip" '[[ ! -e "$D/Ungepackt-Test-B.logicx.zip" ]]'
warte '[[ -f "$D/Ungepackt-Test-B.logicx.zip" ]]' 120; tZ=$EPOCHSECONDS
pruefe "nach der Wartezeit entsteht die Zip (frühestens 72 s nach dem Sichern)" '[[ -f "$D/Ungepackt-Test-B.logicx.zip" ]] && (( tZ - tB >= 70 ))'
warte '[[ ! -e "$D/Ungepackt-Test-B.logicx" ]] && leer' 300
pruefe "auch sie wird danach weggeräumt" '[[ ! -e "$D/Ungepackt-Test-B.logicx" && -n $(print -l "$T"/sicherung/*/Ungepackt-Test-B.logicx.tar(N)) ]]'
stopp

print -r -- "D3 Automatisch: Paket, das sauber in der Cloud liegt und hier nie in Logic offen war"
ditto "$V" "$X/Ungepackt-Test-P.logicx"; print -r -- d3 > "$X/Ungepackt-Test-P.logicx/Resources/merkmal-d3.txt"; mv "$X/Ungepackt-Test-P.logicx" "$D/"
sauber() { "$B" --trocken "$D" 2>/dev/null | grep -q 'normal in der Cloud: 1, würde einpacken: 0'; }
if warte 'sauber' 240; then
  print -r -- "  (Drive meldet das Paket als hochgeladen)"
  merke; start 0; sleep 25
  pruefe "Schalter aus: Paket bleibt liegen (alte Regel)" '[[ -d "$D/Ungepackt-Test-P.logicx" && ! -e "$D/Ungepackt-Test-P.logicx.zip" ]] && ! seit "Eingepackt: Ungepackt-Test-P"'
  stopp; merke; start 1
  warte '[[ -f "$D/Ungepackt-Test-P.logicx.zip" ]]' 120
  pruefe "Schalter ein: wird eingepackt, mit dem Hinweis im Protokoll" '[[ -f "$D/Ungepackt-Test-P.logicx.zip" ]] && seit "Ungepackt-Test-P.logicx lag ungepackt in Google Drive und wird eingepackt"'
  warte '[[ ! -e "$D/Ungepackt-Test-P.logicx" ]] && leer' 300
  pruefe "Paket liegt danach in der Sicherung, nicht mehr im Drive-Ordner" '[[ ! -e "$D/Ungepackt-Test-P.logicx" && -d $(print -l "$T"/sicherung/*/Ungepackt-Test-P.logicx(N) | head -1) ]]'
  pruefe "Zip enthält das Projekt" 'unzip -tqq "$D/Ungepackt-Test-P.logicx.zip" && drin "$D/Ungepackt-Test-P.logicx.zip" merkmal-d3.txt'
  stopp
else
  print -r -- "  übersprungen: Drive meldet das Paket nach 4 Minuten nicht als hochgeladen (dann greift ohnehin die alte Regel)"
  "$B" --trocken "$D" 2>/dev/null | tail -2
fi

print -r -- "D4 Von Hand, dann sofort in Logic öffnen: Der Ablage-Auftrag läuft weiter"
archiv "$D/Ungepackt-Test-H.logicx" d4; mH=$(md5 -q "$D/Ungepackt-Test-H.logicx")
merke; aus=$("$B" --packe-ungepackt "$D/Ungepackt-Test-H.logicx" 2>&1); code=$?; erste="${aus%%$'\n'*}"
ZH="$D/Ungepackt-Test-H.logicx.zip"; MH="$D/Ungepackt-Test-H.logicx.inarbeit"
pruefe "von Hand: OK und Zip daneben" '[[ $code == 0 && $erste == "OK $ZH" && -f $ZH ]]'
pruefe "Ablage-Auftrag für die Archiv-Datei angelegt" 'grep -q "\"archiv\" : true" "$DATEN/auftraege.json"'
m1=$(md5 -q "$ZH"); start 1; "$B" --oeffne "$ZH"
warte 'gesehen' 240
pruefe "Logic hat das Projekt aus der neuen Zip geöffnet" 'gesehen'
pruefe "Sperre liegt im Drive-Ordner, Arbeitskopie lokal" '[[ -f $MH && -d "$T/arbeit/Ungepackt-Test-H.logicx" ]]'
warte '[[ ! -e "$D/Ungepackt-Test-H.logicx" ]]' 300
SH=("$T"/sicherung/*/Ungepackt-Test-H.logicx.tar)
pruefe "während das Projekt offen ist, kommt die Archiv-Datei in die Sicherung" '[[ ! -e "$D/Ungepackt-Test-H.logicx" ]] && (( ${#SH} == 1 )) && [[ $(md5 -q "$SH[1]") == $mH ]]'
pruefe "der Arbeits-Auftrag läuft weiter, die Zip ist noch die alte" 'gesehen && [[ $(md5 -q "$ZH") == $m1 && -f $MH ]]'
print -r -- "Änderung D4" > "$T/arbeit/Ungepackt-Test-H.logicx/Resources/test-aenderung-d4.txt"
# Drive brauchte am 01.12.2026 sechs Minuten, bis es die ersetzte Zip als hochgeladen meldete.
schliesse Ungepackt-Test-H; warte 'leer' 600
pruefe "nach dem Schließen: Zip ersetzt, Änderung steckt darin" '[[ $(md5 -q "$ZH") != $m1 ]] && drin "$ZH" test-aenderung-d4.txt'
pruefe "Sperre und Arbeitskopie sind weg" '[[ ! -e $MH && ! -e "$T/arbeit/Ungepackt-Test-H.logicx" ]]'
pruefe "keine eigene Fassung, kein Konflikt, kein vorzeitiges Ende des Ablage-Auftrags" '[[ -z $(print -l "$D"/Ungepackt-Test-H\ –\ Stand*(N)) ]] && ! seit "KONFLIKT|eigene Fassung|bevor der Upload der Zip bestätigt war"'

print -r -- "D5 Ordner „Aussortiert“ blieb die ganze Zeit unberührt"
pruefe "dort ist nichts eingepackt und nichts erkannt worden" '[[ -f "$D/Aussortiert/Ungepackt-Test-X.logicx" && -z $(print -l "$D"/Aussortiert/*.zip(N)) ]] && ! grep -q "Ungepackt-Test-X" "$DATEN/protokoll.log"'
stopp

d=""; pgrep -x "Logic Pro" >/dev/null && d=$(/usr/bin/timeout 15 osascript -e 'tell application "Logic Pro" to get name of documents' 2>/dev/null)
if [[ -z $d ]]; then pgrep -x "Logic Pro" >/dev/null && /usr/bin/timeout 25 osascript -e 'with timeout of 20 seconds' -e 'tell application "Logic Pro" to quit saving no' -e 'end timeout' >/dev/null 2>&1; print -r -- "Logic wieder beendet"; else print -r -- "Logic bleibt offen, es sind noch Projekte offen: $d"; fi
print -r -- "--- Drive-Testordner"; ls -1A "$D" | grep -v DS_Store
print -r -- "=== Ergebnis (echtes Drive, mit Logic): $ok bestanden, $schlecht fehlgeschlagen"
print -r -- "--- Protokoll"; cut -c12- "$DATEN/protokoll.log" | cut -c1-230 | tail -60
(( schlecht == 0 ))
