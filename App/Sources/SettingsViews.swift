import SwiftUI
import UniformTypeIdentifiers

private struct Box<V: View>: View { var i = 0; @ViewBuilder var v: V; var body: some View { Card(pad: 0, i: i) { VStack(spacing: 0) { v }.padding(.horizontal, 16) } } }
private struct Label_: View { var s: String; init(_ s: String) { self.s = s }; var body: some View { Text(s).ui(16, .s).padding(.top, 4) } }
struct SettingsPage: View {
    @State private var st = Store.shared; @Environment(Router.self) private var go
    var body: some View { Page(t("الإعدادات", "Settings")) {
        Button { go.go(.me) } label: { HStack(spacing: 14) { Avatar(size: 60); VStack(alignment: .leading, spacing: 0) { Text(st.settings.name.isEmpty ? t("أضف اسمك", "Add your name") : st.settings.name).ui(19, .b); Text(t("الملف الشخصي", "Profile")).ui(13, .r, C.dim) }; Spacer(); Image(systemName: "chevron.forward").font(.system(size: 13, weight: .bold)).foregroundStyle(C.dim) }.padding(16).cardBack() }.buttonStyle(Press(scale: 0.98)).appear(0)
        Label_("اللغة · Language"); Seg($st.settings.lang, [(.ar, "العربية"), (.en, "English")])
        Label_(t("المظهر", "Theme")); Seg($st.settings.theme, [(.dark, t("داكن", "Dark")), (.light, t("فاتح", "Light")), (.system, t("حسب الجهاز", "System"))])
        Head(t("التفضيلات", "Preferences")); Box(i: 1) { Item(t("التمارين", "Workouts"), icon: "dumbbell", sub: t("المؤقت، الأصوات، الإحماء، RPE", "Timer, sounds, warm-up, RPE")) { go.go(.logging) }; Item(t("الوحدات", "Units"), icon: "ruler", sub: "\(st.settings.weightUnit.label) · \(st.settings.distUnit.label)", last: true) { go.go(.units) } }
        Head(t("البيانات", "Data")); Box(i: 2) { Item(t("تصدير واستيراد", "Export & Import Data"), icon: "arrow.up.arrow.down", sub: t("من Hevy أو Strong", "From Hevy or Strong")) { go.go(.data) }; Item(t("إعدادات متقدمة", "Advanced settings"), icon: "slider.horizontal.3", sub: t("كونيكتر Claude وحذف البيانات", "Claude connector and deleting data"), last: true) { go.go(.advanced) } }
        Text(verbatim: "\(t("حديد", "Hadeed")) 2.0").ui(12, .m, C.dim).frame(maxWidth: .infinity).padding(.top, 8)
    } }
}
struct AdvancedPage: View {
    private let st = Store.shared; @Environment(Router.self) private var go; private let y = Syncer.shared
    var body: some View { Page(t("إعدادات متقدمة", "Advanced settings")) {
        Box(i: 0) { Item(t("كونيكتر Claude", "Claude connector"), icon: "link", sub: y.url == nil ? t("خلّ Claude يقرأ تمارينك ويجهز لك روتينات", "Let Claude read your workouts and build routines") : y.headline, last: true) { go.go(.claude) } }
        Box(i: 1) { Item(t("حذف كل البيانات", "Delete all data"), icon: "trash", danger: true, last: true) { Task {
            let w = t("حذف", "DELETE"); guard await Ask.confirm(t("حذف كل شي؟", "Delete everything?"), t("تنحذف كل تمارينك وروتيناتك وقياساتك من الجهاز. صدّرها أول إذا تبيها.", "All workouts, routines and measurements are removed from this device. Export first if you need them."), t("كمّل", "Continue"), danger: true) else { return }
            guard await Ask.text(t("اكتب \"\(w)\" للتأكيد", "Type \"\(w)\" to confirm"), ok: t("حذف نهائي", "Delete for good")) == w else { return }; y.unlink(); RestTimer.stop(); st.wipe(); go.path = []; Toast.show(t("انحذفت البيانات", "Data deleted")) } } }
    } }
}
struct MePage: View {
    @State private var st = Store.shared; @State private var date = false
    var body: some View { Page(t("الملف الشخصي", "Profile"), large: false) {
        PickPhoto(remove: st.settings.avatar == nil ? nil : { st.settings.avatar = nil }, got: { st.settings.avatar = $0.first?.uri }) { Avatar(size: 124).overlay(alignment: .bottomTrailing) { Image(systemName: "camera.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(C.on).frame(width: 36, height: 36).background(C.accent, in: Circle()) } }.frame(maxWidth: .infinity)
        Label_(t("الاسم", "Name")); Field(t("الاسم", "Name"), $st.settings.name); Label_(t("نبذة", "Bio")); Field(t("نبذة", "Bio"), $st.settings.bio, lines: 2...5)
        Box { Item(t("تاريخ الميلاد", "Birthday"), icon: "birthday.cake", sub: st.settings.birth.isEmpty ? t("اختياري", "Optional") : dateText(fromKey(st.settings.birth)), last: true) { date = true } }
    }.sheet(isPresented: $date) { DatePick(d: fromKey(st.settings.birth.isEmpty ? "2000-01-01" : st.settings.birth), time: false) { st.settings.birth = dayKey($0) } } }
}
struct UnitsPage: View { @State private var st = Store.shared
    var body: some View { Page(t("الوحدات", "Units")) { Label_(t("الوزن", "Weight")); Seg($st.settings.weightUnit, [(.kg, t("كيلو", "kg")), (.lb, t("رطل", "lbs"))]); Label_(t("المسافة", "Distance")); Seg($st.settings.distUnit, [(.km, t("كيلومتر", "Kilometers")), (.mi, t("ميل", "Miles"))]); Label_(t("قياسات الجسم", "Body measurements")); Seg($st.settings.bodyUnit, [(.cm, t("سنتيمتر", "cm")), (.in, t("إنش", "in"))]); Text(t("تقدر تغير وحدة تمرين واحد من قائمة خياراته.", "You can change the unit of a single exercise from its menu.")).ui(13, .r, C.dim) } } }
struct WarmupPage: View {
    @State private var st = Store.shared
    var body: some View { Page(t("حاسبة الإحماء", "Warm-up Calculator")) {
        Box { Switch(t("تفعيل", "Enabled"), $st.settings.warmupCalc, last: true) }; Head(t("طريقة الإحماء", "Warmup Method"))
        Card(i: 1) { ForEach(Array(st.settings.warmupSets.enumerated()), id: \.offset) { i, x in HStack(spacing: 10) { Text(verbatim: "\(i + 1)").num(19, C.dim).frame(width: 24); Chip("\(x.pct)%") { edit(i, true) }; Text(verbatim: "×").ui(16, .m, C.dim); Chip(cnt(x.reps, .rep)) { edit(i, false) }; Spacer(); IconBtn(n: "minus.circle", label: t("حذف", "Remove"), c: C.dim) { if st.settings.warmupSets.count > 1 { withAnimation(.pop) { _ = st.settings.warmupSets.remove(at: i) } } } } }; Btn(t("أضف مجموعة", "Add Set"), "plus", .soft, small: true) { withAnimation(.pop) { st.settings.warmupSets.append(WarmStep(pct: 85, reps: 2)) } } }
        Head(t("تقريب الصفائح (كغ)", "Plate rounding (kg)")); Flow { ForEach([0.5, 1, 2.5, 5, 10], id: \.self) { n in Chip(trim(n), st.settings.plateRound == n) { st.settings.plateRound = n } } }; Head(t("تقريب الدمبل (كغ)", "Dumbbell rounding (kg)")); Flow { ForEach([0.5, 1, 2, 2.5, 5], id: \.self) { n in Chip(trim(n), st.settings.dbRound == n) { st.settings.dbRound = n } } }
    } }
    private func edit(_ i: Int, _ pct: Bool) { Task { let x = st.settings.warmupSets[i]; if let v = await Ask.number(pct ? t("النسبة %", "Percent") : t("التكرارات", "Reps"), Double(pct ? x.pct : x.reps)), v >= 1, v <= 100, st.settings.warmupSets.indices.contains(i) { if pct { st.settings.warmupSets[i].pct = Int(v) } else { st.settings.warmupSets[i].reps = Int(v) } } } }
}
struct LoggingPage: View {
    @State private var st = Store.shared; @Environment(Router.self) private var go; @State private var rest = false
    private func vol(_ v: Vol) -> String { switch v { case .high: return t("عالي", "High"); case .normal: return t("عادي", "Normal"); case .low: return t("منخفض", "Low"); case .off: return t("مطفأ", "Off") } }
    private var sounds: [(String, String)] { [("bell", t("جرس", "Bell")), ("beep", t("صفارة رقمية", "Beep")), ("chime", t("نغمة", "Chime")), ("gong", t("قونق", "Gong")), ("whistle", t("صافرة", "Whistle"))] }
    private func level(_ ti: String, _ v: Binding<Vol>, _ snd: String, last: Bool = false) -> some View { MenuItem(t: ti, sub: vol(v.wrappedValue), last: last) { ForEach(Vol.allCases, id: \.self) { x in Pick(t: vol(x), on: v.wrappedValue == x) { v.wrappedValue = x; Sound.play(snd, x) } } } }
    var body: some View { let s = st.settings; Page(t("إعدادات التمرين", "Workout settings")) {
        Head(t("الأصوات", "Sounds")); Box(i: 0) { MenuItem(t: t("صوت المؤقت", "Timer Sound"), sub: sounds.first { $0.0 == s.timerSound }?.1 ?? "") { ForEach(sounds, id: \.0) { x in Pick(t: x.1, on: s.timerSound == x.0) { st.settings.timerSound = x.0; Sound.play(x.0, .normal) } } }; level(t("مستوى المؤقت", "Timer Volume"), $st.settings.timerVol, s.timerSound); level(t("صوت إنهاء المجموعة", "Check Set"), $st.settings.checkVol, "check"); level(t("صوت الرقم القياسي", "Live Personal Record Volume"), $st.settings.prVol, "pr", last: true) }
        Head(t("التسجيل", "Logging")); Box(i: 1) {
            Item(t("مؤقت الراحة الافتراضي", "Default Rest Timer"), sub: restText(s.defaultRest)) { rest = true }; MenuItem(t: t("أول يوم بالأسبوع", "First Day of the Week"), sub: dayName(s.firstDay)) { FirstDay() }
            MenuItem(t: t("قيم التمرين السابق", "Previous Workout Values"), sub: s.prev == .any ? t("من أي تمرين", "Any workout") : t("من نفس الروتين", "Same routine")) { Pick(t: t("من أي تمرين", "Any workout"), sub: t("آخر مرة سويت التمرين", "The last time you did the exercise"), on: s.prev == .any) { st.settings.prev = .any }; Pick(t: t("من نفس الروتين", "Same routine"), sub: t("آخر مرة ضمن نفس الروتين", "The last time within this routine"), on: s.prev == .routine) { st.settings.prev = .routine } }
            Item(t("حاسبة الإحماء", "Warm-up Calculator"), sub: s.warmupCalc ? s.warmupSets.map { "\($0.pct)%" }.joined(separator: isAr ? "، " : ", ") : t("مطفأة", "Off")) { go.go(.warmup) }
            Switch(t("احسب مجموعات الإحماء", "Warm-up Sets"), sub: t("ضمن الحجم والمجموعات والأرقام القياسية", "Count them in sets, volume and records"), $st.settings.countWarmups); Switch(t("الشاشة شغّالة أثناء التمرين", "Keep Awake During Workout"), $st.settings.keepAwake); Switch(t("حاسبة الصفائح", "Plate Calculator"), sub: t("تطلع فوق الكيبورد لتمارين البار", "Shows above the keyboard for barbell exercises"), $st.settings.plateCalc)
            Group { Switch(t("تتبع RPE", "RPE Tracking"), sub: t("سجّل جهدك لكل مجموعة", "Log effort for each set"), $st.settings.rpe); Switch(t("التنقل الذكي بالسوبرست", "Smart Superset Scrolling"), $st.settings.smartSS); Switch(t("مؤقت داخل المجموعة", "Inline Timer"), sub: t("ساعة إيقاف لتمارين الوقت", "Stopwatch for timed exercises"), $st.settings.inlineTimer); Switch(t("تنبيه الرقم القياسي", "Live Personal Record Notification"), $st.settings.livePR); Switch(t("إشعار انتهاء الراحة", "Rest Timer notification"), sub: t("لما يكون التطبيق بالخلفية", "When the app is in the background"), $st.settings.notifyRest); Switch(t("التمارين الجديدة عامة", "New workouts are public"), sub: t("العامة يقدر Claude يقرأها إذا ربطته", "Claude can read public workouts once connected"), $st.settings.publicDefault, last: true) }
        }
    }.sheet(isPresented: $rest) { RestPick(v: s.defaultRest, title: t("للتمارين الجديدة اللي ما غيّرت مؤقتها", "For exercises whose timer you never changed")) { st.settings.defaultRest = $0 } } }
}
struct DataPage: View {
    private let st = Store.shared; @State private var open = false; @State private var unit = WUnit.kg; @State private var busy = false
    var body: some View { Page(t("تصدير واستيراد", "Export & Import")) {
        Head(t("استيراد", "Import")); Box(i: 0) { Item(t("ملف Hevy", "Hevy CSV"), icon: "square.and.arrow.down", sub: t("من إعدادات Hevy: Export & Import Data", "In Hevy settings: Export & Import Data")) { unit = .kg; open = true }; MenuItem(icon: "square.and.arrow.down", t: t("ملف Strong", "Strong CSV"), sub: t("اختر وحدة الأوزان في الملف", "Pick the unit the file uses"), last: true) { Button(t("كيلو", "kg")) { unit = .kg; open = true }; Button(t("رطل", "lbs")) { unit = .lb; open = true } } }; if busy { ProgressView().frame(maxWidth: .infinity) }
        Head(t("تصدير", "Export")); Box(i: 1) { Item(t("تصدير التمارين", "Export Workouts"), icon: "square.and.arrow.up", sub: "CSV") { Ask.shareFile("hadeed-workouts-\(dayKey(Date())).csv", exportWorkouts(st.sorted) { st.ex($0)?.name ?? $0 }) }; Item(t("تصدير القياسات", "Export Measurements"), icon: "square.and.arrow.up", sub: t("CSV، بالكيلو والسنتيمتر", "CSV, in kg and cm"), last: true) { Ask.shareFile("hadeed-measures-\(dayKey(Date())).csv", exportMeasures(st.measureList)) } }
        Text(t("الصور ما تدخل في التصدير.", "Photos are not included.")).ui(13, .r, C.dim)
    }.fileImporter(isPresented: $open, allowedContentTypes: [.commaSeparatedText, .plainText, .text]) { r in if case .success(let u) = r { Task { await load(u) } } } }
    private func load(_ u: URL) async {
        busy = true; defer { busy = false }; let ok = u.startAccessingSecurityScopedResource(); let x = (try? Data(contentsOf: u)).map { String(decoding: $0, as: UTF8.self) }; if ok { u.stopAccessingSecurityScopedResource() }; let all = Array(st.custom.values) + Library.all, un = unit
        guard let x, let r = await Task.detached(operation: { try? importCSV(x, all, strongUnit: un) }).value else { return Toast.show(t("ما قدرنا نقرأ الملف. لازم يكون CSV من Hevy أو Strong بالإنجليزي.", "Could not read this file. It must be an English CSV export from Hevy or Strong."), .bad) }
        func key(_ w: Workout) -> String { "\(Int(w.start / 6e4))|\(w.title)" }; let have = Set(st.workouts.values.map(key)), n = r.workouts.filter { !have.contains(key($0)) }, dup = r.workouts.count - n.count
        if n.isEmpty { return Toast.show(dup > 0 ? t("كل التمارين موجودة من قبل", "All of these workouts are already here") : t("ما في تمارين بالملف", "No workouts in this file"), .bad) }
        let msg = [r.created.isEmpty ? "" : t("تمارين غير معروفة تنضاف لتمارينك الخاصة: \(r.created.count).", "\(r.created.count) unknown exercises become custom exercises."), dup == 0 ? "" : t("تمارين مكررة نتجاوزها: \(dup).", "\(dup) duplicates will be skipped.")].filter { !$0.isEmpty }.joined(separator: " ")
        guard await Ask.confirm(t("استيراد \(cnt(n.count, .workout))؟", "Import \(cnt(n.count, .workout))?"), msg, t("استيراد", "Import")) else { return }; let used = Set(n.flatMap { $0.exs.map(\.exId) }); r.created.filter { used.contains($0.id) }.forEach { st.put($0) }; n.forEach { st.put($0) }; Buzz.ok(); Toast.show(t("انضاف \(cnt(n.count, .workout))", "\(cnt(n.count, .workout)) added"))
    }
}
struct ClaudePage: View {
    private let st = Store.shared, y = Syncer.shared; @State private var u = ""; @State private var key = ""; @State private var busy = false; @State private var err: SyncErr?
    private func node(_ i: String, _ l: String, _ on: Bool) -> some View { VStack(spacing: 6) { Image(systemName: i).font(.system(size: 22, weight: .semibold)).foregroundStyle(on ? C.on : C.dim).frame(width: 58, height: 58).background(on ? C.accent : C.raised, in: Circle()); Text(l).ui(12, .m) }.frame(width: 76) }
    private func wire(_ on: Bool) -> some View { Capsule().fill(on ? C.accent : C.ring).frame(height: 5).padding(.top, 27) }
    var body: some View { let on = y.url != nil && y.err == nil, pub = st.workouts.values.filter { $0.isPrivate != true }.count, pv = st.workouts.count - pub
        Page(t("كونيكتر Claude", "Claude connector")) {
            Card(i: 0) { HStack(alignment: .top, spacing: 0) { node("iphone", t("جهازك", "Your phone"), true); wire(on); node("server.rack", t("سيرفرك", "Your server"), on); wire(on); node("sparkles", "Claude", on) }.animation(.soft, value: on)
                Text(y.url == nil ? t("تمارينك تروح لسيرفرك الخاص، وClaude يقرأها منه. ما يمر على أي طرف ثاني.", "Your workouts go to your own server and Claude reads them from there. Nobody else is in between.") : y.err.map(y.text) ?? (y.last.map { "\(t("آخر مزامنة", "Last sync")): \(ago($0))" } ?? y.headline)).ui(15, .r, y.err == nil ? C.text : C.red).multilineTextAlignment(.center).frame(maxWidth: .infinity) }
            if let url = y.url {
                Btn(y.busy ? t("جاري المزامنة…", "Syncing…") : t("زامن الآن", "Sync now"), "arrow.triangle.2.circlepath", busy: y.busy) { Task { if await y.sync() { Toast.show(y.pulled > 0 ? t("وصل \(cnt(y.pulled, .update)) من السيرفر", "\(cnt(y.pulled, .update)) received") : t("كل شي محدّث", "Everything is up to date")) } } }.disabled(y.busy || !y.online)
                Head(t("أضفه في Claude", "Add it to Claude")); Card(i: 1) { Text(t("في Claude افتح الإعدادات ثم Connectors، واضغط Add custom connector، والصق هذا الرابط. بيطلب منك نفس المفتاح مرة وحدة.", "In Claude open Settings, then Connectors, tap Add custom connector and paste this address. It asks for the same key once.")).ui(15); Button { UIPasteboard.general.string = url + "/mcp"; Buzz.ok(); Toast.show(t("تم النسخ", "Copied")) } label: { HStack { Text(url + "/mcp").ui(14, .m).lineLimit(1).truncationMode(.middle); Spacer(); Image(systemName: "doc.on.doc").foregroundStyle(C.accentText) }.environment(\.layoutDirection, .leftToRight).padding(14).well() }.buttonStyle(Press()) }
            } else {
                Label_(t("رابط السيرفر", "Server address")); Field("hadeed.xxxx.workers.dev", $u, keys: .URL).textInputAutocapitalization(.never).autocorrectionDisabled().environment(\.layoutDirection, .leftToRight)
                Label_(t("المفتاح", "Key")); HStack { SecureField(t("المفتاح", "Key"), text: $key).ui(16).textInputAutocapitalization(.never).autocorrectionDisabled().padding(.horizontal, 16).frame(height: 52).background(C.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(C.line)).environment(\.layoutDirection, .leftToRight); Btn(t("لصق", "Paste"), nil, .soft, small: true, wide: false) { key = UIPasteboard.general.string ?? "" } }
                if let err { HStack { Image(systemName: "exclamationmark.circle.fill"); Text(y.text(err)).font(.ui(14, .m)) }.foregroundStyle(C.red).transition(.opacity) }
                Btn(busy ? t("جاري الربط…", "Connecting…") : t("اربط", "Connect"), "link", busy: busy) { Task { hideKeys(); busy = true; let e = await y.link(u, key); withAnimation(.soft) { err = e; busy = false }; if e == nil { key = ""; Buzz.ok(); Toast.show(t("تم الربط", "Connected")) } else { Buzz.bad() } } }.disabled(busy || u.isEmpty || key.isEmpty)
            }
            Head(t("وش يقدر يشوف", "What Claude can see")); Box(i: 2) { Item(t("التمارين", "Workouts"), icon: "dumbbell", right: { Text(verbatim: "\(pub)").num(19) }); Item(t("الروتينات (يقدر يضيف ويعدل)", "Routines (can add and edit)"), icon: "list.clipboard", right: { Text(verbatim: "\(st.routines.count)").num(19) }); Item(t("أرقام قياسات الجسم", "Body measurement numbers"), icon: "ruler"); Item(t("ما تطلع من الجهاز", "Never leaves this phone"), icon: "lock", sub: t("الصور والفيديو، والتمارين الخاصة (\(pv))", "Photos, videos and private workouts (\(pv))"), last: true) }
            if y.url != nil { Box(i: 3) { Item(t("فصل السيرفر", "Disconnect"), icon: "link.badge.plus", sub: t("النسخة اللي على السيرفر تبقى", "The copy on the server stays")) { Task { if await Ask.confirm(t("فصل السيرفر؟", "Disconnect?"), t("بياناتك على الجهاز ما تتأثر.", "Data on this phone is not affected."), t("فصل", "Disconnect")) { withAnimation(.soft) { y.unlink() } } } }
                Item(t("حذف النسخة من السيرفر", "Delete the server copy"), icon: "trash", danger: true, last: true) { Task { if await Ask.confirm(t("حذف بيانات السيرفر؟", "Delete server data?"), t("Claude ما يقدر يقرأ شي بعدها. بيانات الجهاز تبقى.", "Claude will not be able to read anything after this. Data on the phone stays."), t("حذف", "Delete"), danger: true) { let ok = await y.eraseServer(); Toast.show(ok ? t("انحذفت", "Deleted") : t("ما قدرنا نحذفها، جرّب مرة ثانية", "Could not delete it, try again"), ok ? .ok : .bad) } } } } }
        }
    }
}
