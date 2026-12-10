import SwiftUI

// Viste comuni a menu e widget.

// MARK: limiti

/// Barra orizzontale: titolo e percentuale sopra, ripristino sotto (menu).
struct LimitBar: View {
    let title: String
    let window: LimitWindow?
    let snap: Snapshot

    var body: some View {
        let p = snap.pct(window)
        let c = Palette.color(p, stale: snap.isStale)
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 4)
                Text(Fmt.pct(p))
                    .font(.system(size: 13, weight: .bold).monospacedDigit())
                    .foregroundStyle(c)
            }
            ProgressCapsule(p: p, color: c, height: 6)
            Text(ResetText.long(window, snap))
                .font(.system(size: 11))
                .foregroundStyle(Color.text2)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
    }
}

/// Versione stretta per il widget medio: "5 ore  84%", barra, "tra 32m · 23:00".
struct LimitMini: View {
    let title: String
    let window: LimitWindow?
    let snap: Snapshot

    var body: some View {
        let p = snap.pct(window)
        let c = Palette.color(p, stale: snap.isStale)
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.system(size: 11, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 2)
                Text(Fmt.pct(p))
                    .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(c)
            }
            ProgressCapsule(p: p, color: c, height: 5)
            Text(ResetText.short(window, snap))
                .font(.system(size: 10).monospacedDigit())
                .foregroundStyle(Color.text2)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

/// Riquadro per il widget grande: percentuale grande, barra, ripristino su due righe.
struct LimitCard: View {
    let title: String
    let window: LimitWindow?
    let snap: Snapshot

    var body: some View {
        let p = snap.pct(window)
        let c = Palette.color(p, stale: snap.isStale)
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.text2)
            Text(Fmt.pct(p))
                .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(c)
            ProgressCapsule(p: p, color: c, height: 7)
            VStack(alignment: .leading, spacing: 1) {
                Text(ResetText.countdown(window, snap)).font(.system(size: 11, weight: .medium).monospacedDigit())
                Text(ResetText.at(window, snap)).font(.system(size: 10)).foregroundStyle(Color.text2)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.07)))
    }
}

/// Anello per il formato quadrato: percentuale grande al centro.
struct LimitRing: View {
    let label: String
    let window: LimitWindow?
    let snap: Snapshot
    var size: CGFloat = 52
    /// sotto l'anello: conto alla rovescia ("tra 32m") oppure solo l'orario del ripristino ("23:00")
    var showTime = false

    var body: some View {
        let p = snap.pct(window)
        let c = Palette.color(p, stale: snap.isStale)
        VStack(spacing: 0) {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.14), lineWidth: 6)
                Circle()
                    .trim(from: 0, to: (p ?? 0) / 100)
                    .stroke(c, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(Fmt.pct(p))
                    .font(.system(size: size * 0.27, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(snap.isStale ? Color.text2 : .primary)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .padding(.horizontal, size * 0.13)
            }
            .frame(width: size, height: size)
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.top, size < 50 ? 6 : 8)
            Text(showTime ? ResetText.time(window, snap) : ResetText.countdown(window, snap, short: true))
                .font(.system(size: 10).monospacedDigit())
                .foregroundStyle(Color.text2)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.top, 1)
        }
    }
}

struct ProgressCapsule: View {
    let p: Double?
    let color: Color
    let height: CGFloat
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.14))
                if let p, p > 0 {
                    Capsule().fill(color).frame(width: max(g.size.height, g.size.width * p / 100))
                }
            }
        }
        .frame(height: height)
    }
}

/// Testi del ripristino.
enum ResetText {
    static func countdown(_ w: LimitWindow?, _ snap: Snapshot, short: Bool = false) -> String {
        guard let w, w.used != nil else { return short ? "–" : "nuova finestra" }
        if short, let r = w.resetsAt, r <= snap.now { return "–" }
        guard let r = w.resetsAt else { return "" }
        if r <= snap.now { return "azzerata" }
        return "tra " + Fmt.dur(r.timeIntervalSince(snap.now))
    }
    static func time(_ w: LimitWindow?, _ snap: Snapshot) -> String {
        guard let w, w.used != nil else { return "–" }
        guard let r = w.resetsAt else { return "" }
        if r <= snap.now { return "–" }
        return Fmt.whenShort(r, now: snap.now)
    }
    static func at(_ w: LimitWindow?, _ snap: Snapshot) -> String {
        guard let r = w?.resetsAt else { return "" }
        return Fmt.when(r, now: snap.now)
    }
    static func short(_ w: LimitWindow?, _ snap: Snapshot) -> String {
        guard let w, w.used != nil else { return "nuova finestra" }
        guard let r = w.resetsAt else { return "" }
        if r <= snap.now { return "azzerata alle \(Fmt.hm(r))" }
        return "tra \(Fmt.dur(r.timeIntervalSince(snap.now))) · \(Fmt.whenShort(r, now: snap.now))"
    }
    static func long(_ w: LimitWindow?, _ snap: Snapshot) -> String {
        guard let w, w.used != nil else { return "Nuova finestra: parte al prossimo messaggio" }
        guard let r = w.resetsAt else { return "Ripristino sconosciuto" }
        if r <= snap.now { return "Ripristinata \(Fmt.when(r, now: snap.now))" }
        return "Si azzera \(Fmt.when(r, now: snap.now)) · tra \(Fmt.dur(r.timeIntervalSince(snap.now)))"
    }
}

// MARK: stato delle conversazioni

/// Icona di stato (SF Symbol colorato).
struct StateIcon: View {
    let state: SessionState
    var size: CGFloat = 11
    var body: some View {
        Image(systemName: state.symbol)
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(state.tint)
            .frame(width: size + 4)
    }
}

/// Icona dentro un cerchietto colorato (righe delle conversazioni).
struct StateBadge: View {
    let state: SessionState
    var size: CGFloat = 22
    var body: some View {
        Image(systemName: state.symbol)
            .font(.system(size: size * 0.5, weight: .bold))
            .foregroundStyle(state.tint)
            .frame(width: size, height: size)
            .background(Circle().fill(state.tint.opacity(0.18)))
    }
}

/// Stato complessivo: icona + parola.
struct OverallBadge: View {
    let snap: Snapshot
    var body: some View {
        HStack(spacing: 3) {
            if snap.sessions.isEmpty {
                Text("nessuna attiva").font(.system(size: 10)).foregroundStyle(Color.text2)
            } else {
                StateIcon(state: snap.overall, size: 10)
                Text(snap.overall.label).font(.system(size: 11, weight: .semibold)).foregroundStyle(snap.overall.tint)
            }
        }
        .lineLimit(1)
    }
}

/// Piccola leggenda delle icone.
struct StateLegend: View {
    var body: some View {
        HStack(spacing: 9) {
            ForEach(SessionState.all, id: \.self) { st in
                HStack(spacing: 2) {
                    StateIcon(state: st, size: 8)
                    Text(st.label).font(.system(size: 9)).foregroundStyle(Color.text2).fixedSize()
                }
            }
        }
        .lineLimit(1)
    }
}

/// Una conversazione: cerchietto di stato, progetto, titolo (o dove gira), da quanto.
struct SessionRow: View {
    let s: SessionInfo
    let now: Date
    var badge: CGFloat = 20
    var showState = true

    private var subtitle: String {
        if let t = s.title, !t.isEmpty { return t }
        return s.place
    }

    var body: some View {
        HStack(spacing: 7) {
            StateBadge(state: s.state, size: badge)
            VStack(alignment: .leading, spacing: 1) {
                Text(s.project)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.system(size: 10)).foregroundStyle(Color.text2).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 1) {
                if showState {
                    Text(s.state.label).font(.system(size: 10, weight: .medium)).foregroundStyle(s.state.tint)
                }
                Text("da \(Fmt.dur(now.timeIntervalSince(s.updatedAt)))")
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(Color.text2)
            }
            .lineLimit(1)
            .fixedSize()
        }
    }
}
