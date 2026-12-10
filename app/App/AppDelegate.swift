import AppKit
import os
import ServiceManagement
import SwiftUI
import WidgetKit

private let log = Logger(subsystem: "local.brim", category: "app")

/// Simbolo di stato colorato (non "template", così mantiene il colore anche nella barra dei menu).
func stateImage(_ st: SessionState, size: CGFloat = 13) -> NSImage? {
    let cfg = NSImage.SymbolConfiguration(pointSize: size, weight: .semibold)
        .applying(NSImage.SymbolConfiguration(paletteColors: [st.nsTint]))
    let img = NSImage(systemSymbolName: st.symbol, accessibilityDescription: st.label)?.withSymbolConfiguration(cfg)
    img?.isTemplate = false
    return img
}

@main
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)   // solo barra dei menu, niente Dock
        app.run()
    }

    private var statusItem: NSStatusItem!
    private let menu = NSMenu()
    private var header: NSHostingView<MenuHeader>?
    private var snapshot = Store.load()
    private var signature = ""
    private var refreshing = false
    private var lastWidgetReload = Date.distantPast
    private var widgetReloadPending = false
    private var lastTitlesScan = Date.distantPast

    // MARK: avvio

    func applicationWillFinishLaunching(_ notification: Notification) {
        // brim://focus?sid=… dai clic sul widget
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(handleURL(_:reply:)),
            forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        menu.delegate = self
        statusItem.menu = menu
        tick()
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)   // gira anche a menu aperto
    }

    // MARK: ciclo di aggiornamento (ogni 2 s)

    private func tick() {
        if Date().timeIntervalSince(lastTitlesScan) > 10, !Paths.demoActive { pruneClosedTerminals(); updateDesktopTitles() }
        snapshot = Store.load()
        updateStatusTitle()
        header?.rootView = makeHeader()

        // Il widget si ricarica quando cambiano i dati (al massimo ogni 10 s).
        let sig = [Paths.usage, Paths.demoUsage, Paths.sessions, Paths.demoSessions, Paths.titles, Paths.fetchLog]
            .map { (try? String(contentsOfFile: $0, encoding: .utf8)) ?? "" }.joined(separator: "\u{1}")
        if sig != signature { signature = sig; widgetReloadPending = true }
        if widgetReloadPending, Date().timeIntervalSince(lastWidgetReload) >= 10 {
            WidgetCenter.shared.reloadAllTimelines()
            log.notice("richiesta ricarica widget: stato \(self.snapshot.overall.rawValue, privacy: .public)")
            lastWidgetReload = Date()
            widgetReloadPending = false
        }
    }

    /// Terminale chiuso senza uscire da Claude: SessionEnd non arriva, ma il processo claude non c'è più.
    /// (Solo terminale: le conversazioni dell'app Claude restano finché l'app non le chiude.)
    private func pruneClosedTerminals() {
        let dead = snapshot.sessions.filter { s in
            !s.isDesktop && s.pid > 0 && kill(s.pid, 0) == -1 && errno == ESRCH
        }.map(\.id)
        guard !dead.isEmpty else { return }
        let lock = Paths.dir + "/.state.lock"
        for _ in 0..<40 {   // stesso lock dell'hook
            if mkdir(lock, 0o755) == 0 { break }
            usleep(50_000)
        }
        defer { rmdir(lock) }
        guard var all = Store.json(Paths.sessions) as? [String: Any] else { return }
        for sid in dead {
            all.removeValue(forKey: sid)
            try? FileManager.default.removeItem(atPath: Paths.cache + "/s_" + sid)
        }
        if let data = try? JSONSerialization.data(withJSONObject: all, options: [.sortedKeys]) {
            try? data.write(to: URL(fileURLWithPath: Paths.sessions), options: .atomic)
            log.notice("rimosse \(dead.count, privacy: .public) conversazioni di terminali chiusi")
        }
    }

    /// Titoli delle conversazioni dell'app Claude → titles.json (il widget non può leggerli da solo).
    private func updateDesktopTitles() {
        lastTitlesScan = Date()
        let desktop = snapshot.sessions.filter(\.isDesktop)
        guard !desktop.isEmpty else { return }
        let scan = DesktopSessions.scan()
        var titles: [String: String] = [:]
        for s in desktop { if let t = scan[s.id]?.title, !t.isEmpty { titles[s.id] = t } }
        let old = Store.json(Paths.titles) as? [String: String] ?? [:]
        if titles != old, let data = try? JSONSerialization.data(withJSONObject: titles, options: [.sortedKeys]) {
            try? data.write(to: URL(fileURLWithPath: Paths.titles), options: .atomic)
        }
    }

    // MARK: barra dei menu: icona di stato + "sessione · settimana"

    private func updateStatusTitle() {
        let s = snapshot
        let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        let base: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.labelColor]
        let title = NSMutableAttributedString()
        if let button = statusItem.button {
            // bianca come le icone di sistema (si distingue dalla forma); arancione solo se Claude ti aspetta
            let img = stateImage(s.overall, size: 12)
            if s.overall != .waiting { img?.isTemplate = true }
            button.image = s.sessions.isEmpty ? nil : img
            button.imagePosition = .imageLeading
        }
        if let u = s.usage {
            func part(_ w: LimitWindow?) -> NSAttributedString {
                let p = s.pct(w)
                var a = base
                if s.isStale { a[.foregroundColor] = NSColor.secondaryLabelColor }
                else if let p, p >= 75 { a[.foregroundColor] = Palette.ns(p, stale: false) }
                return NSAttributedString(string: Fmt.pct(p), attributes: a)
            }
            if !s.sessions.isEmpty { title.append(NSAttributedString(string: " ", attributes: base)) }
            title.append(part(u.fiveHour))
            title.append(NSAttributedString(string: " · ", attributes: base))
            title.append(part(u.sevenDay))
        }
        statusItem.button?.attributedTitle = title
    }

    // MARK: menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        snapshot = Store.load()
        menu.removeAllItems()

        // Limiti con le barre (vista SwiftUI dentro il menu nativo)
        menu.addItem(NSMenuItem.sectionHeader(title: "Limiti di utilizzo"))
        let host = NSHostingView(rootView: makeHeader())
        host.frame = NSRect(origin: .zero, size: host.fittingSize)
        header = host
        let headerItem = NSMenuItem()
        headerItem.view = host
        menu.addItem(headerItem)

        // Conversazioni
        menu.addItem(.separator())
        menu.addItem(NSMenuItem.sectionHeader(title: "Conversazioni"))
        if snapshot.sessions.isEmpty {
            let e = NSMenuItem(title: "Nessuna conversazione attiva", action: nil, keyEquivalent: "")
            e.isEnabled = false
            menu.addItem(e)
        }
        for s in snapshot.sessions {
            // riga disegnata (cerchietto di stato, titolo, dove gira), evidenziata al passaggio del mouse
            let row = NSHostingView(rootView: MenuSessionRow(s: s, now: snapshot.now) { [weak self] in
                self?.menu.cancelTracking()
                DispatchQueue.main.async { Focus.go(s) }
            })
            row.frame = NSRect(origin: .zero, size: row.fittingSize)
            let it = NSMenuItem()
            it.view = row
            it.toolTip = "Portami lì · \(s.path)"
            menu.addItem(it)
        }

        menu.addItem(.separator())
        let clear = item("Svuota elenco conversazioni", #selector(clearSessions))
        clear.subtitle = "Ricompaiono appena tornano attive"
        menu.addItem(clear)
        let login = item("Apri all'avvio del Mac", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(item("Esci", #selector(NSApplication.terminate(_:)), key: "q", target: NSApp))
    }

    func menuDidClose(_ menu: NSMenu) { header = nil }

    private func makeHeader() -> MenuHeader {
        MenuHeader(snap: snapshot, refreshing: refreshing) { [weak self] in self?.refreshNow() }
    }

    private func item(_ title: String, _ action: Selector, key: String = "", target: AnyObject? = nil) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: action, keyEquivalent: key)
        it.target = target ?? self
        return it
    }

    // MARK: azioni

    @objc private func refreshNow() {
        guard !refreshing else { return }
        refreshing = true
        header?.rootView = makeHeader()
        DispatchQueue.global().async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/bash")
            p.arguments = [Paths.fetchScript]
            try? p.run()
            p.waitUntilExit()
            DispatchQueue.main.async {
                self.refreshing = false
                self.tick()
            }
        }
    }

    @objc private func focusSession(_ sender: NSMenuItem) {
        guard let sid = sender.representedObject as? String,
              let s = Store.load().sessions.first(where: { $0.id == sid }) else { return }
        Focus.go(s)
    }

    @objc private func clearSessions() {
        try? "{}".write(toFile: Paths.sessions, atomically: true, encoding: .utf8)
        if let files = try? FileManager.default.contentsOfDirectory(atPath: Paths.cache) {
            for f in files where f.hasPrefix("s_") { try? FileManager.default.removeItem(atPath: Paths.cache + "/" + f) }
        }
        tick()
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            let a = NSAlert()
            a.messageText = "Impossibile cambiare l'apertura all'avvio"
            a.informativeText = error.localizedDescription
            a.runModal()
        }
    }

    @objc private func handleURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let str = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let c = URLComponents(string: str), c.host == "focus",
              let sid = c.queryItems?.first(where: { $0.name == "sid" })?.value,
              let s = Store.load().sessions.first(where: { $0.id == sid }) else { return }
        Focus.go(s)
    }
}

/// Riga di una conversazione nel menu, con evidenziazione come le voci native.
struct MenuSessionRow: View {
    let s: SessionInfo
    let now: Date
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        HStack(spacing: 9) {
            StateBadge(state: s.state, size: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(s.project).font(.system(size: 13, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                Text(detail).font(.system(size: 11)).lineLimit(1)
                    .foregroundStyle(hover ? Color.white.opacity(0.85) : Color.text2)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 1) {
                Text(s.state.label).font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(hover ? Color.white : s.state.tint)
                Text("da \(Fmt.dur(now.timeIntervalSince(s.updatedAt)))").font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(hover ? Color.white.opacity(0.85) : Color.text2)
            }
            .fixedSize()
        }
        .foregroundStyle(hover ? Color.white : Color.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(hover ? Color.accentColor : Color.clear))
        .padding(.horizontal, 6)
        .frame(width: 320, alignment: .leading)
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture(perform: action)
    }

    private var detail: String {
        var parts: [String] = []
        if let t = s.title, !t.isEmpty { parts.append(t) }
        if !s.place.isEmpty { parts.append(s.place) }
        return parts.joined(separator: " · ")
    }
}

/// Parte alta del menu: le due barre, il bottone "Aggiorna ora" e, piccolo sotto, l'ora dell'ultimo dato.
struct MenuHeader: View {
    let snap: Snapshot
    let refreshing: Bool
    let onRefresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let u = snap.usage {
                LimitBar(title: "Sessione (5 ore)", window: u.fiveHour, snap: snap)
                LimitBar(title: "Settimana", window: u.sevenDay, snap: snap)
            } else {
                Text("Nessun dato sui limiti").foregroundStyle(Color.text2)
            }
            VStack(spacing: 5) {
                // "Aggiorna ora" solo se l'aggiornamento dal server può davvero funzionare
                Button(action: onRefresh) {
                    HStack(spacing: 6) {
                        if refreshing {
                            ProgressView().controlSize(.small)
                            Text("Aggiornamento…")
                        } else {
                            Image(systemName: "arrow.clockwise")
                            Text("Aggiorna ora")
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .controlSize(.large)
                .buttonStyle(.bordered)
                .disabled(refreshing || snap.fetchError != nil)

                Group {
                    if let err = snap.fetchError {
                        Text("Aggiornamento non disponibile: \(err)")
                    } else if let u = snap.usage {
                        Text((snap.isStale ? "Dato vecchio · aggiornato alle " : "Aggiornato alle ") + Fmt.hms(u.updatedAt))
                    }
                }
                .font(.system(size: 10))
                .foregroundStyle(Color.text2)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }
            .padding(.top, 2)
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .frame(width: 320, alignment: .leading)
    }
}
