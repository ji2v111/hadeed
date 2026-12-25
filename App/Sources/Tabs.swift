import SwiftUI

/// The routine to do next: the one waiting longest, trainer program first.
extension Store { var nextRoutine: Routine? { let l = routineList, tr = l.filter { $0.trainer == true }, p = tr.isEmpty ? l : tr; var last: [String: Double] = [:]; for w in sorted { if let r = w.routineId, last[r] == nil { last[r] = w.start } }; return p.min { (last[$0.id] ?? 0, Double($0.idx)) < (last[$1.id] ?? 0, Double($1.idx)) } } }

struct Home: View {
    private let st = Store.shared; @Environment(Router.self) private var go; @State private var n = 10
    var body: some View {
        let ws = st.sorted, s = st.settings, w0 = weekStart(Date(), s.firstDay), wk = ws.filter { $0.start >= w0.ms }, h = cal.component(.hour, from: Date()), hi = h < 12 ? t("صباح الخير", "Good morning") : t("مساء الخير", "Good evening"), streak = streakWeeks(ws, s.firstDay)
        Tab_(s.name.isEmpty ? hi : "\(hi) \(s.name.split(separator: " ")[0])", left: { Text(t("حديد", "Hadeed")).ui(20, .b, C.accentText).padding(.horizontal, 8) }, right: { IconBtn(n: "magnifyingglass", label: t("ابحث عن تمرين", "Search exercises")) { go.go(.exercises) } }) {
            Hero(r: st.active == nil ? st.nextRoutine : nil)
            Card(i: 1) {
                HStack(alignment: .center, spacing: 12) {
                    Button { go.go(.calendar) } label: { VStack(alignment: .leading, spacing: 0) { HStack(spacing: 8) { Count(to: Double(streak), size: 54, c: C.accentText); Image(systemName: "flame.fill").font(.system(size: 32)).foregroundStyle(C.accent) }; Text(streakWord(streak)).ui(16, .s); Text(wk.isEmpty ? t("ما بدأت هذا الأسبوع", "No workouts this week yet") : t("\(cnt(wk.count, .workout)) هذا الأسبوع، \(volText(wk.reduce(0) { $0 + st.total($1).vol }))", "\(cnt(wk.count, .workout)) this week, \(volText(wk.reduce(0) { $0 + st.total($1).vol }))")).ui(13, .r, C.dim) }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) }.buttonStyle(Press(scale: 0.97))
                    Button { go.go(.stats) } label: { BodyMap(m: muscleSets(wk.map(\.exs), st.exMap)).frame(width: 132) }.buttonStyle(Press()).accessibilityLabel(t("الإحصائيات", "Statistics"))
                }
                DayDots(days: (0..<7).map { addDays(w0, $0) }, has: Set(wk.map { dayKey($0.date) }))
            }
            Head(t("آخر التمارين", "Recent workouts"))
            if ws.isEmpty { Text(t("كل تمرين تحفظه يطلع هنا.", "Every workout you save shows up here.")).ui(15, .r, C.dim) }
            ForEach(Array(ws.prefix(n).enumerated()), id: \.element.id) { i, w in WCard(w: w, i: i + 2) }
            if ws.count > n { Btn(t("عرض المزيد", "Show more"), nil, .soft) { withAnimation(.soft) { n += 10 } } }
        }
    }
}
/// The person performing the first exercise of your next workout; the way in to training from the first screen.
private struct Hero: View {
    var r: Routine?; private let st = Store.shared; @State private var k = 0; @Environment(Router.self) private var go
    var body: some View {
        let a = st.active, exs = (a?.exs ?? r?.exs ?? []).compactMap { st.ex($0.exId) }, ex = exs.isEmpty ? Library.byName["Deadlift (Barbell)"] : exs[k % exs.count]
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                Stage(ex: ex, height: 270).id(ex?.id).transition(.asymmetric(insertion: .scale(scale: 0.9).combined(with: .opacity), removal: .opacity))
                if exs.count > 1 { HStack(spacing: 5) { ForEach(exs.indices, id: \.self) { i in Capsule().fill(i == k % exs.count ? C.accent : C.ring).frame(width: i == k % exs.count ? 20 : 7, height: 7) } }.frame(maxWidth: .infinity) }
            }.contentShape(Rectangle()).onTapGesture { Buzz.pick(); withAnimation(.soft) { k += 1 } }.accessibilityAddTraits(.isButton).accessibilityLabel(exName(ex))
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) { Text(a != nil ? t("شغّال الآن", "In progress") : r == nil ? t("جاهز تتمرن؟", "Ready to train?") : t("التمرين الجاي", "Next workout")).ui(13, .m, C.dim); Text(a?.title ?? r?.title ?? t("ابدأ أول تمرين", "Start your first workout")).ui(27, .b).lineLimit(1).minimumScaleFactor(0.7); if !exs.isEmpty { Text(exName(ex)).ui(14, .r, C.dim).lineLimit(1).contentTransition(.opacity) } }
                HStack { if let r { Btn(t("ابدأ", "Start"), "play.fill") { Go.routine(r) }; Btn("", "list.bullet", .soft, wide: false) { go.go(.routine(r.id)) }.accessibilityLabel(t("تفاصيل الروتين", "Routine details")) } else { Btn(st.active == nil ? t("ابدأ تمرين فارغ", "Start Empty Workout") : t("كمّل التمرين", "Resume workout"), st.active == nil ? "plus" : "play.fill") { if st.active == nil { Go.empty() } else { Nav.shared.openLive() } } } }
            }
        }.padding(18).cardBack(30).appear(0).task(id: r?.id) { guard exs.count > 1, !Demo.freeze else { return }; while !Task.isCancelled { try? await Task.sleep(for: .seconds(6)); if Task.isCancelled { return }; withAnimation(.soft) { k += 1 } } }
    }
}

struct WorkoutTab: View {
    private let st = Store.shared; @Environment(Router.self) private var go
    var body: some View {
        let wk = st.sorted.filter { $0.start >= weekStart(Date(), st.settings.firstDay).ms }.count, plates = Array([25, 20, 15, 10, 5, 2.5, 1.25].prefix(wk)), fs = st.folderList, ids = Set(fs.map(\.id)), rs = st.routineList, free = rs.filter { $0.folderId == nil || !ids.contains($0.folderId!) }
        Tab_(t("التمرين", "Workout"), left: { Menu { Pick(t: t("التمرين", "Workout"), on: true) {}; Act(t("المدرب", "Trainer"), "figure.strengthtraining.traditional", sub: t("برنامج مبني على هدفك", "A program built around your goal")) { go.go(.trainer) } } label: { HStack(spacing: 4) { Text(t("المدرب", "Trainer")).font(.ui(16, .s)); Image(systemName: "chevron.down").font(.system(size: 11, weight: .black)) }.foregroundStyle(C.accentText).padding(.horizontal, 8).frame(height: 44) }.accessibilityLabel(t("بدّل إلى المدرب", "Switch to Trainer")) }) {
            Card(i: 0) { Barbell(side: plates, h: 118); Text(wk == 0 ? t("البار فاضي هذا الأسبوع، عبّه", "The bar is empty this week. Load it") : t("\(cnt(wk, .workout)) هذا الأسبوع، كل تمرين يضيف صفيحة", "\(cnt(wk, .workout)) this week. Every workout adds a plate")).ui(13, .r, C.dim).multilineTextAlignment(.center).frame(maxWidth: .infinity); Btn(t("ابدأ تمرين فارغ", "Start Empty Workout"), "plus") { Go.empty() } }
            Head(t("الروتينات", "Routines")) { IconBtn(n: "square.and.arrow.down", label: t("أضف روتين من كود", "Add routine from code"), c: C.accentText) { Task { await paste() } }; IconBtn(n: "folder.badge.plus", label: t("مجلد جديد", "New folder"), c: C.accentText) { Task { if let v = await Ask.text(t("مجلد جديد", "New folder"), placeholder: t("اسم المجلد", "Folder name")), !v.isEmpty { withAnimation(.soft) { st.put(Folder(title: v, idx: (fs.map(\.idx).max() ?? -1) + 1)) } } } } }
            HStack(spacing: 12) { tile(t("روتين جديد", "New Routine"), "square.and.pencil", 1) { Draft.routine(Routine(title: "", idx: st.nextIdx, exs: []), new: true, go) }; tile(t("استكشف", "Explore"), "safari", 2) { go.go(.explore) } }
            ForEach(fs) { f in Group_(f: f, rs: rs.filter { $0.folderId == f.id }) }; if !free.isEmpty || rs.isEmpty { Group_(f: nil, rs: free) }
        }
    }
    private func tile(_ s: String, _ i: String, _ k: Int, _ f: @escaping () -> Void) -> some View { Button(action: f) { VStack(spacing: 8) { Image(systemName: i).font(.system(size: 24, weight: .semibold)).foregroundStyle(C.accentText); Text(s).ui(15, .s) }.frame(maxWidth: .infinity, minHeight: 92).cardBack() }.buttonStyle(Press()).appear(k) }
    private func paste() async {
        let clip = UIPasteboard.general.hasStrings ? UIPasteboard.general.string ?? "" : "", found = clip.range(of: #"HADEED1:\S+"#, options: .regularExpression).map { String(clip[$0]) } ?? ""
        guard let v = await Ask.text(t("الصق كود الروتين", "Paste a routine code"), found, ok: t("إضافة", "Add")), !v.isEmpty else { return }
        do { let c = try parseRoutineCode(v); for e in c.custom where st.ex(e.id) == nil { st.put(e) }; let base = st.nextIdx; var fid: String?; if let ti = c.title { let f = Folder(title: ti, idx: st.folders.count); st.put(f); fid = f.id }; for (i, r) in c.routines.enumerated() { var r = r; r.idx = base + i; r.folderId = fid; st.put(r) }; Toast.show(t("انضاف \(cnt(c.routines.count, .routine))", "\(cnt(c.routines.count, .routine)) added")) } catch { Toast.show(t("الكود غير صحيح", "That code is not valid"), .bad) }
    }
}
@MainActor private func send(_ rs: [Routine], _ title: String? = nil) { Ask.share([routineCode(rs, title: title, custom: Store.shared.custom)]) }
struct RoutineMenu: View { var r: Routine; var after: () -> Void = {}; private let st = Store.shared; @Environment(Router.self) private var go
    var body: some View {
        Act(t("مشاركة الروتين", "Share Routine"), "square.and.arrow.up") { send([r]) }; Act(t("تكرار الروتين", "Duplicate Routine"), "plus.square.on.square") { var c = r; c.id = uid(); c.idx = st.nextIdx; c.title += t(" (نسخة)", " (copy)"); c.exs = cloneExs(r.exs); withAnimation(.soft) { st.put(c) }; Toast.show(t("تم النسخ", "Duplicated")) }; Act(t("تعديل الروتين", "Edit Routine"), "pencil") { Draft.routine(r, go) }
        Menu { Pick(t: t("روتيناتي", "My Routines"), on: r.folderId == nil) { move(nil) }; ForEach(st.folderList) { f in Pick(t: f.title, on: r.folderId == f.id) { move(f.id) } } } label: { Label(t("نقل إلى مجلد", "Move to folder"), systemImage: "folder") }; Divider()
        Act(t("حذف الروتين", "Delete Routine"), "trash", danger: true) { Task { if await Ask.confirm(t("حذف الروتين؟", "Delete routine?"), t("سجل تمارينك يبقى.", "Your workout history stays."), t("حذف", "Delete"), danger: true) { after(); withAnimation(.soft) { st.del(.routines, r.id) } } } }
    }
    private func move(_ f: String?) { var x = r; x.folderId = f; withAnimation(.soft) { st.put(x) } }
}
private struct Group_: View {
    var f: Folder?; var rs: [Routine]; private let st = Store.shared; @Environment(Router.self) private var go; @State private var own = false; @State private var order = false
    var body: some View { let closed = f?.closed ?? own
        VStack(alignment: .leading, spacing: 10) {
            HStack { Button { withAnimation(.soft) { if var x = f { x.closed = !closed; st.put(x) } else { own.toggle() } } } label: { HStack(spacing: 8) { Image(systemName: "chevron.down").font(.system(size: 12, weight: .black)).rotationEffect(.degrees(closed ? (isAr ? 90 : -90) : 0)); Text(verbatim: "\(f?.title ?? t("روتيناتي", "My Routines")) (\(rs.count))").font(.ui(16, .s)) }.foregroundStyle(C.dim).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain)
                More(t("خيارات المجلد", "Folder options")) { Act(t("ترتيب الروتينات", "Reorder routines"), "arrow.up.arrow.down") { order = true }; Act(t("أضف روتين هنا", "Add routine here"), "plus") { Draft.routine(Routine(title: "", folderId: f?.id, idx: st.nextIdx, exs: []), new: true, go) }
                    if let f { Act(t("إعادة تسمية", "Rename folder"), "pencil") { Task { if let v = await Ask.text(t("اسم المجلد", "Folder name"), f.title), !v.isEmpty { var x = f; x.title = v; st.put(x) } } }; if !rs.isEmpty { Act(t("مشاركة المجلد", "Share folder"), "square.and.arrow.up") { send(rs, f.title) } }; Divider(); Act(t("حذف المجلد", "Delete folder"), "trash", danger: true) { Task { if await Ask.confirm(t("حذف المجلد؟", "Delete folder?"), t("الروتينات اللي داخله تنتقل إلى \"روتيناتي\".", "Its routines move to \"My Routines\"."), t("حذف المجلد", "Delete folder"), danger: true) { withAnimation(.soft) { for r in rs { var x = r; x.folderId = nil; st.put(x) }; st.del(.folders, f.id) } } } } } } }
            if !closed { if rs.isEmpty { if f == nil { Empty("list.clipboard", t("ما عندك روتينات", "No routines yet"), t("أنشئ واحد أو خذ برنامج جاهز من استكشف.", "Create one or take a program from Explore.")) } else { Text(t("المجلد فاضي.", "This folder is empty.")).ui(14, .r, C.dim) } }; ForEach(Array(rs.enumerated()), id: \.element.id) { i, r in RCard(r: r, i: i + 3) } }
        }.sheet(isPresented: $order) { Reorder(title: t("ترتيب الروتينات", "Reorder routines"), l: rs, name: { $0.title }) { l in let ix = rs.map(\.idx).sorted(); withAnimation(.soft) { for (i, r) in l.enumerated() { var x = r; x.idx = ix[i]; st.put(x) } } } }
    }
}
private struct RCard: View { var r: Routine; var i: Int; private let st = Store.shared; @Environment(Router.self) private var go
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Button { go.go(.routine(r.id)) } label: { VStack(alignment: .leading, spacing: 0) { Text(r.title).ui(20, .b).lineLimit(1); Text(cnt(r.exs.count, .ex)).ui(13, .r, C.dim) }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(Press(scale: 0.98)); More(t("خيارات الروتين", "Routine options")) { RoutineMenu(r: r) } }
            Button { go.go(.routine(r.id)) } label: { HStack(spacing: -10) { ForEach(Array(r.exs.prefix(6).enumerated()), id: \.offset) { k, e in Thumb(ex: st.ex(e.exId), size: 58).overlay(RoundedRectangle(cornerRadius: 17.4, style: .continuous).strokeBorder(C.card, lineWidth: 2)).zIndex(Double(-k)) }; if r.exs.count > 6 { Text(verbatim: "+\(r.exs.count - 6)").num(17, C.dim).padding(.leading, 18) }; Spacer(minLength: 0) } }.buttonStyle(Press(scale: 0.98)).accessibilityHidden(true)
            Text(r.exs.map { exName(st.ex($0.exId)) }.joined(separator: isAr ? "، " : ", ")).ui(13, .r, C.dim).lineLimit(2)
            Btn(t("ابدأ الروتين", "Start Routine"), "play.fill", .soft, small: true) { Go.routine(r) }
        }.padding(16).cardBack().appear(i).settles()
    }
}

struct Profile: View {
    private let st = Store.shared; @Environment(Router.self) private var go; @State private var me = 0; @State private var wks = 12; @State private var n = 5
    private func bars() -> [Pt] { let f = st.settings.firstDay, w0 = weekStart(Date(), f); var v = [Double](repeating: 0, count: wks); let ix = Dictionary(uniqueKeysWithValues: (0..<wks).map { (dayKey(addDays(w0, -7 * (wks - 1 - $0))), $0) }); for w in st.sorted { guard let i = ix[dayKey(weekStart(w.date, f))] else { continue }; let x = st.total(w); v[i] += me == 0 ? w.dur : me == 1 ? st.settings.weightUnit.from(x.vol) : Double(x.reps) }; return v.enumerated().map { i, y in let d = addDays(w0, -7 * (wks - 1 - i)), l = "\(dayOf(d))/\(monthOf(d))"; return Pt(id: i, label: l, v: y, tip: t("أسبوع \(l)", "week of \(l)")) } }
    var body: some View {
        let s = st.settings, ws = st.sorted
        Tab_(t("حسابي", "Profile"), right: { IconBtn(n: "gearshape", label: t("الإعدادات", "Settings")) { go.go(.settings) } }) {
            Button { go.go(.me) } label: { HStack(spacing: 14) { Avatar(size: 76); VStack(alignment: .leading, spacing: 0) { Text(s.name.isEmpty ? t("أضف اسمك", "Add your name") : s.name).ui(23, .b).lineLimit(1); if !s.bio.isEmpty { Text(s.bio).ui(13, .r, C.dim).lineLimit(2) }; Text(cnt(ws.count, .workout)).ui(14, .m, C.accentText) }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading); Image(systemName: "pencil").font(.system(size: 15, weight: .bold)).foregroundStyle(C.dim).frame(width: 40, height: 40).background(C.raised, in: Circle()) }.contentShape(Rectangle()) }.buttonStyle(Press(scale: 0.98)).appear(0)
            Card(i: 1) { HStack { Text(t("نشاطك", "Your activity")).ui(18, .b); Spacer(); Menu { Pick(t: t("آخر 3 شهور", "Last 3 months"), on: wks == 12) { wks = 12 }; Pick(t: t("آخر سنة", "Last year"), on: wks == 52) { wks = 52 } } label: { HStack(spacing: 4) { Text(wks == 12 ? t("3 شهور", "3 months") : t("سنة", "Year")).font(.ui(14, .s)); Image(systemName: "chevron.down").font(.system(size: 10, weight: .black)) }.foregroundStyle(C.accentText).frame(minHeight: 34) } }
                Bars(d: bars(), fmt: { me == 0 ? human($0) : me == 1 ? "\(nf($0.rounded())) \(s.weightUnit.label)" : nf($0) }, tick: { me == 0 ? "\(trim(rnd($0 / 3600, 1)))\(t("س", "h"))" : short($0) }).id("\(me)\(wks)"); Seg($me, [(0, t("المدة", "Duration")), (1, t("الحجم", "Volume")), (2, t("التكرارات", "Reps"))]) }
            Head(t("لوحة المعلومات", "Dashboard"))
            HStack(spacing: 12) { tile("chart.line.uptrend.xyaxis", t("الإحصائيات", "Statistics"), .stats, 2); tile("dumbbell", t("التمارين", "Exercises"), .exercises, 3) }; HStack(spacing: 12) { tile("ruler", t("القياسات", "Measures"), .measures, 4); tile("calendar", t("التقويم", "Calendar"), .calendar, 5) }
            Head(t("التمارين", "Workouts")); if ws.isEmpty { Empty("clock.arrow.circlepath", t("ما في تمارين بعد", "No workouts yet")) }
            ForEach(ws.prefix(n)) { WCard(w: $0) }; if ws.count > n { Btn(t("عرض المزيد", "Show more"), nil, .soft) { withAnimation(.soft) { n += 10 } } }
        }
    }
    private func tile(_ i: String, _ s: String, _ r: Route, _ k: Int) -> some View { Button { go.go(r) } label: { HStack(spacing: 10) { Image(systemName: i).font(.system(size: 17, weight: .semibold)).foregroundStyle(C.accentText).frame(width: 38, height: 38).background(C.soft, in: RoundedRectangle(cornerRadius: 12, style: .continuous)); Text(s).ui(15, .s).lineLimit(1).minimumScaleFactor(0.8); Spacer(minLength: 0) }.padding(12).cardBack(20) }.buttonStyle(Press()).appear(k) }
}
struct Avatar: View { var size: CGFloat; private let st = Store.shared; var body: some View { ZStack { Circle().fill(C.raised); if let a = st.settings.avatar, let i = MediaStore.image(a, 400) { Image(uiImage: i).resizable().scaledToFill() } else { Image(systemName: "person.fill").font(.system(size: size * 0.45)).foregroundStyle(C.dim) } }.frame(width: size, height: size).clipShape(Circle()).overlay(Circle().strokeBorder(C.accent, lineWidth: 3)) } }
