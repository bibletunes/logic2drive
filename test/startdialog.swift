// Hilfsprogramm für den Gesamttest: schließt den Startdialog von Logic Pro mit „Abbrechen“.
//
// Logic fragt am Ende seines Starts „Wie möchtest du fortfahren?“, wenn dann kein Projekt offen ist
// (Einstellung „Startaktion: Fragen“). Der Test schließt sein erstes Projekt oft, bevor Logic fertig
// gestartet ist. Der Dialog ist modal: Bis jemand klickt, öffnet Logic kein weiteres Projekt, und alle
// folgenden Schritte laufen in die Zeitüberschreitung.
//
// Erkannt wird der Dialog an seiner Form (Fenster von Logic mit mindestens vier Auswahlknöpfen), nicht
// am Titel, damit es in jeder Sprache geht. Braucht die Freigabe „Bedienungshilfen“ für das Programm,
// aus dem der Test läuft; fehlt sie, sagt das Hilfsprogramm das einmal und tut sonst nichts.
//
// Aufruf: startdialog            läuft, bis der Aufrufer endet
//         startdialog --einmal   ein Durchgang, Rückgabe 0, wenn ein Dialog geschlossen wurde
import AppKit
import ApplicationServices

func wert(_ e: AXUIElement, _ a: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil
}
func kinder(_ e: AXUIElement) -> [AXUIElement] { wert(e, "AXChildren") as? [AXUIElement] ?? [] }
func rolle(_ e: AXUIElement) -> String { wert(e, "AXRole") as? String ?? "" }

func schliesseStartdialog() -> Bool {
    guard let logic = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.logic10").first else { return false }
    let app = AXUIElementCreateApplication(logic.processIdentifier)
    AXUIElementSetMessagingTimeout(app, 3)
    for f in (wert(app, "AXWindows") as? [AXUIElement] ?? []) where rolle(f) == "AXWindow" {
        let k = kinder(f)
        guard k.filter({ rolle($0) == "AXRadioButton" }).count >= 4 else { continue }
        let knoepfe = k.filter { rolle($0) == "AXButton" }
        var abbrechen: AXUIElement? = nil
        if let c = wert(f, "AXCancelButton") { abbrechen = (c as! AXUIElement) }
        if abbrechen == nil, let d = wert(f, "AXDefaultButton") {
            abbrechen = knoepfe.first { !CFEqual($0, d as! AXUIElement) }
        }
        guard let ziel = abbrechen ?? knoepfe.last else { continue }
        if AXUIElementPerformAction(ziel, "AXPress" as CFString) == .success { return true }
    }
    return false
}

setvbuf(stdout, nil, _IOLBF, 0)
if !AXIsProcessTrusted() {
    print("  Hinweis: Bedienungshilfen sind nicht freigegeben. Zeigt Logic seinen Startdialog, hält er den Test auf, bis ihn jemand schließt.")
    exit(2)
}
if CommandLine.arguments.contains("--einmal") { exit(schliesseStartdialog() ? 0 : 1) }
let aufrufer = getppid()
while getppid() == aufrufer {
    if schliesseStartdialog() { print("  (Startdialog von Logic geschlossen)") }
    sleep(1)
}
