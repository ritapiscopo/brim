import AppKit
import SwiftUI

// Dati letti da ~/.claude/brim (scritti da hook, statusline e fetch-usage.sh).
// Condiviso fra l'app (barra dei menu) e il widget del desktop.

enum Paths {
    /// Home reale anche dentro la sandbox del widget (dove NSHomeDirectory() punta al container).
    static let home: String = {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir { return String(cString: dir) }
        return NSHomeDirectory()
    }()
    static let dir = home + "/.claude/brim"
    static let usage = dir + "/usage.json"
    // Modo prova (tools/demo.sh): se esistono, sostituiscono i dati veri. Tempi relativi ad "adesso".
    static let demoUsage = dir + "/demo-usage.json"
    static let demoSessions = dir + "/demo-sessions.json"
    static var demoActive: Bool { FileManager.default.fileExists(atPath: demoSessions) }
    static let sessions = dir + "/sessions.json"
    static let titles = dir + "/titles.json"          // titoli delle conversazioni dell'app Claude (scritti dall'app)
    static let fetchLog = dir + "/fetch.log"          // presente solo se l'ultimo aggiornamento dal server è fallito
    static let fetchScript = dir + "/fetch-usage.sh"
    static let cache = dir + "/.cur"
    static let desktopSessions = home + "/Library/Application Support/Claude/claude-code-sessions"
}

struct LimitWindow: Equatable {
    var used: Double?
    var resetsAt: Date?
}

struct Usage: Equatable {
    var updatedAt: Date
    var fiveHour: LimitWindow?
    var sevenDay: LimitWindow?
}

enum SessionState: String {
    case working, waiting, done

    var icon: String {
        switch self {
        case .working: return "⏳"
        case .waiting: return "🔔"
        case .done: return "✅"
        }
    }
    var label: String {
        switch self {
        case .working: return "al lavoro"
        case .waiting: return "in attesa"
        case .done: return "finito"
        }
    }
    /// Simbolo SF Symbols (più sobrio delle emoji).
    var symbol: String {
        switch self {
        case .working: return "hourglass"
        case .waiting: return "bell.fill"
        case .done: return "checkmark.circle"
        }
    }
    /// Tinte leggibili sia su fondo scuro sia chiaro (più chiare in modalità scura).
    var nsTint: NSColor {
        switch self {
        case .working: return Palette.dynamic(dark: (100, 210, 255), light: (0, 113, 164))   // azzurro
        case .waiting: return Palette.dynamic(dark: (255, 179, 64), light: (201, 52, 0))     // arancione
        case .done: return NSColor.labelColor.withAlphaComponent(0.85)                       // neutro
        }
    }
    var tint: Color { Color(nsColor: nsTint) }
    static let all: [SessionState] = [.working, .waiting, .done]
}

struct SessionInfo: Identifiable, Equatable {
    let id: String          // session_id di Claude Code
    let project: String
    let path: String
    let state: SessionState
    let updatedAt: Date
    let term: String
    let tty: String
    let entry: String
    let title: String?      // solo per le conversazioni dell'app Claude
    var pid: Int32 = 0      // processo claude (0 = sconosciuto)

    var isDesktop: Bool { entry == "claude-desktop" }
    var place: String {
        if isDesktop { return "app Claude" }
        switch term {
        case "Apple_Terminal": return "Terminale"
        case "iTerm.app": return "iTerm"
        case "vscode": return "VS Code"
        default: return term
        }
    }
    var focusURL: URL? {
        var c = URLComponents()
        c.scheme = "brim"; c.host = "focus"; c.queryItems = [URLQueryItem(name: "sid", value: id)]
        return c.url
    }
}

struct Snapshot: Equatable {
    static let staleAfter: TimeInterval = 30 * 60

    var now: Date
    var usage: Usage?
    var sessions: [SessionInfo]
    var fetchError: String?

    var isStale: Bool {
        guard let u = usage else { return false }
        return now.timeIntervalSince(u.updatedAt) > Self.staleAfter
    }
    var overall: SessionState {
        if sessions.contains(where: { $0.state == .waiting }) { return .waiting }
        if sessions.contains(where: { $0.state == .working }) { return .working }
        return .done
    }
    /// Percentuale usata. Dopo un azzeramento, finché non ricominci a usare Claude, la finestra
    /// non esiste ancora o ha l'orario passato: in entrambi i casi l'uso è 0%.
    /// nil solo se non c'è nessun dato sui limiti.
    func pct(_ w: LimitWindow?) -> Double? {
        guard usage != nil else { return nil }
        guard let w, let used = w.used else { return 0 }
        if let r = w.resetsAt, r <= now { return 0 }
        return min(100, max(0, used))
    }
    func at(_ date: Date) -> Snapshot { var s = self; s.now = date; return s }

    static let sample = Snapshot(
        now: Date(),
        usage: Usage(updatedAt: Date(),
                     fiveHour: LimitWindow(used: 56, resetsAt: Date().addingTimeInterval(6480)),
                     sevenDay: LimitWindow(used: 78, resetsAt: Date().addingTimeInterval(3 * 86400))),
        sessions: [
            SessionInfo(id: "a", project: "claude-widget", path: "/", state: .working, updatedAt: Date().addingTimeInterval(-120),
                        term: "Apple_Terminal", tty: "", entry: "cli", title: nil),
            SessionInfo(id: "b", project: "progetto", path: "/", state: .waiting, updatedAt: Date().addingTimeInterval(-600),
                        term: "", tty: "", entry: "claude-desktop", title: "Conversazione"),
        ],
        fetchError: nil)
}

enum Store {
    static func json(_ path: String) -> Any? {
        guard let d = FileManager.default.contents(atPath: path) else { return nil }
        return try? JSONSerialization.jsonObject(with: d)
    }
    private static func num(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue }
    private static func window(_ v: Any?, now: Date) -> LimitWindow? {
        guard let d = v as? [String: Any] else { return nil }
        let reset = num(d["resets_in"]).map { now.addingTimeInterval($0) }
            ?? num(d["resets_at"]).map { Date(timeIntervalSince1970: $0) }
        return LimitWindow(used: num(d["used_percentage"]), resetsAt: reset)
    }

    static func load(now: Date = Date()) -> Snapshot {
        var usage: Usage?
        let usageFile = FileManager.default.fileExists(atPath: Paths.demoUsage) ? Paths.demoUsage : Paths.usage
        if let u = json(usageFile) as? [String: Any],
           let up = num(u["updated_ago"]).map({ now.addingTimeInterval(-$0) })
                    ?? num(u["updated_at"]).map({ Date(timeIntervalSince1970: $0) }) {
            usage = Usage(updatedAt: up,
                          fiveHour: window(u["five_hour"], now: now), sevenDay: window(u["seven_day"], now: now))
        }
        let titles = json(Paths.titles) as? [String: String] ?? [:]
        var list: [SessionInfo] = []
        if let all = json(Paths.demoActive ? Paths.demoSessions : Paths.sessions) as? [String: Any] {
            for (sid, v) in all {
                guard let d = v as? [String: Any] else { continue }
                list.append(SessionInfo(
                    id: sid,
                    project: d["project"] as? String ?? "?",
                    path: d["path"] as? String ?? "",
                    state: SessionState(rawValue: d["state"] as? String ?? "") ?? .done,
                    updatedAt: num(d["ago"]).map { now.addingTimeInterval(-$0) }
                        ?? Date(timeIntervalSince1970: num(d["updated_at"]) ?? 0),
                    term: d["term"] as? String ?? "",
                    tty: d["tty"] as? String ?? "",
                    entry: d["entry"] as? String ?? "",
                    title: titles[sid] ?? d["title"] as? String,
                    pid: Int32(num(d["pid"]) ?? 0)))
            }
        }
        // prima chi ti aspetta, poi chi lavora, poi le finite; a parità, la più recente
        let rank: [SessionState: Int] = [.waiting: 0, .working: 1, .done: 2]
        list.sort { (rank[$0.state]!, -$0.updatedAt.timeIntervalSince1970) < (rank[$1.state]!, -$1.updatedAt.timeIntervalSince1970) }
        let err = (try? String(contentsOfFile: Paths.fetchLog, encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Snapshot(now: now, usage: usage, sessions: list,
                        fetchError: (err?.isEmpty ?? true) ? nil : err)
    }
}

enum Fmt {
    private static let days = ["dom", "lun", "mar", "mer", "gio", "ven", "sab"]

    /// 6480 → "1h 48m"
    static func dur(_ seconds: TimeInterval) -> String {
        let m = max(0, Int(seconds / 60))
        if m < 1 { return "<1m" }
        if m < 60 { return "\(m)m" }
        if m < 1440 { return "\(m / 60)h \(m % 60)m" }
        return "\(m / 1440)g \((m % 1440) / 60)h"
    }
    static func hm(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
    static func hms(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: d)
        return String(format: "%02d:%02d:%02d", c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
    }
    /// oggi → "alle 22:42", altrimenti "lun 15/12 09:00"
    static func when(_ d: Date, now: Date) -> String {
        let cal = Calendar.current
        if cal.isDate(d, inSameDayAs: now) { return "alle " + hm(d) }
        let c = cal.dateComponents([.weekday, .day, .month], from: d)
        return String(format: "%@ %02d/%02d %@", days[(c.weekday ?? 1) - 1], c.day ?? 0, c.month ?? 0, hm(d))
    }
    /// versione corta: oggi "23:00", altrimenti "sab 03:00"
    static func whenShort(_ d: Date, now: Date) -> String {
        let cal = Calendar.current
        if cal.isDate(d, inSameDayAs: now) { return hm(d) }
        return "\(days[(cal.component(.weekday, from: d)) - 1]) \(hm(d))"
    }
    static func pct(_ p: Double?) -> String { p.map { "\(Int($0.rounded()))%" } ?? "–" }
}

enum Palette {
    static let green = NSColor(srgbRed: 52 / 255, green: 199 / 255, blue: 89 / 255, alpha: 1)
    static let orange = NSColor(srgbRed: 1, green: 149 / 255, blue: 0, alpha: 1)
    static let red = NSColor(srgbRed: 1, green: 59 / 255, blue: 48 / 255, alpha: 1)
    static let grey = NSColor(srgbRed: 142 / 255, green: 142 / 255, blue: 147 / 255, alpha: 1)

    /// verde < 75%, arancione 75–85%, rosso ≥ 85%; grigio se il dato è vecchio o assente
    static func ns(_ p: Double?, stale: Bool) -> NSColor {
        guard let p, !stale else { return grey }
        return p >= 85 ? red : p >= 75 ? orange : green
    }
    static func color(_ p: Double?, stale: Bool) -> Color { Color(nsColor: ns(p, stale: stale)) }

    static func dynamic(dark: (CGFloat, CGFloat, CGFloat), light: (CGFloat, CGFloat, CGFloat)) -> NSColor {
        NSColor(name: nil) { appearance in
            let c = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: c.0 / 255, green: c.1 / 255, blue: c.2 / 255, alpha: 1)
        }
    }
}

extension Color {
    /// Testo secondario più leggibile del grigio di sistema.
    static let text2 = Color.primary.opacity(0.72)
}
