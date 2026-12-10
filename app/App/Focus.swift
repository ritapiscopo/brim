import AppKit

/// Conversazioni Code dell'app Claude: l'app tiene un file per conversazione che collega
/// il session_id di Claude Code (quello che ricevono gli hook) al proprio id "local_…" e al titolo.
enum DesktopSessions {
    struct Info { let appId: String; let title: String? }

    static func scan() -> [String: Info] {
        var map: [String: Info] = [:]
        guard let it = FileManager.default.enumerator(atPath: Paths.desktopSessions) else { return map }
        for case let rel as String in it where (rel as NSString).lastPathComponent.hasPrefix("local_") && rel.hasSuffix(".json") {
            guard let d = Store.json(Paths.desktopSessions + "/" + rel) as? [String: Any],
                  let appId = d["sessionId"] as? String,
                  (d["isArchived"] as? Bool) != true else { continue }
            let info = Info(appId: appId, title: d["title"] as? String)
            for key in ["cliSessionId", "lastAssistantCliSessionId"] {
                if let cli = d[key] as? String, !cli.isEmpty { map[cli] = info }
            }
        }
        return map
    }
}

/// "Portami lì": porta in primo piano la finestra della conversazione, e con lei la sua scrivania.
enum Focus {
    static func go(_ s: SessionInfo) {
        if s.isDesktop {
            if let info = DesktopSessions.scan()[s.id],
               let url = URL(string: "claude://code/continue?session=\(info.appId)&source=desktop_action") {
                NSWorkspace.shared.open(url)
            } else {
                openApp("Claude")
            }
            return
        }
        let tty = s.tty.filter { $0.isLetter || $0.isNumber || $0 == "/" }
        switch s.term {
        case "Apple_Terminal":
            if !tty.isEmpty, run(terminalScript(tty)) { return }
            openApp("Terminal")
        case "iTerm.app":
            if !tty.isEmpty, run(itermScript(tty)) { return }
            openApp("iTerm")
        case "vscode":
            if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.microsoft.VSCode"), !s.path.isEmpty {
                NSWorkspace.shared.open([URL(fileURLWithPath: s.path)], withApplicationAt: app,
                                        configuration: NSWorkspace.OpenConfiguration())
            }
        default:
            if !s.path.isEmpty { NSWorkspace.shared.open(URL(fileURLWithPath: s.path)) }
        }
    }

    private static func openApp(_ name: String) {
        let url = URL(fileURLWithPath: "/Applications/\(name).app")
        let sys = URL(fileURLWithPath: "/System/Applications/Utilities/\(name).app")
        let target = FileManager.default.fileExists(atPath: url.path) ? url : sys
        NSWorkspace.shared.openApplication(at: target, configuration: NSWorkspace.OpenConfiguration())
    }

    /// true se lo script ha trovato la scheda
    private static func run(_ source: String) -> Bool {
        var err: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&err)
        return err == nil && result?.stringValue == "ok"
    }

    private static func terminalScript(_ tty: String) -> String { """
        tell application "Terminal"
          repeat with w in windows
            repeat with t in tabs of w
              if tty of t is "\(tty)" then
                set selected of t to true
                set index of w to 1
                activate
                return "ok"
              end if
            end repeat
          end repeat
        end tell
        return "no"
        """ }

    private static func itermScript(_ tty: String) -> String { """
        tell application "iTerm2"
          repeat with w in windows
            repeat with t in tabs of w
              repeat with s in sessions of t
                if tty of s is "\(tty)" then
                  select w
                  tell t to select
                  tell s to select
                  activate
                  return "ok"
                end if
              end repeat
            end repeat
          end repeat
        end tell
        return "no"
        """ }
}
