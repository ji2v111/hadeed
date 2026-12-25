import SwiftUI

enum Route: Hashable { case exercise(String), exerciseEdit(id: String?, from: String?), exercises, routine(String), workout(String), editor, save(String?), done(String), explore, program(String), trainer, calendar, measures, measure(String?), stats, sets, dist, week, main, month, year, settings, me, advanced, claude, data, units, warmup, logging }
@MainActor @Observable final class Router { var path: [Route] = []; func go(_ r: Route) { path.append(r) }; func back() { if !path.isEmpty { path.removeLast() } } }
@MainActor @Observable final class Nav { static let shared = Nav(); let main = Router(); let live = Router(); var tab = 0; var liveOn = false
    func openLive() { if !liveOn { live.path = []; liveOn = true } }; func closeLive() { liveOn = false }
    /// After saving: back to the first tab.
    func home() { main.path = []; tab = 0; liveOn = false } }
extension View { func routes() -> some View { navigationDestination(for: Route.self) { r in Group { switch r {
    case .exercise(let i): ExercisePage(id: i); case .exerciseEdit(let i, let f): ExerciseEdit(id: i, from: f); case .exercises: Picker_(); case .routine(let i): RoutinePage(id: i); case .workout(let i): WorkoutPage(id: i); case .editor: Editor(); case .save(let i): SavePage(id: i); case .done(let i): DonePage(id: i)
    case .explore: Explore(); case .program(let i): ProgramPage(id: i); case .trainer: Trainer(); case .calendar: CalendarPage(); case .measures: Measures(); case .measure(let i): MeasureEdit(id: i); case .stats: Stats(); case .sets: SetsPage(); case .dist: DistPage(); case .week: WeekPage(); case .main: MainPage(); case .month: MonthPage(); case .year: YearPage()
    case .settings: SettingsPage(); case .me: MePage(); case .advanced: AdvancedPage(); case .claude: ClaudePage(); case .data: DataPage(); case .units: UnitsPage(); case .warmup: WarmupPage(); case .logging: LoggingPage() } } } } }

/* ---------- starting and changing things ---------- */
@MainActor enum Go {
    static var s: Store { .shared }
    private static func begin(_ a: Active) { Task {
        if s.active != nil, !(await Ask.confirm(t("عندك تمرين شغّال", "You have a workout in progress"), t("إذا بدأت جديد، ينحذف التمرين الحالي.", "Starting a new one discards the current workout."), t("ابدأ جديد", "Start new"), danger: true)) { return }
        RestTimer.stop(); var a = a; a.bw = s.latestBW(); s.active = a; Buzz.ok(); Nav.shared.liveOn = false; Nav.shared.openLive() } }
    static var partOfDay: String { let h = cal.component(.hour, from: Date()); return h < 5 ? t("تمرين الليل", "Night Workout") : h < 12 ? t("تمرين الصباح", "Morning Workout") : h < 17 ? t("تمرين الظهر", "Afternoon Workout") : t("تمرين المساء", "Evening Workout") }
    static func empty(_ day: Double? = nil) { begin(Active(title: partOfDay, start: nowMs(), exs: [], forDate: day)) }
    static func routine(_ r: Routine) { begin(Active(title: r.title, start: nowMs(), exs: s.prefill(r.exs, routineId: r.id, trainer: r.trainer == true), routineId: r.id)) }
    static func copy(_ w: Workout) { begin(Active(title: w.title, start: nowMs(), exs: cloneExs(w.exs))) }
    static func discard() async -> Bool { guard await Ask.confirm(t("حذف التمرين؟", "Discard workout?"), t("ما راح ينحفظ أي شي من هذا التمرين.", "Nothing from this workout will be saved."), t("حذف التمرين", "Discard workout"), danger: true) else { return false }; RestTimer.stop(); withAnimation(.pop) { s.active = nil }; return true }
    static func bodyweight() async { let u = s.settings.weightUnit; guard let v = await Ask.number("\(t("وزن الجسم", "Body weight")) (\(u.label))", s.latestBW().map(u.from)), v > 0 else { return }; let d = dayKey(Date()); var m = s.measures[d] ?? Measure(id: d, date: d); m[.weight] = u.toKg(v); s.put(m); s.active?.bw = u.toKg(v); Toast.show(t("تحدّث وزن الجسم", "Body weight updated")) }
}
/// What the editor page is changing: a routine, or the exercises of a saved workout.
@MainActor @Observable final class Draft { static let shared = Draft(); var r = Routine(title: "", exs: []); var isNew = false; var workout: Workout?; @ObservationIgnored var before = Routine(title: "", exs: [])
    static func routine(_ x: Routine, new: Bool = false, _ go: Router) { let d = shared; d.r = x; d.before = x; d.isNew = new; d.workout = nil; go.go(.editor) }
    static func workout(_ w: Workout, _ go: Router) { let d = shared; d.r = Routine(title: w.title, exs: w.exs); d.before = d.r; d.isNew = false; d.workout = w; go.go(.editor) }
    static func from(_ w: Workout, _ go: Router) { routine(Routine(title: w.title, idx: Store.shared.nextIdx, exs: cloneExs(w.exs).map { var e = $0; e.note = nil; return e }), new: true, go) } }

/* ---------- the frame of the app ---------- */
struct Shell: View {
    @State private var nav = Nav.shared; @State private var seen: Set<Int> = []
    var body: some View {
        NavigationStack(path: Bindable(nav.main).path) {
            ZStack { ForEach(0..<3, id: \.self) { i in if i == nav.tab || seen.contains(i) { page(i).opacity(i == nav.tab ? 1 : 0).offset(x: i == nav.tab ? 0 : CGFloat(i < nav.tab ? -40 : 40) * (isAr ? -1 : 1)).allowsHitTesting(i == nav.tab).accessibilityHidden(i != nav.tab) } } }
                .background { Backdrop() }.safeAreaInset(edge: .bottom, spacing: 0) { TabBar() }.toolbar(.hidden, for: .navigationBar).routes()
        }.environment(nav.main)
            .onAppear { seen.insert(nav.tab) }.onChange(of: nav.tab) { _, n in seen.insert(n) }
            .fullScreenCover(isPresented: $nav.liveOn) { NavigationStack(path: Bindable(nav.live).path) { Live().routes() }.environment(nav.live).environment(\.layoutDirection, isAr ? .rightToLeft : .leftToRight) }
    }
    @ViewBuilder private func page(_ i: Int) -> some View { switch i { case 0: Home(); case 1: WorkoutTab(); default: Profile() } }
}
/// A tab page: a bar that stays, then a large title that scrolls.
struct Tab_<L: View, R: View, V: View>: View {
    var title: String; @ViewBuilder var left: L; @ViewBuilder var right: R; @ViewBuilder var v: V; @State private var y: CGFloat = 0
    init(_ t: String, @ViewBuilder left: () -> L = { EmptyView() }, @ViewBuilder right: () -> R = { EmptyView() }, @ViewBuilder v: () -> V) { title = t; self.left = left(); self.right = right(); self.v = v() }
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 14) { Text(title).ui(33, .b).accessibilityAddTraits(.isHeader).opacity(1 - Double(max(0, y - 10) / 40)); v }.padding(.horizontal, 16).padding(.bottom, 30) }
            .defaultScrollAnchor(Demo.bottom ? .bottom : nil).onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, n in y = n }
            .safeAreaInset(edge: .top, spacing: 0) { HStack(spacing: 4) { left; Spacer(minLength: 0); SyncBadge(); right }.overlay { Text(title).ui(16, .s).opacity(Double(min(max(0, y - 34) / 16, 1))).offset(y: max(0, 8 - max(0, y - 34) / 2)) }.padding(.horizontal, 10).frame(height: 52).background { Rectangle().fill(.ultraThinMaterial).overlay(C.bg.opacity(0.45)).ignoresSafeArea().opacity(Double(min(max(0, y) / 40, 1))) } }
    }
}
struct TabBar: View {
    @State private var nav = Nav.shared; @Namespace private var ns; private let store = Store.shared
    private let items: [(String, String, String, String)] = [("house", "house.fill", "الرئيسية", "Home"), ("dumbbell", "dumbbell.fill", "التمرين", "Workout"), ("person.crop.circle", "person.crop.circle.fill", "حسابي", "Profile")]
    var body: some View {
        VStack(spacing: 10) {
            if let a = store.active { NowBar(a: a).transition(.move(edge: .bottom).combined(with: .opacity)) }
            HStack(spacing: 0) { ForEach(0..<3, id: \.self) { i in let on = nav.tab == i, x = items[i]
                Button { withAnimation(.pop) { nav.tab = i } } label: { HStack(spacing: 7) { Image(systemName: on ? x.1 : x.0).font(.system(size: 19, weight: .semibold)).symbolEffect(.bounce, value: on); if on { Text(t(x.2, x.3)).font(.ui(14, .s)).lineLimit(1).fixedSize().transition(.opacity) } }.foregroundStyle(on ? C.on : C.dim).padding(.horizontal, 20).frame(height: 48).frame(maxWidth: on ? nil : .infinity).background { if on { Capsule().fill(C.accent).matchedGeometryEffect(id: "t", in: ns) } }.contentShape(Capsule()) }.buttonStyle(.plain).accessibilityLabel(t(x.2, x.3)).accessibilityAddTraits(on ? .isSelected : []) } }
                .padding(6).background { Capsule().fill(.ultraThinMaterial).overlay(Capsule().fill(C.card.opacity(0.72))).overlay(Capsule().strokeBorder(C.line)) }.shadow(color: .black.opacity(0.16), radius: 18, y: 8).sensoryFeedback(.selection, trigger: nav.tab)
        }.padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 6)
    }
}
struct NowBar: View {
    var a: Active
    var body: some View {
        HStack(spacing: 10) {
            Button { Nav.shared.openLive() } label: { HStack(spacing: 10) { Thumb(ex: a.exs.first { $0.sets.contains { !$0.isDone } }.flatMap { Store.shared.ex($0.exId) } ?? a.exs.last.flatMap { Store.shared.ex($0.exId) }, size: 44).opacity(a.exs.isEmpty ? 0.5 : 1)
                VStack(alignment: .leading, spacing: 0) { Text(a.title).ui(15, .s, C.on).lineLimit(1); TimelineView(.periodic(from: .now, by: 1)) { _ in let r = Store.shared.rest; Text(a.pausedAt != nil ? t("متوقف مؤقتاً", "Paused") : r != nil ? "\(t("راحة", "Rest")) \(clock(max(0, Int(((r!.end - nowMs()) / 1000).rounded(.up)))))" : clock(elapsed(a))).num(17, C.on) } }.frame(maxWidth: .infinity, alignment: .leading); Text(t("كمّل", "Resume")).ui(15, .b, C.on) }.contentShape(Rectangle()) }.buttonStyle(Press(scale: 0.98))
            IconBtn(n: "xmark", label: t("حذف التمرين", "Discard workout"), c: C.on, size: 15) { Task { _ = await Go.discard() } }
        }.padding(.leading, 10).padding(.vertical, 6).background(C.accent, in: RoundedRectangle(cornerRadius: 26, style: .continuous)).shadow(color: C.accent.opacity(0.35), radius: 16, y: 6)
    }
}

/* ---------- internet and sync ---------- */
/// Always in view: is there internet, and does the server have everything.
struct SyncBadge: View {
    @State private var open = Demo.screen == "sync"; private let y = Syncer.shared; @Environment(Router.self) private var go
    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 6) {
                Image(systemName: y.online ? "wifi" : "wifi.slash").font(.system(size: 13, weight: .bold)).foregroundStyle(y.online ? C.mint : C.amber).contentTransition(.symbolEffect(.replace))
                switch y.state { case .busy: ProgressView().controlSize(.mini).tint(C.text); case .failed: Image(systemName: "exclamationmark").font(.system(size: 12, weight: .black)).foregroundStyle(C.red); case .synced: Image(systemName: "checkmark").font(.system(size: 11, weight: .black)).foregroundStyle(C.mint); case .offline, .waiting: if y.pending > 0 { Text(verbatim: "\(y.pending)").num(14, C.amber) }; case .unlinked: EmptyView() }
            }.padding(.horizontal, 11).frame(height: 32).background(C.raised.opacity(0.9), in: Capsule()).frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(Press()).animation(.pop, value: y.pending).accessibilityLabel(y.online ? t("متصل بالإنترنت", "Online") : t("بدون إنترنت", "Offline")).accessibilityValue(y.headline)
            .sheet(isPresented: $open) { SyncSheet { open = false; go.go(.claude) } }
    }
}
extension Syncer {
    var headline: String { switch state { case .unlinked: return t("البيانات على جهازك فقط", "Data is on this phone only"); case .busy: return t("جاري المزامنة…", "Syncing…"); case .synced: return t("كل شي متزامن", "Everything is synced"); case .failed: return t("المزامنة ما كملت", "Sync did not finish"); case .waiting: return t("\(cnt(pending, .change)) بانتظار المزامنة", "\(cnt(pending, .change)) waiting to sync"); case .offline: return pending > 0 ? t("\(cnt(pending, .change)) محفوظة، ترتفع مع رجوع النت", "\(cnt(pending, .change)) saved, uploading when back online") : t("كل شي محفوظ ومتزامن", "Everything is saved and synced") } }
    func text(_ e: SyncErr) -> String { switch e { case .net: return t("ما وصلنا للسيرفر. تأكد من الإنترنت والرابط.", "Could not reach the server. Check your connection and the address."); case .key: return t("المفتاح غير صحيح.", "The key is wrong."); case .url: return t("هذا الرابط مو سيرفر حديد.", "This address is not a Hadeed server."); case .server: return t("السيرفر رد بخطأ. جرّب مرة ثانية.", "The server returned an error. Try again.") } }
}
struct SyncSheet: View {
    var connect: () -> Void; private let y = Syncer.shared
    var body: some View {
        let ok = y.state == .synced || (y.state == .offline && y.pending == 0)
        SheetBody("") {
            VStack(spacing: 12) {
                ZStack { Circle().fill((y.state == .failed ? C.red : ok ? C.mint : y.state == .unlinked ? C.dim : C.amber).opacity(0.16)).frame(width: 96, height: 96); Image(systemName: y.state == .busy ? "arrow.triangle.2.circlepath" : y.state == .failed ? "exclamationmark.icloud.fill" : y.state == .unlinked ? "iphone" : ok ? "checkmark.icloud.fill" : "icloud.and.arrow.up.fill").font(.system(size: 40, weight: .semibold)).foregroundStyle(y.state == .failed ? C.red : ok ? C.mint : y.state == .unlinked ? C.text : C.amber).contentTransition(.symbolEffect(.replace)).symbolEffect(.rotate, isActive: y.state == .busy) }
                Text(y.headline).ui(21, .b); if let e = y.err, y.state == .failed { Text(y.text(e)).ui(14, .r, C.red) }
            }.multilineTextAlignment(.center).frame(maxWidth: .infinity).animation(.pop, value: y.state)
            VStack(spacing: 0) {
                Item(t("الإنترنت", "Internet"), icon: y.online ? "wifi" : "wifi.slash", right: { Text(y.online ? t("متصل", "Connected") : t("غير متصل", "Offline")).ui(15, .s, y.online ? C.mint : C.amber) })
                if y.url != nil { Item(t("بانتظار المزامنة", "Waiting to sync"), icon: "tray.and.arrow.up", right: { Text(verbatim: "\(y.pending)").num(20) }); Item(t("آخر مزامنة", "Last sync"), icon: "clock", last: true, right: { Text(y.last.map { ago($0) } ?? t("ما صارت", "Never")).ui(15, .m, C.dim) }) }
                else { Item(t("محفوظ على الجهاز", "Saved on this phone"), icon: "internaldrive", last: true, right: { Text(cnt(Store.shared.workouts.count, .workout)).ui(15, .m, C.dim) }) }
            }.padding(.horizontal, 14).well(20)
            if y.url == nil { Text(t("التطبيق يشتغل كامل بدون إنترنت. إذا تبي Claude يقرأ تمارينك، اربط سيرفرك الخاص.", "The app works fully without internet. If you want Claude to read your workouts, link your own server.")).ui(14, .r, C.dim); Btn(t("ربط السيرفر", "Link a server"), "link", .soft, go: connect) }
            else { if !y.online { Text(t("تقدر تكمل تسجيلك عادي. البيانات ترتفع لحالها أول ما يرجع الإنترنت.", "Keep logging as usual. Your data uploads by itself as soon as you are back online.")).ui(14, .r, C.dim) }
                Btn(y.state == .busy ? t("جاري المزامنة…", "Syncing…") : t("زامن الآن", "Sync now"), "arrow.triangle.2.circlepath", busy: y.state == .busy) { Task { if await y.sync() { Buzz.ok() } else { Buzz.bad() } } }.disabled(!y.online || y.state == .busy) }
        }
    }
}
