import SwiftUI

struct CalendarPage: View {
    private let st = Store.shared; @Environment(Router.self) private var go; @State private var v = 0; @State private var n = 4; @State private var day: Day?
    private struct Day: Identifiable { var d: Date; var id: String { dayKey(d) } }
    var body: some View {
        let ws = st.sorted, s = st.settings, streak = streakWeeks(ws, s.firstDay), rd = restDays(ws) ?? 0, now = Date(), first = ws.last?.date ?? now, total = (yearOf(now) - yearOf(first)) * 12 + monthOf(now) - monthOf(first) + 1, has = Set(ws.map { dayKey($0.date) })
        Page(t("التقويم", "Calendar")) {
            HStack(spacing: 12) { tile("flame.fill", streak, streakWord(streak), 0); tile("moon.zzz.fill", rd, rd == 1 ? t("يوم راحة", "Rest day") : t("أيام راحة", "Rest days"), 1) }
            Seg($v, [(0, t("شهر", "Month")), (1, t("سنة", "Year")), (2, t("كل السنين", "Multi-year"))])
            if v == 0 { ForEach(0..<min(n, max(1, total)), id: \.self) { i in Card(i: i + 2) { MonthGrid(month: monthStart(now, -i), has: has) { d, on in let l = ws.filter { dayKey($0.date) == dayKey(d) }; if on && l.count == 1 { go.go(.workout(l[0].id)) } else { day = Day(d: d) } } } }; if total > n { Btn(t("شهور أقدم", "Older months"), nil, .soft) { withAnimation(.soft) { n += 6 } } } }
            else { ForEach(Array(stride(from: yearOf(now), through: v == 1 ? yearOf(now) : yearOf(first), by: -1)), id: \.self) { y in Card { HStack { Text(String(y)).num(26, C.text, .heavy); Spacer(); Text(cnt(ws.filter { yearOf($0.date) == y }.count, .workout)).ui(14, .r, C.dim) }; YearGrid(y: y, has: has) } } }
        }.toolbar { ToolbarItemGroup(placement: .primaryAction) { Button { Ask.share([t("\(streak) \(streakWord(streak)) من التمرين", "\(streak) weeks of training in a row")]) } label: { Image(systemName: "square.and.arrow.up") }.accessibilityLabel(t("مشاركة", "Share")); Menu { FirstDay() } label: { Image(systemName: "calendar.badge.clock") }.accessibilityLabel(t("أول يوم بالأسبوع", "First day of the week")) } }
            .sheet(item: $day) { x in let l = ws.filter { dayKey($0.date) == x.id }; SheetBody(dateText(x.d), spacing: 10) { ForEach(l) { w in Item(w.title, icon: "dumbbell", sub: timeText(w.date), last: true) { day = nil; go.go(.workout(w.id)) } }; Btn(t("سجّل تمرين بهذا اليوم", "Log a workout"), "plus") { day = nil; let at = cal.date(bySettingHour: 18, minute: 0, second: 0, of: x.d)!.ms; DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { Go.empty(min(at, nowMs())) } } } }
    }
    private func tile(_ i: String, _ n: Int, _ l: String, _ k: Int) -> some View { HStack(spacing: 12) { Image(systemName: i).font(.system(size: 24)).foregroundStyle(C.accent); VStack(alignment: .leading, spacing: 0) { Count(to: Double(n), size: 32); Text(l).ui(12, .m, C.dim).lineLimit(1).minimumScaleFactor(0.7) }; Spacer(minLength: 0) }.padding(14).cardBack().appear(k) }
}
struct FirstDay: View { var body: some View { ForEach([6, 0, 1], id: \.self) { d in Pick(t: dayName(d), on: Store.shared.settings.firstDay == d) { Store.shared.settings.firstDay = d } } } }
private struct YearGrid: View { var y: Int; var has: Set<String>
    var body: some View { LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) { ForEach(1...12, id: \.self) { m in let a = cal.date(from: DateComponents(year: y, month: m, day: 1))!, n = cal.range(of: .day, in: .month, for: a)!.count; VStack(alignment: .leading, spacing: 4) { Text(monthName(m)).ui(12, .m, C.dim); Canvas { g, z in let w = z.width / 7; for i in 0..<n { let r = CGRect(x: CGFloat(i % 7) * w + 1, y: CGFloat(i / 7) * w + 1, width: w - 2, height: w - 2); g.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(has.contains(dayKey(addDays(a, i))) ? C.accent : C.ring)) } }.aspectRatio(7 / 5, contentMode: .fit) }.accessibilityElement(children: .combine) } } } }

/* ---------- body measurements ---------- */
struct Measures: View {
    private let st = Store.shared; @Environment(Router.self) private var go; @State private var m = MeasureKey.weight; @State private var p = 90; @State private var grid = false; @State private var cmp: Pair?
    private struct Pair: Identifiable { var a: Measure; var b: Measure; var id: String { a.id + b.id } }
    var body: some View {
        let all = st.measureList, l = all.filter { $0[m] != nil }, g = Array(l.filter { fromKey($0.date).ms >= since(p) }.reversed()), ph = all.filter { $0.photo != nil }
        Page(t("القياسات", "Measures")) {
            Head(t("صور التقدّم", "Progress photos")) { if ph.count > 3 { Button(grid ? t("أقل", "Less") : t("عرض الكل", "See All")) { withAnimation(.soft) { grid.toggle() } }.font(.ui(14, .s)).foregroundStyle(C.accentText) } }
            if ph.isEmpty { Button { go.go(.measure(nil)) } label: { HStack(spacing: 14) { Image(systemName: "camera.fill").font(.system(size: 22)).foregroundStyle(C.accentText).frame(width: 52, height: 52).background(C.soft, in: Circle()); Text(t("أضف أول صورة. تبقى على جهازك فقط.", "Add your first photo. It stays on your device.")).ui(15, .m).multilineTextAlignment(.leading); Spacer(minLength: 0) }.padding(16).cardBack() }.buttonStyle(Press()) }
            else if grid { LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) { ForEach(ph) { photo($0, ph) } } } else { ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 10) { ForEach(ph) { photo($0, ph).frame(width: 108) } } }.scrollClipDisabled() }
            Card(i: 1) { if let f = l.first, let v = f[m] { HStack(alignment: .firstTextBaseline, spacing: 6) { Text(trim(m.from(v))).num(44, C.text, .heavy).contentTransition(.numericText()); Text(m.unit).ui(16, .m, C.dim); Spacer(); if g.count > 1 { let d = rnd(m.from(g.last![m]!) - m.from(g[0][m]!), 1); Text(verbatim: "\u{200E}\(d > 0 ? "+" : "")\(trim(d))").num(19, C.accentText) } } }
                if g.isEmpty { Empty("ruler", t("ما في قياس", "No entries"), t("سجّل قياس عشان يطلع الرسم.", "Add an entry to see the chart.")) } else { Lines(labels: g.map { let d = fromKey($0.date); return "\(dayOf(d))/\(monthOf(d))" }, s: [Serie(id: 0, name: m.title, v: g.map { m.from($0[m]!) })], fmt: { "\(trim(rnd($0, 1))) \(m.unit)" }).id("\(m)\(p)") }; Period(v: $p) }
            ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(MeasureKey.allCases, id: \.self) { k in Chip(k.title, k == m) { m = k } } } }.scrollClipDisabled()
            if !l.isEmpty { Card(pad: 0, i: 2) { VStack(spacing: 0) { ForEach(Array(l.prefix(40).enumerated()), id: \.element.id) { i, x in Item(dateText(fromKey(x.date)), last: i == min(l.count, 40) - 1, right: { Text(verbatim: "\(trim(m.from(x[m]!))) \(m.unit)").num(19) }) { go.go(.measure(x.id)) } } }.padding(.horizontal, 16) } }
        } bar: { Btn(t("قياس جديد", "Add measurement"), "plus") { go.go(.measure(nil)) } }.sheet(item: $cmp) { c in Compare(a: c.a, b: c.b) }
    }
    private func photo(_ x: Measure, _ ph: [Measure]) -> some View { Menu {
        if ph.count > 1 { Menu { ForEach(ph.filter { $0.id != x.id }) { y in Button(dateText(fromKey(y.date))) { cmp = x.date < y.date ? Pair(a: x, b: y) : Pair(a: y, b: x) } } } label: { Label(t("قارن بصورة ثانية", "Compare"), systemImage: "rectangle.split.2x1") } }; Act(t("تعديل القياس", "Edit entry"), "pencil") { go.go(.measure(x.id)) }; Divider()
        Act(t("حذف الصورة", "Delete photo"), "trash", danger: true) { Task { if await Ask.confirm(t("حذف الصورة؟", "Delete photo?"), "", t("حذف", "Delete"), danger: true) { var y = x; y.photo = nil; if y.v.isEmpty { st.del(.measures, x.id) } else { st.put(y) } } } }
    } label: { VStack(spacing: 4) { Pic(u: x.photo!).aspectRatio(0.75, contentMode: .fit); Text(dateText(fromKey(x.date))).ui(11, .m, C.dim) } } }
}
private struct Pic: View { var u: String; var body: some View { Color.clear.overlay { if let i = MediaStore.image(u) { Image(uiImage: i).resizable().scaledToFill() } else { C.raised } }.clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)) } }
private struct Compare: View { var a: Measure; var b: Measure; var body: some View { SheetBody(t("مقارنة", "Compare")) { HStack(alignment: .top) { ForEach([a, b]) { x in VStack(spacing: 2) { Pic(u: x.photo!).aspectRatio(0.62, contentMode: .fit); Text(dateText(fromKey(x.date))).ui(14, .m); if let w = x[.weight] { Text(verbatim: "\(trim(MeasureKey.weight.from(w))) \(MeasureKey.weight.unit)").num(20) } } } }; if let x = a[.weight], let y = b[.weight] { let d = rnd(MeasureKey.weight.from(y) - MeasureKey.weight.from(x), 1); Text(verbatim: "\(t("الفرق", "Difference")): \u{200E}\(d > 0 ? "+" : "")\(trim(d)) \(MeasureKey.weight.unit)").ui(17, .s).frame(maxWidth: .infinity) } } } }
struct MeasureEdit: View {
    var id: String?; private let st = Store.shared; @Environment(Router.self) private var go; @State private var d = dayKey(Date()); @State private var v: [MeasureKey: String] = [:]; @State private var ph: String?; @State private var date = false; @State private var ready = false
    private func load(_ m: Measure?) { v = Dictionary(uniqueKeysWithValues: MeasureKey.allCases.compactMap { k in m?[k].map { (k, trim(k.from($0))) } }); ph = m?.photo }
    var body: some View {
        Page(id == nil ? t("قياس جديد", "Log measurements") : t("تعديل القياس", "Edit entry"), large: false) {
            Card(pad: 0) { Item(t("التاريخ", "Date"), icon: "calendar", sub: dateText(fromKey(d)), last: true) { date = true }.padding(.horizontal, 16) }
            PickPhoto(remove: ph == nil ? nil : { ph = nil }, got: { ph = $0.first?.uri }) { ZStack { if let ph { Pic(u: ph).frame(height: 270) } else { VStack(spacing: 6) { Image(systemName: "camera.fill").font(.system(size: 26)).foregroundStyle(C.accentText); Text(t("أضف صورة", "Add Picture")).ui(15, .m, C.dim) }.frame(maxWidth: .infinity).frame(height: 118).cardBack() } } }
            Card(pad: 0) { VStack(spacing: 0) { ForEach(MeasureKey.allCases, id: \.self) { k in HStack { Text(k.title).ui(16, .m); Spacer(); TextField(text: Binding(get: { v[k] ?? "" }, set: { v[k] = $0 })) { Text(verbatim: "-").foregroundStyle(C.dim) }.num(20).multilineTextAlignment(.center).keyboardType(.decimalPad).frame(width: 96, height: 42).well(12).accessibilityLabel(k.title); Text(k.unit).ui(13, .r, C.dim).frame(width: 36, alignment: .leading) }.frame(minHeight: 58); if k != .calfR { Line() } } }.padding(.horizontal, 16) }
            if let id { Btn(t("حذف القياس", "Delete entry"), nil, .danger, small: true) { Task { if await Ask.confirm(t("حذف القياس؟", "Delete entry?"), "", t("حذف", "Delete"), danger: true) { go.back(); st.del(.measures, id) } } } }
        } bar: { Btn(t("حفظ", "Save"), "checkmark", go: save) }.toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button(t("تم", "Done")) { hideKeys() }.font(.ui(16, .s)) } }
            .sheet(isPresented: $date) { DatePick(d: fromKey(d), time: false) { let q = dayKey($0); d = q; if id == nil { load(st.measures[q]) } } }.onAppear { if !ready { ready = true; if let id { d = st.measures[id]?.date ?? d }; load(st.measures[id ?? d]) } }
    }
    private func save() {
        let was = id.flatMap { st.measures[$0] } ?? st.measures[d]; var m = Measure(id: d, date: d, photo: ph)
        for k in MeasureKey.allCases { if let n = number(v[k]), n > 0 { if let o = was?[k], k.from(o) == n { m[k] = o } else { m[k] = k.store(n) } } }
        guard !m.v.isEmpty || ph != nil else { return Toast.show(t("أدخل قياس أو صورة", "Enter a value or a photo"), .bad) }; if let id, id != d { st.del(.measures, id) }; st.put(m); hideKeys(); Toast.show(t("تم الحفظ", "Saved")); go.back()
    }
}

/* ---------- statistics ---------- */
struct Stats: View {
    private let st = Store.shared; @Environment(Router.self) private var go
    var body: some View {
        let from = addDays(cal.startOfDay(for: Date()), -6), w = st.sorted.filter { $0.start >= from.ms }, mm = muscleSets(w.map(\.exs), st.exMap), top = mm.sorted { ($0.value, $0.key) > ($1.value, $1.key) }.prefix(3)
        Page(t("الإحصائيات", "Statistics")) {
            Card(i: 0) { Text(t("آخر 7 أيام", "Last 7 days")).ui(19, .b); DayDots(days: (0..<7).map { addDays(from, $0) }, has: Set(w.map { dayKey($0.date) })); BodyMap(m: mm).frame(height: 270).frame(maxWidth: .infinity)
                HStack { n(t("تمارين", "Workouts"), Double(w.count)); n(t("مجموعات", "Sets"), Double(w.reduce(0) { $0 + st.total($1).sets })); n(t("دقائق", "Minutes"), w.reduce(0) { $0 + $1.dur } / 60) }; if !top.isEmpty { Text(t("الأكثر تدريباً: ", "Most trained: ") + top.map { muscleName($0.key) }.joined(separator: isAr ? "، " : ", ")).ui(14, .r, C.dim) } }
            Head(t("إحصائيات متقدمة", "Advanced statistics"))
            Card(pad: 0, i: 1) { VStack(spacing: 0) {
                Item(t("عدد المجموعات لكل عضلة", "Set count per muscle group"), icon: "chart.xyaxis.line", sub: t("كم مجموعة لكل عضلة مع الوقت", "Sets logged for each muscle over time")) { go.go(.sets) }; Item(t("توزيع العضلات (رسم)", "Muscle distribution (Chart)"), icon: "hexagon", sub: t("قارن الفترة الحالية بالسابقة", "Compare with the previous period")) { go.go(.dist) }
                Item(t("توزيع العضلات (جسم)", "Muscle distribution (Body)"), icon: "figure.stand", sub: t("خريطة أسبوعية للعضلات", "Weekly body map")) { go.go(.week) }; Item(t("التمارين الأساسية", "Main exercises"), icon: "star", sub: t("أكثر تمارين تكررها", "The exercises you do most")) { go.go(.main) }
                Item(t("التقرير الشهري", "Monthly Report"), icon: "calendar", sub: t("ملخص الشهر الماضي", "Recap of last month")) { go.go(.month) }; Item(t("ملخص السنة", "Year in Review"), icon: "trophy", sub: String(yearOf(Date())), last: true) { go.go(.year) } }.padding(.horizontal, 16) }
        }
    }
    private func n(_ l: String, _ v: Double) -> some View { VStack(alignment: .leading, spacing: 0) { Count(to: v, size: 32); Text(l).ui(12, .m, C.dim) }.frame(maxWidth: .infinity, alignment: .leading) }
}
struct SetsPage: View {
    private let st = Store.shared; @State private var p = 90; @State private var g = 0; @State private var pick: [String?]?
    private func buckets(_ r: [Workout]) -> [(String, [String: Double])] { guard let f = r.last else { return [] }; let fd = st.settings.firstDay, a = Date(ms: max(since(p), f.start)); var c = g == 0 ? weekStart(a, fd) : g == 1 ? monthStart(a) : cal.date(from: DateComponents(year: yearOf(a), month: 1, day: 1))!, o: [(String, [String: Double])] = []; while c <= Date() { let n = g == 0 ? addDays(c, 7) : g == 1 ? monthStart(c, 1) : cal.date(byAdding: .year, value: 1, to: c)!; o.append((g == 0 ? "\(dayOf(c))/\(monthOf(c))" : g == 1 ? monthName(monthOf(c)) : String(yearOf(c)), muscleSets(r.filter { $0.start >= c.ms && $0.start < n.ms }.map(\.exs), st.exMap))); c = n }; return o }
    var body: some View {
        let r = st.sorted.filter { $0.start >= since(p) }, tot = muscleSets(r.map(\.exs), st.exMap).sorted { ($0.value, $0.key) > ($1.value, $1.key) }, slots = pick ?? tot.prefix(3).map { $0.key }, B = buckets(r)
        Page(t("المجموعات لكل عضلة", "Sets per muscle")) {
            Period(v: $p); Seg($g, [(0, t("أسبوع", "Week")), (1, t("شهر", "Month")), (2, t("سنة", "Year"))])
            if r.isEmpty { Empty("chart.xyaxis.line", t("ما في تمارين بهذي الفترة", "No workouts in this period")) } else {
                Card(i: 0) { let s = slots.enumerated().compactMap { i, k in k.map { k in Serie(id: i, name: muscleName(k), v: B.map { $0.1[k] ?? 0 }) } }; if s.isEmpty { Text(t("اختر عضلة من القائمة", "Pick a muscle below")).ui(15, .r, C.dim).frame(maxWidth: .infinity) } else { Lines(labels: B.map(\.0), s: s, fmt: { trim(rnd($0, 1)) }).id("\(p)\(g)") } }
                Card(pad: 0, i: 1) { VStack(spacing: 0) { ForEach(tot, id: \.key) { x in let i = slots.firstIndex(of: x.key); Button { toggle(x.key, slots) } label: { HStack(spacing: 12) { Image(systemName: i == nil ? "circle" : "checkmark.circle.fill").font(.system(size: 21)).foregroundStyle(i.map { C.series[$0] } ?? C.line).contentTransition(.symbolEffect(.replace)); Text(muscleName(x.key)).ui(16, .m); Spacer(); Text(trim(rnd(x.value, 1))).num(19) }.frame(minHeight: 50).contentShape(Rectangle()) }.buttonStyle(Press(scale: 0.98)).accessibilityAddTraits(i != nil ? .isSelected : []); if x.key != tot.last?.key { Line() } } }.padding(.horizontal, 16) }
                Text(t("العضلة الأساسية تنحسب مجموعة كاملة، والمساعدة نصف مجموعة.", "Primary muscles count as 1 set, secondary muscles as 0.5.")).ui(13, .r, C.dim)
            }
        }
    }
    /// A muscle keeps its colour while others come and go.
    private func toggle(_ k: String, _ s: [String?]) { var l = s; if let i = l.firstIndex(of: k) { l[i] = nil } else if let i = l.firstIndex(of: nil) { l[i] = k } else if l.count < 4 { l.append(k) } else { return Toast.show(t("أقصى شي 4 عضلات بالرسم", "Up to 4 muscles at a time"), .bad) }; Buzz.pick(); withAnimation(.pop) { pick = l } }
}
struct DistPage: View {
    private let st = Store.shared; @State private var p = 30
    private func sum(_ l: [Workout]) -> (n: Double, d: Double, v: Double, s: Double) { l.reduce((0, 0, 0, 0)) { o, w in let x = st.total(w); return (o.n + 1, o.d + w.dur, o.v + x.vol, o.s + Double(x.sets)) } }
    var body: some View {
        let f = since(p), a = st.sorted.filter { $0.start >= f }, b = p == 0 ? [] : st.sorted.filter { $0.start < f && $0.start >= f - Double(p) * 864e5 }, A = sum(a), B = sum(b)
        Page(t("توزيع العضلات", "Muscle distribution")) { Period(v: $p); if a.isEmpty { Empty("hexagon", t("ما في تمارين بهذي الفترة", "No workouts in this period")) } else {
            Card(i: 0) { Radar(now: groupSets(muscleSets(a.map(\.exs), st.exMap)), prev: groupSets(muscleSets(b.map(\.exs), st.exMap)), nowL: t("الحالية", "Current"), prevL: t("السابقة", "Previous")).id(p) }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) { c(t("التمارين", "Workouts"), nf(A.n), nf(abs(A.n - B.n)), A.n - B.n); c(t("المدة", "Duration"), human(A.d), human(abs(A.d - B.d)), A.d - B.d); c(t("الحجم", "Volume"), volText(A.v), volText(abs(A.v - B.v)), A.v - B.v); c(t("المجموعات", "Sets"), nf(A.s), nf(abs(A.s - B.s)), A.s - B.s) }
        } }
    }
    private func c(_ l: String, _ v: String, _ d: String, _ up: Double) -> some View { VStack(alignment: .leading, spacing: 2) { Text(l).ui(13, .m, C.dim); Text(v).num(27, C.text, .heavy).lineLimit(1).minimumScaleFactor(0.6); if p > 0 { HStack(spacing: 4) { Image(systemName: up == 0 ? "equal" : up > 0 ? "arrow.up" : "arrow.down").font(.system(size: 11, weight: .black)); Text(d).font(.num(15)) }.foregroundStyle(up == 0 ? C.dim : up > 0 ? C.mint : C.red) } }.frame(maxWidth: .infinity, alignment: .leading).padding(14).cardBack(20) }
}
struct WeekPage: View {
    private let st = Store.shared; @State private var o = 0
    var body: some View {
        let a = addDays(weekStart(Date(), st.settings.firstDay), -7 * o), b = addDays(a, 7), e = addDays(a, 6), mm = muscleSets(st.sorted.filter { $0.start >= a.ms && $0.start < b.ms }.map(\.exs), st.exMap), top = mm.sorted { ($0.value, $0.key) > ($1.value, $1.key) }
        Page(t("خريطة الأسبوع", "Weekly body map")) {
            Card(i: 0) { HStack { IconBtn(n: "chevron.backward", label: t("الأسبوع السابق", "Previous week"), bg: true) { withAnimation(.pop) { o += 1 } }; Text(verbatim: "\(dayOf(a))\(monthOf(a) == monthOf(e) ? "" : " " + monthName(monthOf(a))) - \(dayOf(e)) \(monthName(monthOf(e)))").ui(17, .s).frame(maxWidth: .infinity).contentTransition(.numericText()); IconBtn(n: "chevron.forward", label: t("الأسبوع التالي", "Next week"), bg: true) { withAnimation(.pop) { o -= 1 } }.disabled(o == 0).opacity(o == 0 ? 0.35 : 1) }; BodyMap(m: mm).frame(height: 320).frame(maxWidth: .infinity).id(o).transition(.opacity) }
            Card(i: 1) { if top.isEmpty { Text(t("أسبوع راحة، ما في تمارين.", "A rest week, no workouts.")).ui(15, .r, C.dim).frame(maxWidth: .infinity) }; ForEach(Array(top.enumerated()), id: \.element.key) { i, x in HBar(l: muscleName(x.key), v: x.value, top: top[0].value, text: trim(rnd(x.value, 1)), i: i) } }.id(o)
        }
    }
}
struct MainPage: View { private let st = Store.shared; @State private var p = 90; @Environment(Router.self) private var go
    var body: some View { let l = tops(st.sorted.filter { $0.start >= since(p) }).prefix(30); Page(t("التمارين الأساسية", "Main exercises")) { Period(v: $p); if l.isEmpty { Empty("star", t("ما في تمارين بهذي الفترة", "No workouts in this period")) } else { Card { ForEach(Array(l.enumerated()), id: \.element.0) { i, x in HStack(spacing: 12) { Thumb(ex: st.ex(x.0), size: 46); HBar(l: exName(st.ex(x.0)), v: Double(x.1), top: Double(l[0].1), text: cnt(x.1, .time), i: i) { go.go(.exercise(x.0)) } } } }.id(p) } } } }
private func tops(_ ws: [Workout]) -> [(String, Int)] { var c: [String: Int] = [:]; for w in ws { for i in Set(w.exs.map(\.exId)) { c[i, default: 0] += 1 } }; return c.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.map { ($0.key, $0.value) } }
struct MonthPage: View { var body: some View { let m = { monthStart(Date(), $0) }; Page("\(t("تقرير", "Report:")) \(monthName(monthOf(m(-1))))") { Text(t("آخر شهر مكتمل، مقارنة بالشهر اللي قبله.", "The last completed month, compared with the month before.")).ui(15, .r, C.dim); Report(a: m(-1), b: m(0), pa: m(-2), bars: (-6 ... -1).map { (isAr ? monthName(monthOf(m($0))) : String(monthName(monthOf(m($0))).prefix(3)), m($0), m($0 + 1)) }, hi: 5, month: m(-1)) } } }
struct YearPage: View { @State private var y = yearOf(Date()); private func d(_ y: Int, _ m: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: 1))! }
    var body: some View { let now = yearOf(Date()); Page(t("ملخص السنة", "Year in Review")) { HStack(spacing: 20) { IconBtn(n: "chevron.backward", label: t("السنة السابقة", "Previous year"), bg: true) { withAnimation(.pop) { y -= 1 } }; Text(String(y)).num(42, C.text, .heavy).contentTransition(.numericText(value: Double(y))); IconBtn(n: "chevron.forward", label: t("السنة التالية", "Next year"), bg: true) { withAnimation(.pop) { y += 1 } }.disabled(y >= now).opacity(y >= now ? 0.35 : 1) }.frame(maxWidth: .infinity); Report(a: d(y, 1), b: d(y + 1, 1), pa: d(y - 1, 1), bars: (1...12).map { ("\($0)", d(y, $0), d(y, $0 + 1)) }, hi: y == now ? monthOf(Date()) - 1 : 11).id(y) } } }
private struct Report: View {
    var a: Date; var b: Date; var pa: Date; var bars: [(String, Date, Date)]; var hi: Int; var month: Date? = nil; private let st = Store.shared; @Environment(Router.self) private var go
    private func inn(_ x: Date, _ y: Date) -> [Workout] { st.sorted.filter { $0.start >= x.ms && $0.start < y.ms } }
    var body: some View {
        let l = inn(a, b); if l.isEmpty { Empty("calendar", t("ما في تمارين بهذي الفترة", "No workouts in this period")) } else {
            let x = l.map(st.total), R = st.records, pr = l.flatMap { R.byWorkout[$0.id] ?? [] }, mm = muscleSets(l.map(\.exs), st.exMap), top = mm.sorted { ($0.value, $0.key) > ($1.value, $1.key) }.prefix(5), te = tops(l).prefix(5), ph = l.flatMap { $0.media ?? [] }, u = st.settings.weightUnit
            Card(i: 0) { Text(t("عدد التمارين", "Workouts")).ui(19, .b); Bars(d: bars.enumerated().map { Pt(id: $0.offset, label: $0.element.0, v: Double(inn($0.element.1, $0.element.2).count)) }, fmt: { cnt(Int($0), .workout) }, hi: hi) }
            Card(i: 1) { HStack { n(t("التمارين", "Workouts"), Double(l.count)); n(t("المدة (ساعة:دقيقة)", "Time (h:mm)"), l.reduce(0) { $0 + $1.dur } / 60) { String(format: "%d:%02d", Int($0) / 60, Int($0) % 60) } }; HStack { n("\(t("الحجم", "Volume")) (\(u.label))", u.from(x.reduce(0) { $0 + $1.vol })); n(t("المجموعات", "Sets"), Double(x.reduce(0) { $0 + $1.sets })) } }
            if !pr.isEmpty { Card(i: 2) { HStack { Image(systemName: "medal.fill").foregroundStyle(C.accent); Text(cnt(pr.count, .rec)).ui(19, .b) }; ForEach(Array(pr.prefix(8).enumerated()), id: \.offset) { _, p in HStack { VStack(alignment: .leading, spacing: 0) { Text(exName(st.ex(p.exId))).ui(15, .m).lineLimit(1); Text(p.type.title).ui(12, .r, C.dim) }; Spacer(); Text(prValue(p)).num(18) } } } }
            if let month { Card(i: 3) { MonthGrid(month: month, has: Set(l.map { dayKey($0.date) })) } }
            Card(i: 4) { Text(t("توزيع العضلات", "Muscle distribution")).ui(19, .b); Radar(now: groupSets(mm), prev: groupSets(muscleSets(inn(pa, a).map(\.exs), st.exMap)), nowL: t("الفترة", "This period"), prevL: t("السابقة", "Previous")) }
            Card(i: 5) { BodyMap(m: mm).frame(height: 240).frame(maxWidth: .infinity); ForEach(Array(top.enumerated()), id: \.element.key) { i, q in HBar(l: muscleName(q.key), v: q.value, top: top[0].value, text: nf(q.value.rounded()), i: i) } }
            Card(i: 6) { Text(t("أكثر التمارين", "Top exercises")).ui(19, .b); ForEach(Array(te.enumerated()), id: \.element.0) { i, q in HStack(spacing: 12) { Thumb(ex: st.ex(q.0), size: 46); HBar(l: exName(st.ex(q.0)), v: Double(q.1), top: Double(te[0].1), text: "\(q.1)×", i: i) { go.go(.exercise(q.0)) } } } }
            if !ph.isEmpty { Head(t("الصور", "Photos")); MediaRow(m: ph, size: 200) }
        }
    }
    private func n(_ l: String, _ v: Double, _ f: @escaping (Double) -> String = { nf($0.rounded()) }) -> some View { VStack(alignment: .leading, spacing: 0) { Count(to: v, size: 32, fmt: f); Text(l).ui(12, .m, C.dim) }.frame(maxWidth: .infinity, alignment: .leading) }
}
