import SwiftUI

private let restSteps = [0] + stride(from: 5, through: 115, by: 5) + stride(from: 120, through: 285, by: 15) + [300, 330, 360, 420, 480, 540, 600]
private struct Wheel: View { @Binding var v: Int; var o: [Int]; var name: (Int) -> String; var body: some View { Picker("", selection: $v) { ForEach(o, id: \.self) { Text(name($0)).num(23, C.text, .semibold).tag($0) } }.pickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity).frame(height: 170) } }
struct RestPick: View { @State var v: Int; var title: String; var ok: (Int) -> Void; @Environment(\.dismiss) private var out
    var body: some View { SheetBody(t("مؤقت الراحة", "Rest Timer")) { Text(title).ui(15, .r, C.dim); Wheel(v: $v, o: restSteps.contains(v) ? restSteps : (restSteps + [v]).sorted(), name: restText); Btn(t("تم", "Done")) { ok(v); out() } } } }
struct DurationPick: View { @State var h: Int; @State var m: Int; var ok: (Double) -> Void; @Environment(\.dismiss) private var out; init(_ s: Double, ok: @escaping (Double) -> Void) { _h = State(initialValue: min(23, Int(s) / 3600)); _m = State(initialValue: Int(s) % 3600 / 60); self.ok = ok }
    var body: some View { SheetBody(t("مدة التمرين", "Workout duration")) { HStack { Wheel(v: $h, o: Array(0...23)) { "\($0) \(t("س", "h"))" }; Wheel(v: $m, o: Array(0...59)) { "\($0) \(t("د", "min"))" } }; Btn(t("تم", "Done")) { ok(Double(h * 3600 + m * 60)); out() } } } }
struct DatePick: View { @State var d: Date; var time = true; var from: Date? = nil; var ok: (Date) -> Void; @Environment(\.dismiss) private var out
    var body: some View { SheetBody(t("التاريخ", "Date")) { DatePicker("", selection: $d, in: (from ?? fromKey("1930-01-01"))...Date(), displayedComponents: time ? [.date, .hourAndMinute] : [.date]).datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity); Btn(t("تم", "Done")) { ok(d); out() } } } }

/* ---------- plate calculator ---------- */
struct Plates: View {
    var ex: Exercise?; var ok: ((Double) -> Void)?; private let st = Store.shared; private let u: WUnit; @State private var txt: String; @State private var bar: Double; @State private var off: Set<Double>; @Environment(\.dismiss) private var out
    init(kg: Double?, ex: Exercise?, ok: ((Double) -> Void)? = nil) { self.ex = ex; self.ok = ok; let s = Store.shared.settings, u = unitOf(ex?.id); self.u = u; _txt = State(initialValue: trim(u.from(kg ?? (u == .lb ? 135 * lbKg : 60)))); _bar = State(initialValue: ex.flatMap { s.barFor[$0.id] } ?? (u == .lb ? 45 * lbKg : s.bar)); _off = State(initialValue: u == .lb ? [] : Set(s.plates).subtracting(s.platesOn)) }
    var body: some View {
        let s = st.settings, lb = u == .lb, pool = lb ? [45, 35, 25, 10, 5, 2.5].map { $0 * lbKg } : s.plates, bars = lb ? [45, 35, 25].map { $0 * lbKg } : s.bars, want = number(txt) ?? 0
        let r = plateLoad(want, bar: u.from(bar), plates: pool.filter { p in !off.contains { abs($0 - p) < 1e-6 } }.map(u.from))
        SheetBody("") {
            HStack { Text(t("حاسبة الصفائح", "Plate Calculator")).ui(22, .b); Spacer(); if !lb { Menu { Act(t("بار مخصص", "Custom Bar"), "plus") { Task { if let v = await Ask.number(t("وزن البار (كغ)", "Bar weight (kg)")), v >= 0 { st.settings.bars = Array(Set(st.settings.bars + [v])).sorted(by: >) } } }; Act(t("صفيحة مخصصة", "Custom Plate"), "plus") { Task { if let v = await Ask.number(t("وزن الصفيحة (كغ)", "Plate weight (kg)")), v > 0 { st.settings.plates = Array(Set(st.settings.plates + [v])).sorted(by: >); st.settings.platesOn.append(v) } } }; Act(t("رجّع الافتراضي", "Reset to default"), "arrow.counterclockwise") { let d = Settings(); st.settings.plates = d.plates; st.settings.platesOn = d.platesOn; st.settings.bars = d.bars; st.settings.bar = d.bar; bar = d.bar; off = [] } } label: { Text(t("إدارة", "Manage")).ui(15, .s, C.accentText).frame(minHeight: 44) } } }
            HStack(spacing: 14) { IconBtn(n: "minus", label: t("أقل", "Less"), bg: true) { txt = trim(max(0, want - 2.5)) }; TextField("", text: $txt).num(46, C.text, .heavy).multilineTextAlignment(.center).keyboardType(.decimalPad).frame(width: 150).accessibilityLabel(t("الوزن المطلوب", "Target weight")); IconBtn(n: "plus", label: t("أكثر", "More"), bg: true) { txt = trim(want + 2.5) } }.frame(maxWidth: .infinity)
            Barbell(side: r.perSide, lb: lb, h: 120)
            VStack(spacing: 2) { Text(r.perSide.isEmpty ? t("البار لحاله", "Bar only") : "\(t("كل جهة", "Each side")): \u{200E}\(r.perSide.map(trim).joined(separator: " + "))").ui(17, .s); if abs(r.total - want) > 0.01 { Text(t("أقرب وزن ممكن: \(trim(r.total)) \(u.label)", "Closest possible: \(trim(r.total)) \(u.label)")).ui(14, .m, C.accentText) } }.multilineTextAlignment(.center).frame(maxWidth: .infinity)
            Text(t("البار", "Bar")).ui(13, .m, C.dim); Flow { ForEach(bars, id: \.self) { b in Chip(trim(u.from(b)), abs(b - bar) < 0.01) { bar = b; if let ex { st.settings.barFor[ex.id] = b } else if !lb { st.settings.bar = b } } } }
            Text(t("الصفائح المتوفرة عندك", "Plates you have")).ui(13, .m, C.dim); Flow { ForEach(pool, id: \.self) { p in Chip(trim(u.from(p)), !off.contains(p)) { if off.contains(p) { off.remove(p) } else { off.insert(p) }; if !lb { st.settings.platesOn = st.settings.plates.filter { !off.contains($0) } } } } }
            if let ok { Btn(t("استخدم \(trim(r.total)) \(u.label)", "Use \(trim(r.total)) \(u.label)")) { ok(u.toKg(r.total)); out() } }
        }
    }
}
struct WarmupSheet: View {
    var ex: Exercise; var ok: ([WSet]) -> Void; @State private var txt: String; private let u: WUnit; @Environment(\.dismiss) private var out
    init(ex: Exercise, kg: Double?, ok: @escaping ([WSet]) -> Void) { self.ex = ex; self.ok = ok; u = unitOf(ex.id); _txt = State(initialValue: kg.map { [u] in trim(u.from($0)) } ?? "") }
    var body: some View {
        let s = Store.shared.settings, want = number(txt) ?? 0, step = u == .lb ? 5 : ex.eq == "dumbbell" ? s.dbRound : s.plateRound, bar = ex.eq == "barbell" ? u.from(s.barFor[ex.id] ?? s.bar) : 0, r = warmups(want, s.warmupSets, step: step, bar: bar)
        SheetBody(t("حاسبة الإحماء", "Warm Up Calculator"), spacing: 12) {
            Field(t("وزن العمل (\(u.label))", "Working weight (\(u.label))"), $txt, size: 22, w: .s, keys: .decimalPad)
            if want > 0 { ForEach(Array(r.enumerated()), id: \.offset) { i, x in HStack { Text(verbatim: "\(s.warmupSets[i].pct)%").ui(15, .m, C.dim); Spacer(); Text(verbatim: "\(trim(x.w)) \(u.label) × \(x.reps)").num(20) }.padding(14).well().appear(i) } }
            Btn(t("أضف مجموعات الإحماء", "Insert Warmup Sets")) { ok(r.map { WSet(type: .warmup, kg: u.toKg($0.w), reps: $0.reps) }); out() }.disabled(want <= 0)
        }
    }
}
struct RPEPick: View {
    var had: Bool; @State private var x: Double; var ok: (Double?) -> Void; @Environment(\.dismiss) private var out; init(v: Double?, ok: @escaping (Double?) -> Void) { had = v != nil; _x = State(initialValue: v ?? 8); self.ok = ok }
    private let l: [(Double, String, String)] = [(6, "4 تكرارات أو أكثر باقية", "4+ reps left"), (7, "3 تكرارات باقية", "3 reps left"), (7.5, "2 إلى 3 باقية", "2-3 reps left"), (8, "تكرارين باقيين", "2 reps left"), (8.5, "1 إلى 2 باقي", "1-2 reps left"), (9, "تكرار واحد باقي", "1 rep left"), (9.5, "يمكن تكرار واحد", "Maybe 1 rep left"), (10, "أقصى جهد", "Max effort")]
    var body: some View { SheetBody(t("الجهد RPE", "RPE")) {
        VStack(spacing: 0) { Text(trim(x)).num(78, C.accentText, .heavy).contentTransition(.numericText(value: x)); if let d = l.first(where: { $0.0 == x }) { Text(t(d.1, d.2)).ui(17, .m) } }.frame(maxWidth: .infinity)
        HStack(alignment: .bottom, spacing: 5) { ForEach(Array(l.enumerated()), id: \.offset) { i, q in Button { withAnimation(.pop) { x = q.0 }; Buzz.pick() } label: { Text(trim(q.0)).num(16, q.0 <= x ? C.on : C.dim).frame(maxWidth: .infinity).frame(height: 44 + CGFloat(i) * 7).background(q.0 <= x ? C.accent.opacity(0.55 + Double(i) * 0.064) : C.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous)) }.buttonStyle(Press()).accessibilityLabel("RPE \(trim(q.0))") } }
        Btn(t("حفظ", "Save")) { ok(x); out() }; if had { Btn(t("مسح", "Clear"), nil, .ghost, small: true) { ok(nil); out() } } } }
}
/* ---------- timer and stopwatch ---------- */
@Observable final class Stopwatch { static let shared = Stopwatch(); var run: Double?; var acc = 0.0; var now: Double { acc + (run.map { nowMs() - $0 } ?? 0) } }
struct TimerSheet: View {
    @State private var m = 0; @State private var v = 60; private let st = Store.shared, sw = Stopwatch.shared
    var body: some View { SheetBody("") {
        Seg($m, [(0, t("مؤقت", "Timer")), (1, t("ساعة إيقاف", "Stopwatch"))])
        if m == 0 { if let r = st.rest { face { let l = max(0, (r.end - nowMs()) / 1000); return (l / r.total, Int(l.rounded(.up))) }; HStack { Btn("\u{200E}-15", nil, .soft) { RestTimer.add(-15) }; Btn("\u{200E}+15", nil, .soft) { RestTimer.add(15) } }; Btn(t("إيقاف", "Stop")) { RestTimer.stop() } } else { Wheel(v: $v, o: Array(stride(from: 5, through: 600, by: 5)), name: clock); Btn(t("ابدأ", "Start"), "play.fill") { RestTimer.start(v) } } }
        else { face { let e = sw.now / 1000; return (e.truncatingRemainder(dividingBy: 60) / 60, Int(e)) }; HStack { Btn(t("تصفير", "Reset"), nil, .soft) { sw.run = nil; sw.acc = 0 }; Btn(sw.run == nil ? t("ابدأ", "Start") : t("إيقاف", "Stop")) { if let r = sw.run { sw.acc += nowMs() - r; sw.run = nil } else { sw.run = nowMs() } } } } } }
    private func face(_ f: @escaping () -> (Double, Int)) -> some View { TimelineView(.periodic(from: .now, by: 0.1)) { _ in let x = f(); Ring(p: x.0, w: 14) { Text(clock(x.1)).num(62, C.text, .heavy) } }.frame(width: 220, height: 220).frame(maxWidth: .infinity) }
}
