import SwiftUI
import Charts

struct Pt: Identifiable { var id: Int; var label: String; var v: Double; var tip: String? = nil }
private struct Tip: View { var v: String; var l: String; var body: some View { VStack(alignment: .leading, spacing: 0) { Text(v).num(18); Text(l).ui(11, .r, C.dim) }.padding(.horizontal, 10).padding(.vertical, 6).background(C.raised, in: RoundedRectangle(cornerRadius: 11, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(C.line)) } }
func short(_ n: Double) -> String { abs(n) >= 1e6 ? trim(rnd(n / 1e6, 1)) + "M" : abs(n) >= 1000 ? trim(rnd(n / 1000, 1)) + "k" : trim(rnd(n, 1)) }
private struct Axis: ViewModifier { var n: Int; var labels: [String]; var tick: (Double) -> String
    func body(content: Content) -> some View { let step = max(1, Int((Double(n) / 6).rounded(.up))), at = Array(stride(from: n - 1, through: 0, by: -step))
        content.chartXAxis { AxisMarks(values: at.map(Double.init)) { v in AxisValueLabel(collisionResolution: .greedy) { if let i = v.as(Double.self), labels.indices.contains(Int(i)) { Text(labels[Int(i)]).ui(10, .m, C.dim) } } } }
            .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { v in AxisGridLine().foregroundStyle(C.line.opacity(0.6)); AxisValueLabel { if let d = v.as(Double.self) { Text(tick(d)).ui(10, .m, C.dim) } } } }
            .environment(\.layoutDirection, .leftToRight) } }
struct Bars: View {
    var d: [Pt]; var fmt: (Double) -> String; var hi: Int? = nil; var h: CGFloat = 170; var tick: (Double) -> String = short; @State private var sel: Double?; @State private var on = Demo.freeze
    var body: some View {
        let s = sel.map { min(max(Int($0.rounded()), 0), d.count - 1) }, top = max(d.map(\.v).max() ?? 0, 0.0001)
        Chart { ForEach(d) { p in BarMark(x: .value("x", Double(p.id)), y: .value("y", on ? p.v : 0), width: .ratio(d.count > 30 ? 0.7 : 0.58)).cornerRadius(5).foregroundStyle((s ?? hi).map { $0 == p.id } ?? true ? C.accent : C.accent.opacity(0.38)) }
            if let s, d.indices.contains(s) { RuleMark(x: .value("x", Double(s))).foregroundStyle(.clear).annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) { Tip(v: fmt(d[s].v), l: d[s].tip ?? d[s].label) } } }
            .chartXScale(domain: -0.6...Double(max(d.count - 1, 0)) + 0.6).chartYScale(domain: 0...top * 1.12).chartXSelection(value: $sel).modifier(Axis(n: d.count, labels: d.map(\.label), tick: tick)).frame(height: h)
            .onAppear { withAnimation(.soft.delay(0.15)) { on = true } }.sensoryFeedback(.selection, trigger: s) }
}
struct Serie: Identifiable { var id: Int; var name: String; var v: [Double] }
struct Lines: View {
    var labels: [String]; var s: [Serie]; var fmt: (Double) -> String; var h: CGFloat = 200; @State private var sel: Double?; @State private var on = Demo.freeze
    var body: some View {
        let i = sel.map { min(max(Int($0.rounded()), 0), labels.count - 1) }, all = s.flatMap(\.v), hiV = all.max() ?? 1, lo = all.min() ?? 0, pad = max((hiV - lo) * 0.18, hiV * 0.04, 0.5), base = lo < hiV * 0.35 ? 0 : max(0, lo - pad)
        VStack(alignment: .leading, spacing: 8) {
            Chart { ForEach(s) { q in ForEach(Array(q.v.enumerated()), id: \.offset) { n, v in
                if s.count == 1 { AreaMark(x: .value("x", Double(n)), yStart: .value("b", base), yEnd: .value("y", v)).interpolationMethod(.monotone).foregroundStyle(LinearGradient(colors: [C.series[q.id].opacity(0.32), C.series[q.id].opacity(0)], startPoint: .top, endPoint: .bottom)) }
                LineMark(x: .value("x", Double(n)), y: .value("y", v), series: .value("s", q.id)).interpolationMethod(.monotone).lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round)).foregroundStyle(C.series[q.id])
                if q.v.count <= 14 || n == q.v.count - 1 || n == i { PointMark(x: .value("x", Double(n)), y: .value("y", v)).symbolSize(n == i ? 90 : 42).foregroundStyle(C.series[q.id]) } } }
                if let i { RuleMark(x: .value("x", Double(i))).foregroundStyle(C.dim.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3])).annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) { Tip(v: s.compactMap { $0.v.indices.contains(i) ? (s.count > 1 ? "\($0.name) " : "") + fmt($0.v[i]) : nil }.joined(separator: "\n"), l: labels[i]) } } }
                .chartXScale(domain: (labels.count == 1 ? -0.5 : -0.15)...Double(max(labels.count - 1, 0)) + (labels.count == 1 ? 0.5 : 0.15)).chartYScale(domain: base...hiV + pad).chartXSelection(value: $sel).modifier(Axis(n: labels.count, labels: labels, tick: short)).chartLegend(.hidden).frame(height: h)
                .mask(alignment: .leading) { GeometryReader { g in Rectangle().frame(width: on ? g.size.width : 0) } .environment(\.layoutDirection, .leftToRight) }
                .onAppear { withAnimation(.easeOut(duration: 0.8).delay(0.15)) { on = true } }.sensoryFeedback(.selection, trigger: i)
            if s.count > 1 { Flow(gap: 12) { ForEach(s) { q in HStack(spacing: 6) { Circle().fill(C.series[q.id]).frame(width: 9, height: 9); Text(q.name).ui(12, .m) } } } }
        } }
}
/// Six muscle groups now and in the period before.
struct Radar: View {
    var now: [String: Double]; var prev: [String: Double]; var nowL: String; var prevL: String; @State private var on = Demo.freeze
    struct Shape6: Shape { var v: [Double]; var f: Double; var animatableData: Double { get { f } set { f = newValue } }; func path(in r: CGRect) -> Path { Path { p in for (i, x) in v.enumerated() { let a = Double(i) / Double(v.count) * 2 * .pi - .pi / 2, d = r.width / 2 * x * f, q = CGPoint(x: r.midX + cos(a) * d, y: r.midY + sin(a) * d); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }; p.closeSubpath() } } }
    var body: some View {
        let g = muscleGroups.map(\.id), top = max(g.flatMap { [now[$0] ?? 0, prev[$0] ?? 0] }.max() ?? 0, 0.001), a = g.map { (now[$0] ?? 0) / top }, b = g.map { (prev[$0] ?? 0) / top }, S: CGFloat = 200
        VStack(spacing: 10) {
            ZStack { ForEach([0.25, 0.5, 0.75, 1], id: \.self) { Shape6(v: g.map { _ in 1 }, f: $0).stroke(C.line, lineWidth: 1) }
                Shape6(v: b, f: on ? 1 : 0).fill(C.series[1].opacity(0.16)); Shape6(v: b, f: on ? 1 : 0).stroke(C.series[1], style: StrokeStyle(lineWidth: 2, dash: [5, 4])); Shape6(v: a, f: on ? 1 : 0).fill(C.accent.opacity(0.28)); Shape6(v: a, f: on ? 1 : 0).stroke(C.accent, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                ForEach(Array(g.enumerated()), id: \.offset) { i, k in let r = Double(i) / 6 * 2 * .pi - .pi / 2; VStack(spacing: 0) { Text(groupName(k)).ui(12, .m); Text(trim(rnd(now[k] ?? 0, 1))).num(14, C.dim) }.offset(x: cos(r) * (S / 2 + 34), y: sin(r) * (S / 2 + 22)) }
            }.frame(width: S, height: S).padding(.vertical, 44).environment(\.layoutDirection, .leftToRight)
            HStack(spacing: 18) { HStack(spacing: 6) { Circle().fill(C.accent).frame(width: 9, height: 9); Text(nowL).ui(13, .m) }; HStack(spacing: 6) { Circle().strokeBorder(C.series[1], lineWidth: 2).frame(width: 9, height: 9); Text(prevL).ui(13, .m) } }
        }.frame(maxWidth: .infinity).onAppear { withAnimation(.spring(response: 0.8, dampingFraction: 0.75).delay(0.15)) { on = true } }
    }
}
/// A loaded bar, seen from the front. Plates slide on one after another.
struct Barbell: View {
    var side: [Double]; var lb = false; var h: CGFloat = 110; @State private var n = 0
    static func look(_ kg: Double, _ lb: Bool) -> (Color, CGFloat, CGFloat) { let x = lb ? kg / 2.2 : kg; return x >= 24 ? (Color(UIColor(0xD8383D)), 1, 0.2) : x >= 19.5 ? (Color(UIColor(0x2C6FD6)), 1, 0.17) : x >= 14.5 ? (Color(UIColor(0xF2B705)), 0.86, 0.15) : x >= 9.5 ? (Color(UIColor(0x1E9E63)), 0.72, 0.13) : x >= 4.4 ? (Color(UIColor(0xE7ECEB)), 0.54, 0.11) : x >= 2.2 ? (Color(UIColor(0x59696C)), 0.42, 0.09) : (Color(UIColor(0x9FB0B2)), 0.33, 0.08) }
    var body: some View {
        let steel = LinearGradient(colors: [Color(UIColor(0xD9E1E1)), Color(UIColor(0x7E9092)), Color(UIColor(0xB9C5C6))], startPoint: .top, endPoint: .bottom)
        func stack(_ dir: CGFloat) -> some View { HStack(spacing: 2) { ForEach(Array((dir < 0 ? Array(side.enumerated()).reversed() : Array(side.enumerated()))), id: \.offset) { i, p in let l = Self.look(p, lb); RoundedRectangle(cornerRadius: 4, style: .continuous).fill(l.0.gradient).overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(.black.opacity(0.18))).frame(width: h * l.2, height: h * l.1).offset(x: i < n || Demo.freeze ? 0 : dir * 80).opacity(i < n || Demo.freeze ? 1 : 0).animation(.spring(response: 0.42, dampingFraction: 0.72).delay(Double(i) * 0.07), value: n) } } }
        return HStack(spacing: 0) { steel.frame(width: 26, height: h * 0.1).clipShape(Capsule()); stack(-1); Rectangle().fill(steel).frame(width: 7, height: h * 0.22); Rectangle().fill(steel).frame(minWidth: 40, maxWidth: 130).frame(height: h * 0.055); Rectangle().fill(steel).frame(width: 7, height: h * 0.22); stack(1); steel.frame(width: 26, height: h * 0.1).clipShape(Capsule()) }
            .frame(maxWidth: .infinity).frame(height: h).environment(\.layoutDirection, .leftToRight).onAppear { n = side.count }.onChange(of: side) { n = 0; DispatchQueue.main.async { n = side.count } }.accessibilityElement(children: .ignore).accessibilityLabel(side.map(trim).joined(separator: " + "))
    }
}
struct MonthGrid: View {
    var month: Date; var has: Set<String>; var title = true; var tap: ((Date, Bool) -> Void)? = nil
    var body: some View {
        let f = Store.shared.settings.firstDay, off = (weekday(month) - f + 7) % 7, n = cal.range(of: .day, in: .month, for: month)!.count, today = dayKey(Date()), now = Date()
        VStack(alignment: .leading, spacing: 8) { if title { Text("\(monthName(monthOf(month))) \(String(yearOf(month)))").ui(17, .s) }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
                ForEach(0..<7, id: \.self) { Text(dayShort(($0 + f) % 7)).ui(11, .m, C.dim) }; ForEach(0..<off, id: \.self) { Color.clear.frame(height: 1).id("o\($0)") }
                ForEach(0..<n, id: \.self) { i in let d = addDays(month, i), k = dayKey(d), on = has.contains(k), later = d > now
                    Button { tap?(d, on) } label: { Text("\(i + 1)").num(17, on ? C.on : later ? C.dim.opacity(0.45) : C.text).frame(width: 38, height: 38).background { if on { Circle().fill(C.accent) } else if k == today { Circle().strokeBorder(C.accent, lineWidth: 2) } }.contentShape(Circle()) }.buttonStyle(Press(scale: 0.85)).disabled(tap == nil || later).accessibilityLabel("\(i + 1) \(monthName(monthOf(d)))\(on ? ", " + t("تمرّنت", "trained") : "")") }
            } }
    }
}
/// Periods of 30 days, 3 months, a year, or everything (0).
struct Period: View { @Binding var v: Int; var body: some View { Seg($v, [(30, t("30 يوم", "30 days")), (90, t("3 شهور", "3 months")), (365, t("سنة", "Year")), (0, t("الكل", "All"))]) } }
func since(_ n: Int) -> Double { n == 0 ? 0 : nowMs() - Double(n) * 864e5 }
