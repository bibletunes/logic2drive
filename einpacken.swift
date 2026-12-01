// Logic2Drive – Fenster „Ungepacktes Projekt einpacken“ (0.9.0).
// Liegt ein Projekt ungepackt in Google Drive, kommt es auf anderen Macs als „Dokument“ an, das Logic nicht öffnen
// kann (Joshua, 01.12.2026: Sören und „Episode_17“). Hier lässt es sich von Hand zur Zip machen: hineinziehen oder
// auswählen, mehrere nacheinander. Die Arbeit macht der Helfer auf seiner Warteschlange (Helfer.packeUngepackt),
// das Fenster zeigt nur Zustand und Ergebnis und friert dabei nicht ein.
// Gestaltung wie die anderen Fenster: Farben der Marke, sonst die Bedienelemente von macOS.

import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct EinpackEintrag: Identifiable {
    enum Zustand { case laeuft, fertig, fehler }
    let id = UUID()
    let name: String
    var zustand = Zustand.laeuft
    var zip: String?
    var text = ""
    var frage = false       // „Jetzt in Logic öffnen?“ steht noch da
}

final class EinpackenModell: ObservableObject {
    @Published var eintraege: [EinpackEintrag] = []
    @Published var ziehtDarueber = false
    var packe: (String, @escaping (EinpackErgebnis) -> Void) -> Void = { _, _ in }
    var oeffne: (String) -> Void = { _ in }

    func hinzu(_ url: URL) {
        let e = EinpackEintrag(name: url.lastPathComponent)
        eintraege.insert(e, at: 0)      // das Neueste oben, wo man gerade hinsieht
        packe(url.path) { [weak self] r in
            guard let self, let i = self.eintraege.firstIndex(where: { $0.id == e.id }) else { return }
            self.eintraege[i].zip = r.zip
            self.eintraege[i].text = r.text
            self.eintraege[i].zustand = r.zip == nil ? .fehler : .fertig
            self.eintraege[i].frage = r.zip != nil
        }
    }

    func antworte(_ id: UUID, oeffnen: Bool) {
        guard let i = eintraege.firstIndex(where: { $0.id == id }) else { return }
        eintraege[i].frage = false
        if oeffnen, let z = eintraege[i].zip { oeffne(z) }
    }

    /// Wo „Datei auswählen …“ beginnt: in den geteilten Ablagen des ersten Drive-Kontos, sonst in dessen Wurzel.
    func startOrdner() -> URL? {
        guard let w = driveWurzeln().first else { return nil }
        for n in ["Geteilte Ablagen", "Shared drives"] where fm.fileExists(atPath: w + "/" + n) {
            return URL(fileURLWithPath: w + "/" + n)
        }
        return URL(fileURLWithPath: w)
    }
}

struct EinpackKarte: View {
    let eintrag: EinpackEintrag
    let antworte: (Bool) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                switch eintrag.zustand {
                case .laeuft: ProgressView().controlSize(.small)
                case .fertig: Image(systemName: "checkmark.circle.fill").foregroundColor(Marke.bright)
                case .fehler: Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                }
            }
            .font(.system(size: 18))
            .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 4) {
                Text(eintrag.name).fontWeight(.semibold).lineLimit(1).truncationMode(.middle)
                Text(eintrag.zustand == .laeuft ? L("wird eingepackt …") : eintrag.text)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if eintrag.frage {
                    HStack(spacing: 8) {
                        Text(L("Jetzt in Logic öffnen?"))
                        Spacer()
                        Button(L("Nein")) { antworte(false) }
                        Button(L("Öffnen")) { antworte(true) }
                            .buttonStyle(.borderedProminent)
                            .tint(Marke.deep)
                    }
                    .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
    }
}

struct EinpackenAnsicht: View {
    @ObservedObject var modell: EinpackenModell
    var waehle: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Kopf in den Farben der Marke, wie im Willkommensfenster, nur kleiner.
            VStack(alignment: .leading, spacing: 6) {
                Text(L("Ungepacktes Projekt einpacken")).font(.system(size: 22, weight: .semibold))
                Text(L("Ein Logic-Projekt, das ungepackt in Google Drive liegt, kommt auf anderen Macs als „Dokument“ an. Logic2Drive legt eine Zip daneben, die sich überall öffnen lässt."))
                    .font(.system(size: 13))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundColor(.white)
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Marke.deep)

            VStack(spacing: 10) {
                Image(systemName: "square.and.arrow.down.on.square").font(.system(size: 30)).foregroundColor(Marke.bright)
                Text(L("Logic-Projekt hierher ziehen")).font(.title3.weight(.semibold))
                Text(L("Ein Paket „Name.logicx“ oder die Datei, die Google Drive als „Dokument“ zeigt"))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button(L("Datei auswählen …"), action: waehle).controlSize(.large).padding(.top, 2)
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 12).fill(modell.ziehtDarueber ? Marke.bright.opacity(0.12) : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 12)
                .strokeBorder(modell.ziehtDarueber ? Marke.bright : Color.secondary.opacity(0.45), style: StrokeStyle(lineWidth: 2, dash: [7, 5])))
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .onDrop(of: [.fileURL], isTargeted: $modell.ziehtDarueber) { anbieter in
                for a in anbieter {
                    _ = a.loadObject(ofClass: URL.self) { url, _ in
                        guard let url else { return }
                        DispatchQueue.main.async { modell.hinzu(url) }
                    }
                }
                return !anbieter.isEmpty
            }

            if modell.eintraege.isEmpty {
                Text(L("Die Zip entsteht im selben Ordner. Liegt das Projekt in deinem beobachteten Google Drive, kommt das Original in den Sicherungsordner, sobald die Zip hochgeladen ist."))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(modell.eintraege) { e in
                            EinpackKarte(eintrag: e) { modell.antworte(e.id, oeffnen: $0) }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)
                }
            }
        }
        .frame(width: 520)
        .frame(minHeight: 520, maxHeight: .infinity)
        .environment(\.layoutDirection, vonRechts ? .rightToLeft : .leftToRight)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

final class EinpackenFenster: NSObject {
    let modell = EinpackenModell()
    var fenster: NSWindow?

    func zeige() {
        if fenster == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 600),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            w.title = L("Ungepacktes Projekt einpacken")
            w.isReleasedWhenClosed = false
            w.contentMinSize = NSSize(width: 520, height: 520)
            w.contentMaxSize = NSSize(width: 520, height: 4000)
            let ansicht = NSHostingView(rootView: EinpackenAnsicht(modell: modell, waehle: { [weak self] in self?.waehle() }))
            ansicht.sizingOptions = []
            w.contentView = ansicht
            w.setContentSize(NSSize(width: 520, height: 600))
            w.center()
            fenster = w
        }
        NSApp.activate(ignoringOtherApps: true)
        fenster?.makeKeyAndOrderFront(nil)
    }

    func waehle() {
        let p = NSOpenPanel()
        p.canChooseFiles = true
        p.canChooseDirectories = true
        p.treatsFilePackagesAsDirectories = false       // ein Paket „Name.logicx“ ist als Ganzes wählbar
        p.allowsMultipleSelection = true
        p.prompt = L("Einpacken")
        p.message = L("Wähle ein Logic-Projekt aus, das ungepackt in Google Drive liegt.")
        p.directoryURL = modell.startOrdner()
        let fertig: (NSApplication.ModalResponse) -> Void = { [weak self] antwort in
            guard antwort == .OK, let self else { return }
            for u in p.urls { self.modell.hinzu(u) }
        }
        if let w = fenster { p.beginSheetModal(for: w, completionHandler: fertig) } else { p.begin(completionHandler: fertig) }
    }
}

/// Zeichnet das Fenster mit Beispielen in eine PNG-Datei, ohne es anzuzeigen. Nur zum Prüfen der Gestaltung.
func einpackenAlsBild(_ pfad: String, dunkel: Bool? = nil) -> Bool {
    _ = NSApplication.shared
    let modell = EinpackenModell()
    modell.eintraege = [
        EinpackEintrag(name: "Episode_18.logicx"),
        EinpackEintrag(name: "Episode_17.logicx", zustand: .fertig, zip: "/x/Episode_17.logicx.zip",
                       text: L("„\("Episode_17")“ ist jetzt eine Zip.") + " " + L("Sobald die Zip hochgeladen ist, kommt die Archiv-Datei in den Sicherungsordner."), frage: true),
        EinpackEintrag(name: "Notizen.logicx", zustand: .fehler,
                       text: L("„\("Notizen.logicx")“ ist leer (0 Byte). So eine Datei legt Google Drive neben ein Paket, ein Projekt steckt nicht darin.")),
    ]
    let ansicht = NSHostingView(rootView: EinpackenAnsicht(modell: modell).environment(\.controlActiveState, .key))
    let groesse = NSSize(width: 520, height: 720)
    let w = NSWindow(contentRect: NSRect(origin: .zero, size: groesse), styleMask: [.borderless], backing: .buffered, defer: false)
    if let dunkel {
        w.appearance = NSAppearance(named: dunkel ? .darkAqua : .aqua)
        ansicht.appearance = w.appearance
    }
    w.contentView = ansicht
    ansicht.frame = NSRect(origin: .zero, size: groesse)
    ansicht.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date().addingTimeInterval(0.6))
    guard let rep = ansicht.bitmapImageRepForCachingDisplay(in: ansicht.bounds) else { return false }
    ansicht.cacheDisplay(in: ansicht.bounds, to: rep)
    guard let png = rep.representation(using: .png, properties: [:]) else { return false }
    return (try? png.write(to: URL(fileURLWithPath: pfad))) != nil
}
