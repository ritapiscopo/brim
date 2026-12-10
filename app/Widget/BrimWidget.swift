import AppIntents
import os
import SwiftUI
import WidgetKit

private let log = Logger(subsystem: "local.brim", category: "widget")

struct Entry: TimelineEntry {
    let date: Date
    let snap: Snapshot
    var page = 0
    var showLegend = false
}

/// Frecce ‹ › per sfogliare le conversazioni (i widget non possono scorrere).
/// La pagina vive nelle preferenze del widget; il widget si ridisegna da solo dopo il clic.
struct PageIntent: AppIntent {
    static var title: LocalizedStringResource = "Sfoglia le conversazioni"
    static var isDiscoverable = false
    /// +1 / -1 = pagina dopo / prima; 0 = torna alla prima
    @Parameter(title: "Passo") var step: Int
    init() {}
    init(step: Int) { self.step = step }
    func perform() async throws -> some IntentResult {
        Logger(subsystem: "local.brim", category: "widget").notice("freccia: \(step, privacy: .public)")
        let d = UserDefaults.standard
        d.set(step == 0 ? 0 : d.integer(forKey: "page") + step, forKey: "page")
        return .result()
    }
}

/// Bottone ⓘ: apre e chiude la leggenda dentro il widget.
struct LegendIntent: AppIntent {
    static var title: LocalizedStringResource = "Mostra la leggenda"
    static var isDiscoverable = false
    init() {}
    func perform() async throws -> some IntentResult {
        let d = UserDefaults.standard
        d.set(!d.bool(forKey: "legend"), forKey: "legend")
        return .result()
    }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date(), snap: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: Date(), snap: context.isPreview ? .sample : Store.load()))
    }

    /// Un'istantanea al minuto per un quarto d'ora (conti alla rovescia e "da Xm" restano giusti);
    /// poche, così ogni ricarica, e quindi ogni clic sulle frecce, è veloce.
    /// L'app ricarica il widget appena cambiano i dati.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let now = Date()
        let base = Store.load(now: now)
        log.notice("timeline ricaricata: \(base.sessions.count, privacy: .public) conversazioni, stato \(base.overall.rawValue, privacy: .public)")
        let start = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
        let page = UserDefaults.standard.integer(forKey: "page")
        let legend = UserDefaults.standard.bool(forKey: "legend")
        var entries = [Entry(date: now, snap: base, page: page, showLegend: legend)]
        for i in 1...15 {
            let d = start.addingTimeInterval(Double(i) * 60)
            entries.append(Entry(date: d, snap: base.at(d), page: page, showLegend: legend))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct BrimWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry
    private var snap: Snapshot { entry.snap }

    var body: some View {
        Group {
            switch family {
            case .systemSmall: small
            case .systemMedium: medium
            default: large
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .containerBackground(for: .widget) { Color(nsColor: .windowBackgroundColor) }
    }

    private var staleNote: some View {
        Group {
            if snap.isStale, let u = snap.usage {
                Text("agg. alle \(Fmt.hm(u.updatedAt))").font(.system(size: 9)).foregroundStyle(Color.text2)
            }
        }
    }

    // MARK: quadrato: stato in alto, due anelli

    private var small: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text("Claude").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.text2)
                Spacer(minLength: 2)
                OverallBadge(snap: snap)
            }
            Spacer(minLength: 6)
            if let u = snap.usage {
                HStack(alignment: .top, spacing: 14) {
                    LimitRing(label: "5 ore", window: u.fiveHour, snap: snap)
                    LimitRing(label: "Settimana", window: u.sevenDay, snap: snap)
                }
                Spacer(minLength: 2)
                staleNote
            } else {
                Text("Nessun dato").foregroundStyle(Color.text2)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 11)
        .widgetURL(snap.sessions.first(where: { $0.state == .waiting })?.focusURL)
    }

    // MARK: medio: limiti 1/3, conversazioni 2/3

    private var medium: some View {
        GeometryReader { g in
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 4) {
                        Text("Claude").font(.system(size: 12, weight: .semibold))
                        staleNote
                    }
                    if let u = snap.usage {
                        Spacer(minLength: 0)
                        HStack(alignment: .top, spacing: 8) {
                            LimitRing(label: "5 ore", window: u.fiveHour, snap: snap, size: 44, showTime: true)
                                .frame(maxWidth: .infinity)
                            LimitRing(label: "7 giorni", window: u.sevenDay, snap: snap, size: 44, showTime: true)
                                .frame(maxWidth: .infinity)
                        }
                        .frame(maxWidth: .infinity)
                        Spacer(minLength: 0)
                    } else {
                        Text("Nessun dato").font(.system(size: 11)).foregroundStyle(Color.text2)
                    }
                }
                .frame(width: (g.size.width - 12) / 3)

                VStack(alignment: .leading, spacing: 0) {
                    ConversationList(snap: snap, page: entry.page, perPage: 2, maxRowHeight: 34, badge: 20, showState: false,
                                     showLegend: entry.showLegend)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
    }

    // MARK: grande: due riquadri dei limiti + elenco delle conversazioni

    private var large: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 4) {
                Text("Claude").font(.system(size: 13, weight: .semibold))
                Text("· limiti di utilizzo").font(.system(size: 12)).foregroundStyle(Color.text2)
                staleNote
                Spacer(minLength: 4)
                OverallBadge(snap: snap)
            }
            if let u = snap.usage {
                HStack(spacing: 10) {
                    LimitCard(title: "Sessione (5 ore)", window: u.fiveHour, snap: snap)
                    LimitCard(title: "Settimana", window: u.sevenDay, snap: snap)
                }
            } else {
                Text("Nessun dato sui limiti").foregroundStyle(Color.text2)
            }
            ConversationList(snap: snap, page: entry.page, perPage: 3, maxRowHeight: 38, badge: 24, showState: true,
                             showLegend: entry.showLegend, badgeInHeader: false)
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.07)))
        }
        .padding(14)
    }
}

/// Elenco delle conversazioni a pagine: quante righe ci stanno lo decide lo spazio disponibile.
struct ConversationList: View {
    let snap: Snapshot
    let page: Int
    let perPage: Int
    let maxRowHeight: CGFloat
    let badge: CGFloat
    let showState: Bool
    let showLegend: Bool
    var badgeInHeader = true

    private let gap: CGFloat = 6
    private let headerH: CGFloat = 16
    private let footerH: CGFloat = 16

    var body: some View {
        GeometryReader { g in
            let avail = g.size.height - headerH - footerH - 2 * gap
            let n = snap.sessions.count
            let pages = max(1, (n + perPage - 1) / perPage)
            let p = ((page % pages) + pages) % pages
            let slice = Array(snap.sessions.dropFirst(p * perPage).prefix(perPage))
            // righe alte quanto serve per riempire lo spazio, senza superare il massimo
            let rowH = max(18, min(maxRowHeight, (avail - gap * CGFloat(perPage - 1)) / CGFloat(perPage)))

            VStack(alignment: .leading, spacing: gap) {
                HStack(spacing: 6) {
                    Text("Conversazioni").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.text2)
                    Spacer(minLength: 4)
                    if pages > 1 {
                        Pager(page: p, pages: pages)
                    } else if badgeInHeader {
                        OverallBadge(snap: snap)
                    }
                }
                .frame(height: headerH)

                ZStack(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: gap) {
                        if n == 0 {
                            Text("Nessuna conversazione attiva").font(.system(size: 11)).foregroundStyle(Color.text2)
                        }
                        ForEach(slice) { s in
                            Group {
                                if let url = s.focusURL {
                                    Link(destination: url) { SessionRow(s: s, now: snap.now, badge: badge, showState: showState) }
                                } else {
                                    SessionRow(s: s, now: snap.now, badge: badge, showState: showState)
                                }
                            }
                            .frame(height: rowH)
                        }
                        Spacer(minLength: 0)
                    }
                    if showLegend { LegendPanel() }
                }
                .frame(maxHeight: .infinity)

                HStack {
                    Spacer(minLength: 0)
                    Button(intent: LegendIntent()) {
                        HStack(spacing: 3) {
                            Image(systemName: showLegend ? "xmark.circle.fill" : "info.circle")
                            Text(showLegend ? "chiudi" : "leggenda")
                        }
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Color.text2)
                    }
                    .buttonStyle(.plain)
                }
                .frame(height: footerH)
            }
        }
    }
}

/// Leggenda aperta dal bottone ⓘ, sopra l'elenco.
struct LegendPanel: View {
    private let rows: [(SessionState, String)] = [
        (.working, "Claude sta lavorando"),
        (.waiting, "aspetta il tuo ok"),
        (.done, "ha finito di rispondere"),
    ]
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(rows, id: \.0) { st, text in
                HStack(spacing: 6) {
                    StateBadge(state: st, size: 18)
                    Text(st.label).font(.system(size: 11, weight: .semibold)).foregroundStyle(st.tint)
                    Text(text).font(.system(size: 10)).foregroundStyle(Color.text2).lineLimit(1).minimumScaleFactor(0.8)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color(nsColor: .windowBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.primary.opacity(0.12)))
    }
}

/// ‹ 2/4 › — il numero riporta alla prima pagina.
struct Pager: View {
    let page: Int
    let pages: Int
    var body: some View {
        HStack(spacing: 5) {
            Button(intent: PageIntent(step: -1)) { arrow("chevron.left") }.buttonStyle(.plain)
            Button(intent: PageIntent(step: 0)) {
                Text("\(page + 1)/\(pages)")
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundStyle(page == 0 ? Color.text2 : Color.primary)
            }
            .buttonStyle(.plain)
            Button(intent: PageIntent(step: 1)) { arrow("chevron.right") }.buttonStyle(.plain)
        }
    }
    private func arrow(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 10, weight: .bold))
            .frame(width: 16, height: 16)
            .background(Circle().fill(Color.primary.opacity(0.1)))
    }
}

@main
struct BrimWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BrimWidget", provider: Provider()) { entry in
            BrimWidgetView(entry: entry)
        }
        .configurationDisplayName("Brim")
        .description("Limiti d'uso di Claude e stato delle conversazioni.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()   // margini nostri, calibrati per ogni formato
    }
}
