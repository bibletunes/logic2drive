#!/bin/zsh -f
# Test zu 0.9.3: Der Helfer lief nicht, als Drive ein neues Paket umbenannt hat („Folge.logicx“ wird
# „Folge 2.logicx“, daneben die leere Datei „Folge.logicx“), und das Projekt wurde danach noch einmal gesichert.
# So lagen am 21.12.2026 acht Aufnahmen auf dem Mac Studio. Erwartet: Die Zip heißt „Folge.logicx.zip“, nicht
# „Folge 2.logicx.zip“, und das Paket darin „Folge.logicx“.
#
#   zsh -f test/bounce-nachtraeglich.sh <Vorlage.logicx> [Arbeitsordner]
#
# Läuft lokal, ohne Google Drive und ohne Logic. Fall A stellt die Lage nur über die Zeitstempel nach, Fall B
# zusätzlich über den Vermerk, den macOS am umbenannten Paket hinterlässt.
setopt null_glob; zmodload zsh/datetime
V="${1:?Vorlage fehlt}"; S="${2:-$(mktemp -d)}"; T="$S/bounce"; DATEN="$T/daten"; D="$T/drive"
B="${LOGIC2DRIVE_APP:-${0:A:h:h}/build/Logic2Drive.app}/Contents/MacOS/Logic2Drive"
[[ -x $B && -d $V ]] || { print -r -- "STOPP: App oder Vorlage fehlt ($B)"; exit 1; }
rm -rf -- "$T"; mkdir -p "$DATEN" "$D" "$T/arbeit" "$T/sicherung"
export LOGIC2DRIVE_SPRACHE=de LOGIC2DRIVE_DATEN="$DATEN" LOGIC2DRIVE_STILL=1
print -r -- "{\"ordner\":[\"$D\"],\"arbeitsordner\":\"$T/arbeit\",\"sicherungsordner\":\"$T/sicherung\",\"ruheSekunden\":6,\"stabilSekunden\":6,\"hintergrund\":true,\"wachKarenzSekunden\":0,\"scanAbstandSekunden\":0}" > "$DATEN/einstellungen.json"
ok=0; schlecht=0
pruefe() { if eval "$2"; then print -r -- "  ok: $1"; (( ok++ )); else print -r -- "  FEHLER: $1"; (( schlecht++ )); fi; }
warte() { local bis=$(( EPOCHSECONDS + $2 )); while (( EPOCHSECONDS < bis )); do eval "$1" && return 0; sleep 1; done; print -r -- "  Zeitüberschreitung bei: $1"; return 1; }
drin() { unzip -Z1 "$1" 2>/dev/null | grep -qF "$2"; }

# Fall A: Paket und leere Datei im selben Moment angelegt, das Paket später noch einmal geändert.
cp -R "$V" "$D/Folge A 2.logicx"; : > "$D/Folge A.logicx"
# Fall B: wie A, dazu der Vermerk von macOS; die leere Datei ist jünger (Anlagezeit passt nicht).
cp -R "$V" "$D/Folge B 2.logicx"
xattr -w 'com.apple.fileprovider.before-bounce#PX' 'Folge B.logicx' "$D/Folge B 2.logicx" || print -r -- "  Hinweis: Vermerk ließ sich nicht setzen"
# Gegenprobe C: ein eigenständiges „Interview 2“ ohne leere Datei daneben behält seinen Namen.
cp -R "$V" "$D/Interview 2.logicx"
sleep 4
: > "$D/Folge B.logicx"
for p in "$D/Folge A 2.logicx" "$D/Folge B 2.logicx"; do
  print -r -- x > "$p/Resources/zweites-sichern.txt"; touch "$p"
done

"$B" --lauf > "$T/helfer.out" 2>&1 &
HP=$!
trap 'kill $HP 2>/dev/null' EXIT
warte '[[ -n "$(print -l "$D"/Folge\ A*.zip(N))" && -n "$(print -l "$D"/Folge\ B*.zip(N))" && -n "$(print -l "$D"/Interview*.zip(N))" ]]' 90
print -r -- "Im Ordner:"; ls -1 "$D" | sed 's/^/    /'
pruefe "A: Zip trägt den ursprünglichen Namen" '[[ -f "$D/Folge A.logicx.zip" && ! -e "$D/Folge A 2.logicx.zip" ]]'
pruefe "A: Paket in der Zip heißt Folge A.logicx" 'drin "$D/Folge A.logicx.zip" "Folge A.logicx/Resources/" && ! drin "$D/Folge A.logicx.zip" "Folge A 2.logicx"'
pruefe "B: Zip trägt den ursprünglichen Namen" '[[ -f "$D/Folge B.logicx.zip" && ! -e "$D/Folge B 2.logicx.zip" ]]'
pruefe "B: Paket in der Zip heißt Folge B.logicx" 'drin "$D/Folge B.logicx.zip" "Folge B.logicx/Resources/"'
pruefe "C: eigenständiges Interview 2 behält seinen Namen" '[[ -f "$D/Interview 2.logicx.zip" ]]'
grep -E "Eingepackt|Leere Datei|genommen|Abgelegt" "$DATEN/protokoll.log" | sed 's/^/    /'
print -r -- "Ergebnis: $ok ok, $schlecht Fehler"
(( schlecht == 0 ))
