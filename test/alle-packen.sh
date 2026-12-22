#!/bin/zsh -f
# Test zu „Jetzt alle Projekte packen“ (0.9.3), über die Kommandozeile (--packe-alle, --packe-alle --ja).
#
#   zsh -f test/alle-packen.sh <Vorlage.logicx> [Arbeitsordner]
#
# Läuft lokal, ohne Google Drive und ohne Logic, etwa zwei Minuten. Was Drive meldet, steht im Haken-Ordner
# (LOGIC2DRIVE_TEST_UPLOAD), was in Logic offen ist, in LOGIC2DRIVE_TEST_LOGIC_OFFEN. Menü und Rückfrage selbst
# prüft dieser Test nicht.
setopt null_glob; zmodload zsh/datetime
V="${1:?Vorlage fehlt}"; S="${2:-$(mktemp -d)}"; T="$S/alle-packen"; DATEN="$T/daten"; D="$T/drive"; H="$T/haken"; SI="$T/sicherung"
B="${LOGIC2DRIVE_APP:-${0:A:h:h}/build/Logic2Drive.app}/Contents/MacOS/Logic2Drive"
[[ -x $B && -d $V ]] || { print -r -- "STOPP: App oder Vorlage fehlt ($B)"; exit 1; }
rm -rf -- "$T"; mkdir -p "$DATEN" "$D/Reihe A/Teil 1" "$D/Reihe B" "$D/Archiv/aussortiert" "$D/.versteckt" "$H" "$T/arbeit" "$SI"
export LOGIC2DRIVE_SPRACHE=de LOGIC2DRIVE_DATEN="$DATEN" LOGIC2DRIVE_STILL=1 LOGIC2DRIVE_UNGEPACKT_AUTO=1
export LOGIC2DRIVE_TEST_UPLOAD="$H" LOGIC2DRIVE_TEST_LOGIC_OFFEN="Offen"
# Lange Ruhezeit: Was gepackt wird, packt der Befehl und nicht der automatische Weg.
print -r -- "{\"ordner\":[\"$D\"],\"arbeitsordner\":\"$T/arbeit\",\"sicherungsordner\":\"$SI\",\"ruheSekunden\":600,\"stabilSekunden\":600,\"hintergrund\":true,\"wachKarenzSekunden\":0,\"scanAbstandSekunden\":0}" > "$DATEN/einstellungen.json"
L="$DATEN/protokoll.log"
ok=0; schlecht=0
pruefe() { if eval "$2"; then print -r -- "  ok: $1"; (( ok++ )); else print -r -- "  FEHLER: $1"; (( schlecht++ )); fi; }
warte() { local bis=$(( EPOCHSECONDS + $2 )); while (( EPOCHSECONDS < bis )); do eval "$1" && return 0; sleep 1; done; print -r -- "  Zeitüberschreitung bei: $1"; return 1; }
zahl() { local n=$(grep -cE -- "$1" "$L" 2>/dev/null); print -r -- ${n:-0}; }
gesichert() { local f=("$SI"/*/"$1.logicx"(N/)); (( ${#f} == 1 )); }
wurzel() { unzip -Z1 "$1" | grep -v '^__MACOSX/' | cut -d/ -f1 | sort -u; }
stand() { (cd "$1" && find . -type f -print0 | sort -z | xargs -0 md5 -r; find . | sort) | md5 -q; }
rufe() { aus=$("$B" --packe-alle "$@" 2>&1); code=$?; zeilen=("${(@f)aus}"); }
hat() { (( ${zeilen[(Ie)$1]} )); }

P1="$D/Eins.logicx"; P2="$D/Reihe A/Teil 1/Zwei.logicx"; P3="$D/Reihe B/Drei 2.logicx"; PL="$D/Reihe B/Link.logicx"
for p in "$P1" "$P2" "$P3" "$PL" "$D/Fertig.logicx" "$D/Archiv/aussortiert/Altstand.logicx" "$D/.versteckt/Geheim.logicx" "$D/Reihe A/Offen.logicx"; do cp -R "$V" "$p"; done
# „Drei“ wurde von Drive umbenannt, die leere Datei liegt noch daneben: Die Zip soll „Drei“ heißen.
xattr -w 'com.apple.fileprovider.before-bounce#PX' 'Drei.logicx' "$P3"; : > "$D/Reihe B/Drei.logicx"
ln -s /etc/hosts "$PL/Resources/hosts"                          # lässt sich nicht packen
ditto -c -k --keepParent "$D/Fertig.logicx" "$D/Fertig.logicx.zip"
print -r -- hoch > "$H/Fertig.logicx"                           # liegt sauber in Drive, die Zip daneben
mkdir -p "$D/Kein Projekt.logicx"; print -r -- Notiz > "$D/Kein Projekt.logicx/notiz.txt"

print -r -- "P1 Nur die Liste"
vorher=$(stand "$D"); rufe
pruefe "drei Projekte und das mit Verknüpfung gefunden" '[[ $code == 0 && $zeilen[1] == "GEFUNDEN 4" ]] && hat "PAKET $P1" && hat "PAKET $P2" && hat "PAKET $P3" && hat "PAKET $PL"'
pruefe "das offene Projekt ist genannt, nicht gelistet" 'hat "OFFEN Offen" && [[ $aus != *"PAKET "*"/Offen.logicx"* ]]'
pruefe "nicht aufgeführt: Zip daneben" '[[ $aus != *Fertig* ]]'
pruefe "nicht aufgeführt: unter „Aussortiert“, versteckt" '[[ $aus != *Altstand* && $aus != *Geheim* ]]'
pruefe "nicht aufgeführt: Ordner ohne Projekt" '[[ $aus != *"Kein Projekt"* ]]'
pruefe "nichts verändert, kein Auftrag, keine Meldung" '[[ $(stand "$D") == $vorher && ! -e "$DATEN/auftraege.json" ]] && (( $(zahl "MELDUNG") == 0 ))'

print -r -- "P2 Packen"
rufe --ja
Z1="$D/Eins.logicx.zip"; Z2="$D/Reihe A/Teil 1/Zwei.logicx.zip"; Z3="$D/Reihe B/Drei.logicx.zip"
pruefe "drei gepackt, ohne Ruhezeit" '[[ $zeilen[1] == "GEPACKT 3" ]] && hat "ZIP $Z1" && hat "ZIP $Z2" && hat "ZIP $Z3"'
pruefe "das offene Projekt ist genannt und nicht gepackt" 'hat "OFFEN Offen" && [[ ! -e "$D/Reihe A/Offen.logicx.zip" ]]'
pruefe "das Paket mit Verknüpfung steht als Fehler da, Exit-Code 1" '[[ $code == 1 && $aus == *"FEHLER Link: "*"Verknüpfungen"* && ! -e "$D/Reihe B/Link.logicx.zip" ]]'
pruefe "Zips in Ordnung" 'unzip -tqq "$Z1" && unzip -tqq "$Z2" && unzip -tqq "$Z3"'
pruefe "oberster Ordner heißt wie das Projekt" '[[ $(wurzel "$Z1") == Eins.logicx && $(wurzel "$Z2") == Zwei.logicx && $(wurzel "$Z3") == Drei.logicx ]]'
pruefe "Originale liegen noch im Ordner, die Sicherung ist leer" '[[ -d $P1 && -d $P2 && -d $P3 && -z $(print -l "$SI"/*(N)) ]]'
pruefe "drei Ablage-Aufträge" '(( $(grep -c "\"art\" : \"ablage\"" "$DATEN/auftraege.json") == 3 ))'
pruefe "genau eine Meldung am Ende" '(( $(zahl "MELDUNG") == 1 && $(zahl "MELDUNG: 3 Projekte gepackt\. Übersprungen, weil in Logic offen: „Offen“\. Nicht gepackt: „Link“\. Der Grund steht im Protokoll\. Die Originale kommen") == 1 ))'
rufe
pruefe "solange die Aufträge laufen, wird nichts davon noch einmal gelistet" '[[ $zeilen[1] == "GEFUNDEN 1" ]] && hat "PAKET $PL"'

print -r -- "P3 Upload bestätigt: Originale in die Sicherung"
rm -- "$PL/Resources/hosts"; mv "$PL" "$T/"
for z in "$Z1" "$Z2" "$Z3"; do print -r -- hoch > "$H/${z:t}"; done
"$B" --lauf > "$T/helfer.out" 2>&1 &
HP=$!; trap 'kill $HP 2>/dev/null' EXIT
warte 'gesichert Eins && gesichert Zwei && gesichert Drei && ! grep -q "\"id\"" "$DATEN/auftraege.json"' 150
kill $HP; wait $HP 2>/dev/null
pruefe "Originale liegen in der Sicherung, nicht mehr im Drive-Ordner" 'gesichert Eins && gesichert Zwei && gesichert Drei && [[ ! -e $P1 && ! -e $P2 && ! -e $P3 ]]'
pruefe "die Auftragsliste ist leer" '! grep -q "\"id\"" "$DATEN/auftraege.json"'
pruefe "Zips unverändert da, keine zweite Fassung" '[[ -f $Z1 && -f $Z2 && -f $Z3 && -z $(print -l "$D"/**/*Stand*(N)) ]]'
pruefe "offenes, fertiges und aussortiertes Projekt unberührt" '[[ -d "$D/Reihe A/Offen.logicx" && -d "$D/Fertig.logicx" && -d "$D/Archiv/aussortiert/Altstand.logicx" ]]'
rufe
pruefe "zweiter Aufruf: nur noch das offene Projekt" '[[ $aus == $'"'"'GEFUNDEN 0\nOFFEN Offen'"'"' ]]'

print -r -- "P4 Neben einer laufenden Instanz: nur die Zip, kein Auftrag"
cp -R "$V" "$D/Neben.logicx"
"$B" --lauf >> "$T/helfer.out" 2>&1 &
HP=$!; sleep 3
rufe --ja
pruefe "Zip entstanden, Original bleibt, kein Auftrag" '[[ $code == 0 && $zeilen[1] == "GEPACKT 1" && -f "$D/Neben.logicx.zip" && -d "$D/Neben.logicx" ]] && ! grep -q "\"id\"" "$DATEN/auftraege.json"'
pruefe "die Meldung sagt, dass das Original liegen bleibt" '(( $(zahl "MELDUNG: 1 Projekt gepackt\. .*Die Originale bleiben liegen") == 1 ))'
kill $HP; wait $HP 2>/dev/null

print -r -- "--- Protokoll"; cut -c12- "$L" | sed 's/^/    /' | tail -45
print -r -- "Ergebnis: $ok ok, $schlecht Fehler"
(( schlecht == 0 ))
