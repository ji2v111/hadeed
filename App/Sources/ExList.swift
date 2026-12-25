import SwiftUI

enum Mode { case live, routine, edit }
/// The weight field being typed in, so the bar above the keyboard can offer the plate calculator.
@MainActor @Observable final class Typing { static let shared = Typing(); struct F { var ex: Exercise; var kg: Double?; var put: (Double) -> Void }; var f: F?; var plates: F? }

/// The exercises of a workout or routine, with every set editable in place.
struct ExList: View {
    @Binding var exs: [WEx]; var mode: Mode; var routineId: String? = nil; var jump: (String) -> Void = { _ in }
    @State private var picking = Demo.screen == "picker"; @State private var order = false
    var body: some View {
        VStack(spacing: 14) {
            ForEach($exs) { $e in ExCard(e: $e, all: $exs, mode: mode, routineId: routineId, jump: jump) { order = true }.id(e.id).transition(.asymmetric(insertion: .scale(scale: 0.94).combined(with: .opacity), removal: .opacity.combined(with: .scale(scale: 0.9)))) }
            Btn(t("أضف تمرين", "Add Exercise"), "plus", mode == .live && !exs.isEmpty ? .soft : .main) { picking = true }
        }
        .sheet(isPresented: $picking) { PickerSheet { ids in withAnimation(.soft) { exs += ids.map { Store.shared.makeEx($0, edit: mode == .edit) } } } }
        .sheet(isPresented: $order) { Reorder(title: t("ترتيب التمارين", "Reorder Exercises"), l: exs, name: { exName(Store.shared.ex($0.exId)) }) { l in withAnimation(.soft) { exs = l } } }
        .sheet(item: Binding(get: { Typing.shared.plates.map { PlateFor(f: $0) } }, set: { if $0 == nil { Typing.shared.plates = nil } })) { p in Plates(kg: p.f.kg, ex: p.f.ex, ok: p.f.put) }
    }
    private struct PlateFor: Identifiable { var f: Typing.F; var id: String { f.ex.id } }
}

private struct ExCard: View {
    @Binding var e: WEx; @Binding var all: [WEx]; var mode: Mode; var routineId: String?; var jump: (String) -> Void; var reorder: () -> Void
    private let st = Store.shared; @Environment(Router.self) private var go
    @State private var sheet: Sheet?; enum Sheet: Int, Identifiable { case rest, warm, swap, superset; var id: Int { rawValue } }
    var body: some View {
        let s = st.settings, ex = st.ex(e.exId), col = e.ss.map { C.supersets[$0 % 6] }
        VStack(alignment: .leading, spacing: 10) {
            if let ex {
                let prev = mode == .routine ? [] : st.last(ex.id, routineId), rpe = s.rpe && mode != .routine && (ex.type.hasReps || ex.type.hasTime)
                HStack(spacing: 12) {
                    Button { go.go(.exercise(ex.id)) } label: { HStack(spacing: 12) { Thumb(ex: ex, size: 58); VStack(alignment: .leading, spacing: 1) { Text(exName(ex)).ui(17, .s, C.accentText).lineLimit(2); if let ss = e.ss, let col { Text(verbatim: "\(t("سوبرست", "Superset")) \(letter(ss))").ui(12, .s, col) } else { Text(muscleName(ex.m)).ui(12, .r, C.dim) } }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) }.contentShape(Rectangle()) }.buttonStyle(Press(scale: 0.98))
                    More(t("خيارات التمرين", "Exercise options")) { options(ex) }
                }.padding(.horizontal, 14)
                VStack(alignment: .leading, spacing: 8) {
                    if let p = s.pinned[ex.id] { HStack(alignment: .firstTextBaseline, spacing: 6) { Image(systemName: "pin.fill").font(.system(size: 11)).foregroundStyle(C.accentText); Text(p).ui(13) } }
                    HStack(spacing: 2) { TextField(text: Binding(get: { e.note ?? "" }, set: { e.note = $0.isEmpty ? nil : $0 }), axis: .vertical) { Text(t("أضف ملاحظة هنا...", "Add notes here...")).foregroundStyle(C.dim) }.ui(14).lineLimit(1...5).tint(C.accentText); if let n = e.note, let u = link(n) { Link(destination: u) { IconFace(n: "arrow.up.forward.square", c: C.accentText, size: 16) } }; More(t("نوع الملاحظة", "Note type")) { Act(t("ملاحظة مثبتة على التمرين", "Pinned exercise note"), s.pinned[ex.id] == nil ? "pin" : "pin.fill", sub: t("تطلع كل ما تضيف التمرين", "Shows whenever you add this exercise")) { pinNote(ex.id) } } }
                    Button { sheet = .rest } label: { HStack(spacing: 6) { Image(systemName: "timer").font(.system(size: 14, weight: .bold)); Text(verbatim: "\(t("الراحة", "Rest Timer")): \(restText(e.rest))").font(.ui(14, .m)) }.foregroundStyle(e.rest > 0 ? C.accentText : C.dim).frame(minHeight: 32).contentShape(Rectangle()) }.buttonStyle(Press())
                }.padding(.horizontal, 14)
                header(ex, rpe)
                VStack(spacing: 2) { ForEach($e.sets) { $q in let i = e.sets.firstIndex { $0.id == q.id } ?? 0; SetRow(q: $q, e: $e, i: i, ex: ex, prev: matchPrev(prev, e.sets, i), mode: mode, rpe: rpe, all: all, jump: jump).transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity)) } }
                Btn(t("أضف مجموعة", "Add Set") + (e.rest > 0 ? " (\(restText(e.rest)))" : ""), "plus", .soft, small: true) { withAnimation(.pop) { add() } }.padding(.horizontal, 14)
            } else { HStack { Text(t("تمرين محذوف", "Deleted exercise")).ui(16, .m); Spacer(); IconBtn(n: "trash", label: t("حذف", "Remove"), c: C.red) { remove() } }.padding(.horizontal, 14) }
        }
        .padding(.vertical, 14).cardBack().overlay(alignment: .leading) { if let col { Capsule().fill(col).frame(width: 5).padding(.vertical, 18) } }
        .sheet(item: $sheet) { w in switch w {
            case .rest: RestPick(v: e.rest, title: exName(ex)) { n in e.rest = n; if let ex { st.settings.restFor[ex.id] = n } }
            case .warm: if let ex { WarmupSheet(ex: ex, kg: e.sets.first { $0.type != .warmup }?.kg ?? st.last(ex.id, routineId).first { $0.type != .warmup }?.kg) { w in withAnimation(.pop) { e.sets = w.map { var q = $0; q.done = mode == .edit ? true : nil; return q } + e.sets.filter { $0.type != .warmup || $0.isDone } } } }
            case .swap: PickerSheet(single: true) { ids in guard let n = ids.first else { return }; let f = st.makeEx(n); withAnimation(.soft) { e.exId = n; e.rest = f.rest; e.note = nil; e.sets = e.sets.map { WSet(type: $0.type, done: mode == .edit ? true : nil) } } }
            case .superset: SupersetPick(l: all, id: e.id) { o in let n = all.first { $0.id == o }?.ss ?? (all.compactMap(\.ss).max() ?? -1) + 1; withAnimation(.pop) { all = cleanSupersets(all.map { var x = $0; if x.id == e.id || x.id == o { x.ss = n }; return x }) } } } }
    }
    private func link(_ s: String) -> URL? { s.range(of: #"https?://\S+"#, options: .regularExpression).flatMap { URL(string: String(s[$0])) } }
    private func remove() { withAnimation(.pop) { all = cleanSupersets(all.filter { $0.id != e.id }) } }
    private func add() { let l = e.sets.last; e.sets.append(WSet(type: l?.type == .warmup ? .normal : l?.type ?? .normal, kg: l?.kg, reps: mode == .routine || l?.hint == nil ? l?.reps : nil, repsMax: l?.repsMax, sec: mode == .routine ? l?.sec : nil, m: l?.m, done: mode == .edit ? true : nil, hint: l?.hint)) }
    @ViewBuilder private func options(_ ex: Exercise) -> some View {
        Act(t("ترتيب التمارين", "Reorder Exercises"), "arrow.up.arrow.down", go: reorder); Act(t("استبدال التمرين", "Replace Exercise"), "arrow.triangle.2.circlepath") { sheet = .swap }
        if e.ss == nil { Act(t("أضف إلى سوبرست", "Add To Superset"), "link.badge.plus") { sheet = .superset } } else { Act(t("إزالة من السوبرست", "Remove From Superset"), "link") { withAnimation(.pop) { all = cleanSupersets(all.map { var x = $0; if x.id == e.id { x.ss = nil }; return x }) } } }
        if st.settings.warmupCalc && ex.type == .weight_reps { Act(t("أضف مجموعات إحماء", "Add Warm Up Sets"), "flame") { sheet = .warm } }
        if ex.type == .weighted_bodyweight || ex.type == .assisted_bodyweight { Act(t("حدّث وزن الجسم", "Update Bodyweight"), "figure", sub: st.latestBW().map { wt($0) } ?? t("مطلوب لحساب الحجم", "Needed for volume")) { Task { await Go.bodyweight() } } }
        if ex.type.hasWeight { UnitMenu(id: ex.id) }
        Act(t("تفاصيل التمرين", "Exercise Details"), "info.circle") { go.go(.exercise(ex.id)) }; Divider(); Act(t("حذف التمرين", "Remove Exercise"), "xmark", danger: true, go: remove)
    }
    private func header(_ ex: Exercise, _ rpe: Bool) -> some View {
        HStack(spacing: 6) {
            h(t("سيت", "SET")).frame(width: 40); if mode != .routine { h(t("السابق", "PREVIOUS")).frame(maxWidth: .infinity) }
            if ex.type.hasWeight { h((ex.type == .weighted_bodyweight ? "\u{200E}+" : ex.type == .assisted_bodyweight ? "\u{200E}-" : "") + unitOf(ex.id).label.uppercased()).frame(maxWidth: .infinity) }
            if ex.type.hasDist { h(ex.type == .short_distance_weight ? t("متر", "METERS") : st.settings.distUnit.label.uppercased()).frame(maxWidth: .infinity) }
            if ex.type.hasReps { if mode == .routine { let range = e.sets.contains { $0.repsMax != nil }; Menu { Pick(t: t("عدد ثابت", "Reps"), on: !range) { e.sets = e.sets.map { var q = $0; q.repsMax = nil; return q } }; Pick(t: t("مدى تكرارات", "Rep Range"), sub: "8 - 12", on: range) { e.sets = e.sets.map { var q = $0; q.reps = q.reps ?? 8; q.repsMax = q.repsMax ?? q.reps! + 4; return q } } } label: { HStack(spacing: 3) { h(range ? t("المدى", "REP RANGE") : t("تكرار", "REPS")); Image(systemName: "chevron.down").font(.system(size: 8, weight: .black)).foregroundStyle(C.dim) }.frame(maxWidth: .infinity, minHeight: 26) } } else { h(t("تكرار", "REPS")).frame(maxWidth: .infinity) } }
            if ex.type.hasTime { h(t("الوقت", "TIME")).frame(maxWidth: .infinity) }; if rpe { h("RPE").frame(width: 42) }; if mode == .live { Image(systemName: "checkmark").font(.system(size: 11, weight: .black)).foregroundStyle(C.dim).frame(width: 44) }
        }.padding(.horizontal, 12)
    }
    private func h(_ s: String) -> some View { Text(s).ui(11, .s, C.dim).lineLimit(1).minimumScaleFactor(0.7) }
    private func letter(_ n: Int) -> String { String(UnicodeScalar(UInt8(65 + n % 26))) }
}
@MainActor func pinNote(_ id: String) { Task { let s = Store.shared; if let v = await Ask.text(t("ملاحظة مثبتة", "Pinned note"), s.settings.pinned[id] ?? "") { s.settings.pinned[id] = v.isEmpty ? nil : v } } }
struct UnitMenu: View { var id: String; var body: some View { Menu { ForEach([WUnit.kg, .lb], id: \.self) { u in Pick(t: u.label, on: unitOf(id) == u) { Store.shared.settings.unitFor[id] = u } } } label: { Label(t("وحدة الوزن", "Weight Unit"), systemImage: "scalemass") } } }
private struct SupersetPick: View { var l: [WEx]; var id: String; var on: (String) -> Void; @Environment(\.dismiss) private var out
    var body: some View { SheetBody(t("سوبرست مع أي تمرين؟", "Superset with which exercise?"), spacing: 8) { if l.count < 2 { Text(t("أضف تمرين ثاني أول.", "Add a second exercise first.")).ui(15, .r, C.dim) }; ForEach(l.filter { $0.id != id }) { x in Button { on(x.id); out() } label: { HStack(spacing: 12) { Thumb(ex: Store.shared.ex(x.exId), size: 48); Text(exName(Store.shared.ex(x.exId))).ui(16, .m).frame(maxWidth: .infinity, alignment: .leading); if let s = x.ss { Circle().fill(C.supersets[s % 6]).frame(width: 12, height: 12) } }.padding(10).well(18) }.buttonStyle(Press(scale: 0.98)) } } } }

/* ---------- one set ---------- */
private struct SetRow: View {
    @Binding var q: WSet; @Binding var e: WEx; var i: Int; var ex: Exercise; var prev: WSet?; var mode: Mode; var rpe: Bool; var all: [WEx]; var jump: (String) -> Void
    private let st = Store.shared; @State private var effort = false; @State private var popped = 0; @FocusState private var reps: Bool
    var body: some View {
        HStack(spacing: 6) { kind; before; weight; dist; repsCol; time; effortCol; check }
        .padding(.horizontal, 12).padding(.vertical, 4)
        .background(alignment: .leading) { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(C.mintBg).padding(.horizontal, 6).scaleEffect(x: done ? 1 : 0.02, anchor: isAr ? .leading : .trailing).opacity(done ? 1 : 0) }
        .animation(.pop, value: done).swipeDelete(del).sheet(isPresented: $effort) { RPEPick(v: q.rpe) { q.rpe = $0 } }
    }
    private var u: WUnit { unitOf(ex.id) }
    private var t_: ExType { ex.type }
    private var done: Bool { q.isDone && mode == .live }
    private var name: String { "\(t("مجموعة", "Set")) \(i + 1)" }
    @ViewBuilder private var kind: some View {
        Menu { ForEach(SetType.allCases, id: \.self) { x in Pick(t: "\(setLabel(x, max(1, workNumber(e.sets, i))))   \(x.title)", on: q.type == x) { withAnimation(.pop) { q.type = x } } }; Divider(); Act(t("حذف المجموعة", "Remove Set"), "xmark", danger: true, go: del) } label: { Text(setLabel(q.type, workNumber(e.sets, i))).num(18, color(q.type)).frame(width: 40, height: 40).background(done ? .clear : C.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous)) }.accessibilityLabel("\(name): \(q.type.title)")
    }
    @ViewBuilder private var before: some View {
        if mode != .routine { Button { if let p = prev { q.kg = p.kg; q.reps = p.reps; q.sec = p.sec; q.m = p.m; Buzz.pick() } } label: { Text(prev.map { setText($0, ex) + ($0.rpe.map { " @\(trim($0))" } ?? "") } ?? "-").ui(12, .r, C.dim).lineLimit(1).minimumScaleFactor(0.6).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 40).contentShape(Rectangle()) }.buttonStyle(.plain).disabled(prev == nil).accessibilityLabel(t("السابق", "Previous")).accessibilityValue(prev.map { setText($0, ex) } ?? "-") }
    }
    @ViewBuilder private var weight: some View {
        if t_.hasWeight { NumField(v: q.kg.map(u.from), ph: prev?.kg.map { trim(u.from($0)) }, label: "\(name) \(t("الوزن", "weight"))", clear: done) { q.kg = $0.map(u.toKg) } focus: { on in Typing.shared.f = on && ex.eq == "barbell" && st.settings.plateCalc ? .init(ex: ex, kg: q.kg ?? prev?.kg) { q.kg = $0 } : nil } }
    }
    @ViewBuilder private var dist: some View {
        if t_.hasDist { let near = t_ == .short_distance_weight; NumField(v: q.m.map { near ? $0 : toD($0) }, ph: prev?.m.map { trim(near ? $0 : toD($0)) }, label: "\(name) \(t("المسافة", "distance"))", clear: done) { q.m = $0.map { near ? $0 : fromD($0) } } }
    }
    @ViewBuilder private var repsCol: some View {
        if t_.hasReps { if mode == .routine && q.repsMax != nil { HStack(spacing: 4) { NumField(v: q.reps.map(Double.init), int: true, label: "\(name) \(t("من", "from"))") { q.reps = $0.map { Int($0) } }; Text(verbatim: "-").ui(14, .m, C.dim); NumField(v: q.repsMax.map(Double.init), int: true, label: "\(name) \(t("إلى", "to"))") { q.repsMax = Int($0 ?? 0) } }.frame(maxWidth: .infinity) } else { NumField(v: q.reps.map(Double.init), ph: q.hint ?? prev?.reps.map(String.init), int: true, label: "\(name) \(t("التكرارات", "reps"))", clear: done) { q.reps = $0.map { Int($0) } }.focused($reps) } }
    }
    @ViewBuilder private var time: some View {
        if t_.hasTime { TimeCell(v: $q.sec, ph: prev?.sec, live: mode == .live && !q.isDone, label: "\(name) \(t("الوقت", "time"))", clear: done) }
    }
    @ViewBuilder private var effortCol: some View {
        if rpe { Button { effort = true } label: { Text(q.rpe.map(trim) ?? "-").num(16, q.rpe == nil ? C.dim : C.text).frame(width: 42, height: 40).background(done ? .clear : C.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous)) }.buttonStyle(Press()).accessibilityLabel("\(name) RPE") }
    }
    @ViewBuilder private var check: some View {
        if mode == .live { Button(action: tick) { Image(systemName: "checkmark").font(.system(size: 17, weight: .black)).foregroundStyle(q.isDone ? Color(UIColor(0x04261A)) : C.dim).frame(width: 44, height: 40).background(q.isDone ? Color(UIColor(0x46D3A4)) : C.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous)).keyframeAnimator(initialValue: 1.0, trigger: popped) { v, s in v.scaleEffect(s) } keyframes: { _ in SpringKeyframe(1.32, duration: 0.12); SpringKeyframe(1, duration: 0.3, spring: .bouncy) } }.buttonStyle(.plain).accessibilityLabel("\(name) \(t("تمت", "complete"))").accessibilityAddTraits(q.isDone ? .isSelected : []) }
    }
    private func color(_ x: SetType) -> Color { x == .warmup ? C.amber : x == .dropset ? C.blue : x == .failure ? C.red : C.text }
    private func del() { withAnimation(.pop) { e.sets.removeAll { $0.id == q.id } } }
    private func tick() {
        if q.isDone { q.done = nil; Buzz.light(); return }
        let ty = ex.type; var f = q; if ty.hasWeight { f.kg = q.kg ?? prev?.kg }; if ty.hasReps { f.reps = q.reps ?? (q.hint == nil ? prev?.reps : nil) }; if ty.hasTime { f.sec = q.sec ?? prev?.sec }; if ty.hasDist { f.m = q.m ?? prev?.m }; f.done = true
        guard setValid(f, ty) else { Toast.show(ty.hasTime ? t("اكتب الوقت أول", "Enter the time first") : ty.hasDist ? t("اكتب المسافة أول", "Enter the distance first") : t("اكتب التكرارات أول", "Enter the reps first"), .bad); Buzz.bad(); reps = true; return }
        let S = st.settings, others = all.filter { $0.exId == e.exId }.flatMap(\.sets).filter { $0.isDone && $0.id != q.id }, best = st.records.best[ex.id] ?? [:], bw = st.active?.bw; q = f; popped += 1; Buzz.ok()
        let hit = S.livePR && (S.countWarmups || q.type != .warmup) ? ty.prs.first { p in guard p != .sessvol, p != .sessreps, let b = best[p], b > 0 else { return false }; return setMetric(p, f, ex, bw) > max(b, others.map { setMetric(p, $0, ex, bw) }.max() ?? 0) + 1e-6 } : nil
        if let hit { Sound.play("pr", S.prVol); Toast.show("\(t("رقم قياسي!", "New record!")) \(hit.title)", .pr) } else { Sound.play("check", S.checkVol) }
        if shouldRest(e, i) { RestTimer.start(e.rest, ex.id) } else { RestTimer.stop() }
        if S.smartSS { var l = all; if let k = l.firstIndex(where: { $0.id == e.id }), let j = l[k].sets.firstIndex(where: { $0.id == q.id }) { l[k].sets[j] = f; if let n = nextInSuperset(l, k) { let id = l[n].id; DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) { jump(id) } } } }
    }
}

struct NumField: View {
    var v: Double?; var ph: String? = nil; var int = false; var label: String; var clear = false; var on: (Double?) -> Void; var focus: (Bool) -> Void = { _ in }
    init(v: Double?, ph: String? = nil, int: Bool = false, label: String, clear: Bool = false, on: @escaping (Double?) -> Void, focus: @escaping (Bool) -> Void = { _ in }) { self.v = v; self.ph = ph; self.int = int; self.label = label; self.clear = clear; self.on = on; self.focus = focus; _x = State(initialValue: v.map(trim) ?? "") }
    @State private var x: String; @FocusState private var f: Bool
    private var box: some View {
        let r = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return r.fill(clear ? Color.clear : C.raised).overlay { if f { r.strokeBorder(C.accent, lineWidth: 2) } }
    }
    private var field: some View {
        TextField(text: $x) { Text(ph ?? "-").foregroundStyle(C.dim.opacity(0.8)) }.num(19).multilineTextAlignment(.center).keyboardType(int ? .numberPad : .decimalPad).focused($f).tint(C.accentText)
    }
    var body: some View {
        field.frame(maxWidth: .infinity).frame(height: 40).background { box }.accessibilityLabel(label)
            .onChange(of: x) { _, n in typed(n) }
            .onChange(of: v) { _, n in if !f || number(x) != n { x = n.map(trim) ?? "" } }
            .onChange(of: f) { _, n in focused(n) }
    }
    private func typed(_ n: String) {
        guard f else { return }
        let ok = latin(n).filter { c in c.isASCII && (c.isNumber || (!int && c == ".")) }, s = String(ok.prefix(7))
        if s != n { x = s }; on(number(s))
    }
    private func focused(_ n: Bool) {
        focus(n)
        if n { DispatchQueue.main.async { UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil) } } else { x = v.map(trim) ?? "" }
    }
}
private struct TimeCell: View {
    @Binding var v: Int?; var ph: Int?; var live: Bool; var label: String; var clear: Bool; @State private var from: Double?
    var body: some View {
        HStack(spacing: 4) {
            Button { Task { guard let r = await Ask.text(t("الوقت (دقيقة:ثانية)", "Time (min:sec)"), v.map(clock) ?? "", placeholder: "1:30", keys: .numbersAndPunctuation) else { return }; if r.isEmpty { v = nil } else if let n = parseClock(r) { v = n } else { Buzz.bad() } } } label: {
                TimelineView(.animation(minimumInterval: 0.25, paused: from == nil)) { _ in let n = from.map { Int((nowMs() - $0) / 1000) } ?? v; Text(clock(n ?? ph ?? 0)).num(18, from != nil ? C.on : n == nil ? C.dim : C.text).frame(maxWidth: .infinity).frame(height: 40).background(from != nil ? C.accent : clear ? .clear : C.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous)) } }.buttonStyle(Press()).accessibilityLabel(label)
            if live && Store.shared.settings.inlineTimer { Button { Buzz.light(); if let f = from { v = max(1, Int((nowMs() - f) / 1000)); from = nil } else { from = nowMs() - Double(v ?? 0) * 1000 } } label: { Image(systemName: from == nil ? "play.circle.fill" : "stop.circle.fill").font(.system(size: 26)).foregroundStyle(C.accentText).contentTransition(.symbolEffect(.replace)).frame(height: 40) }.buttonStyle(Press()).accessibilityLabel(from == nil ? t("تشغيل المؤقت", "Start timer") : t("إيقاف", "Stop")) }
        }.frame(maxWidth: .infinity)
    }
}

/* ---------- swipe a set away, without stealing the page's scrolling ---------- */
private struct Pan: UIGestureRecognizerRepresentable {
    var move: (CGFloat) -> Void; var end: (CGFloat) -> Void
    final class Co: NSObject, UIGestureRecognizerDelegate { func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { guard let p = g as? UIPanGestureRecognizer else { return false }; let v = p.velocity(in: p.view); return abs(v.x) > abs(v.y) * 1.6 } }
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Co { Co() }
    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer { let g = UIPanGestureRecognizer(); g.delegate = context.coordinator; return g }
    func handleUIGestureRecognizerAction(_ g: UIPanGestureRecognizer, context: Context) { let x = g.translation(in: g.view).x; if g.state == .changed { move(x) } else if g.state == .ended || g.state == .cancelled { end(x) } }
}
private struct SwipeDelete: ViewModifier {
    var go: () -> Void; @State private var x: CGFloat = 0; @State private var armed = false
    func body(content: Content) -> some View {
        // Fingers move left and right, not leading and trailing, so the moving part is laid out left to right.
        content.environment(\.layoutDirection, isAr ? .rightToLeft : .leftToRight).background(C.card).offset(x: x).background { if x != 0 { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(C.red.opacity(armed ? 1 : 0.75)).overlay(alignment: x < 0 ? .trailing : .leading) { Image(systemName: "trash.fill").font(.system(size: 17, weight: .bold)).foregroundStyle(.white).scaleEffect(armed ? 1.25 : 1).padding(.horizontal, 26) }.padding(.horizontal, 6).padding(.vertical, 2) } }
            .environment(\.layoutDirection, .leftToRight)
            .gesture(Pan { n in x = n; let a = abs(n) > 110; if a != armed { Buzz.light(); withAnimation(.pop) { armed = a } } } end: { n in if abs(n) > 110 { go() } else { withAnimation(.pop) { x = 0; armed = false } } })
    }
}
private extension View { func swipeDelete(_ go: @escaping () -> Void) -> some View { modifier(SwipeDelete(go: go)) } }
