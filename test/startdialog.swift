// Hilfsprogramm für den Gesamttest: schließt die Dialoge, mit denen Logic Pro nach dem Start auf einen Klick wartet.
//
// 1. „Wie möchtest du fortfahren?“ (Einstellung „Startaktion: Fragen“): erscheint am Ende des Starts, wenn dann
//    kein Projekt offen ist. Der Test schließt sein erstes Projekt oft, bevor Logic fertig gestartet ist.
//    Erkannt an mindestens vier Auswahlknöpfen; gedrückt wird „Abbrechen“.
// 2. Reine Hinweise mit einem einzigen Knopf, etwa „Die bisherige Audio-Schnittstelle ist nicht verfügbar“, wenn
//    das sonst benutzte Audiogerät nicht angeschlossen ist. Erkannt daran, dass der Dialog genau einen Knopf und
//    nichts zum Auswählen oder Ausfüllen hat; gedrückt wird dieser Knopf.
//
// Beide Dialoge sind modal: Bis jemand klickt, öffnet Logic kein weiteres Projekt, und alle folgenden Schritte
// laufen in die Zeitüberschreitung. Erkannt wird an der Form, nicht am Text, damit es in jeder Sprache geht.
// Der Test startet nur, wenn Logic nicht läuft; offen sind also nur Testprojekte. Braucht die Freigabe
// „Bedienungshilfen“ für das Programm, aus dem der Test läuft; fehlt sie, sagt das Hilfsprogramm das einmal
// und tut sonst nichts.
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

/// Schließt höchstens einen Dialog und liefert, was es war; nil, wenn nichts zu tun war.
func schliesseDialog() -> String? {
    guard let logic = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.logic10").first else { return nil }
    let app = AXUIElementCreateApplication(logic.processIdentifier)
    AXUIElementSetMessagingTimeout(app, 3)
    // Ein Hinweis während des Starts steht nicht immer in der Fensterliste, wohl aber als Fenster mit dem Fokus
    // oder unter den Kindern der App.
    var fenster = wert(app, "AXWindows") as? [AXUIElement] ?? []
    for a in ["AXFocusedWindow", "AXMainWindow"] { if let f = wert(app, a) { fenster.append(f as! AXUIElement) } }
    fenster += kinder(app)
    for f in fenster where rolle(f) == "AXWindow" {
        let k = kinder(f)
        let knoepfe = k.filter { rolle($0) == "AXButton" }
        if k.filter({ rolle($0) == "AXRadioButton" }).count >= 4 {
            var abbrechen: AXUIElement? = nil
            if let c = wert(f, "AXCancelButton") { abbrechen = (c as! AXUIElement) }
            if abbrechen == nil, let d = wert(f, "AXDefaultButton") {
                abbrechen = knoepfe.first { !CFEqual($0, d as! AXUIElement) }
            }
            guard let ziel = abbrechen ?? knoepfe.last else { continue }
            if AXUIElementPerformAction(ziel, "AXPress" as CFString) == .success { return "Startdialog von Logic geschlossen" }
        } else if (wert(f, "AXSubrole") as? String) == "AXDialog", knoepfe.count == 1,
                  !k.contains(where: { ["AXRadioButton", "AXCheckBox", "AXTextField", "AXPopUpButton", "AXComboBox"].contains(rolle($0)) }) {
            let text = k.first(where: { rolle($0) == "AXStaticText" }).flatMap { wert($0, "AXValue") as? String } ?? ""
            if AXUIElementPerformAction(knoepfe[0], "AXPress" as CFString) == .success { return "Hinweis von Logic bestätigt: \(text)" }
        }
    }
    return nil
}

setvbuf(stdout, nil, _IOLBF, 0)
if !AXIsProcessTrusted() {
    print("  Hinweis: Bedienungshilfen sind nicht freigegeben. Zeigt Logic seinen Startdialog, hält er den Test auf, bis ihn jemand schließt.")
    exit(2)
}
if CommandLine.arguments.contains("--einmal") { if let was = schliesseDialog() { print("  (\(was))"); exit(0) }; exit(1) }
let aufrufer = getppid()
while getppid() == aufrufer {
    if let was = schliesseDialog() { print("  (\(was))") }
    sleep(1)
}
