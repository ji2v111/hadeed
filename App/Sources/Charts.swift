import SwiftUI
import Charts

struct Pt: Identifiable { var id: Int; var label: String; var v: Double; var tip: String? = nil }
private struct Tip: View { var v: String; var l: String; var body: some View { VStack(alignment: .leading, spacing: 0) { Text(v).num(18); Text(l).ui(11, .r, C.dim) }.padding(.horizontal, 10).padding(.vertical, 6).background(C.raised, in: RoundedRectangle(cornerRadius: 11, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(C.line)) } }
func short(_ n: Double) -> String { abs(n) >= 1e6 ? trim(rnd(n / 1e6, 1)) + "M" : abs(n) >= 1000 ? trim(rnd(n / 1000, 1)) + "k" : trim(rnd(n, 1)) }
private struct Axis: ViewModifier { var n: Int; var labels: [String]; var tick: (Double) -> String; var line = false
    func body(content: Content) -> some View { let long = (labels.map(\.count).max() ?? 0) > 5, step = max(1, Int((Double(n) / (long ? 3.5 : 6)).rounded(.up))), at = Array(stride(from: n - 1, through: 0, by: -step))
        content.chartXAxis { AxisMarks(values: at.map(Double.init)) { v in AxisValueLabel(anchor: line && v.as(Double.self) == 0 ? .topLeading : .top, collisionResolution: .disabled) { if let i = v.as(Double.self), labels.indices.contains(Int(i)) { Text(labels[Int(i)]).ui(10, .m, C.dim) } } } }
            .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { v in AxisGridLine().foregroundStyle(C.line.opacity(0.6)); AxisValueLabel { if let d = v.as(Double.self) { Text(tick(d)).ui(10, .m, C.dim) } } } }
            .environment(\.layoutDirection, .leftToRight) } }
struct Bars: View {
    var d: [Pt]; var fmt: (Double) -> String; var hi: Int? = nil; var h: CGFloat = 170; var tick: (Double) -> String = short; @State private var sel: Double?; @State private var on = Demo.freeze
    private var s: Int? { sel.map { min(max(Int($0.rounded()), 0), d.count - 1) } }
    private func color(_ i: Int) -> Color { guard let k = s ?? hi else { return C.accent }; return k == i ? C.accent : C.accent.opacity(0.38) }
    @ChartContentBuilder private func bar(_ p: Pt) -> some ChartContent {
        let x = Double(p.id), y: Double = on ? p.v : 0, w: Double = d.count > 30 ? 0.35 : 0.29
        RectangleMark(xStart: .value("x", x - w), xEnd: .value("x", x + w), yStart: .value("y", 0.0), yEnd: .value("y", y)).cornerRadius(5).foregroundStyle(color(p.id))
    }
    @ChartContentBuilder private func mark(_ i: Int) -> some ChartContent {
        RuleMark(x: .value("x", Double(i))).foregroundStyle(Color.clear).annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) { Tip(v: fmt(d[i].v), l: d[i].tip ?? d[i].label) }
    }
    private var chart: some View { Chart { ForEach(d) { p in bar(p) }; if let i = s, d.indices.contains(i) { mark(i) } } }
    var body: some View {
        let top: Double = max(d.map(\.v).max() ?? 0, 0.0001) * 1.12, right: Double = Double(max(d.count - 1, 0)) + 0.6
        chart.chartXScale(domain: -0.6...right).chartYScale(domain: 0...top).chartXSelection(value: $sel).modifier(Axis(n: d.count, labels: d.map(\.label), tick: tick)).frame(height: h)
            .onAppear { withAnimation(.soft.delay(0.15)) { on = true } }.sensoryFeedback(.selection, trigger: s)
    }
}
struct Serie: Identifiable { var id: Int; var name: String; var v: [Double] }
struct Lines: View {
    var labels: [String]; var s: [Serie]; var fmt: (Double) -> String; var h: CGFloat = 200; @State private var sel: Double?; @State private var on = Demo.freeze
    private var i: Int? { sel.map { min(max(Int($0.rounded()), 0), labels.count - 1) } }
    private var range: (lo: Double, hi: Double) {
        let all = s.flatMap(\.v), hi: Double = all.max() ?? 1, lo: Double = all.min() ?? 0, pad: Double = max((hi - lo) * 0.18, max(hi * 0.04, 0.5))
        return (lo < hi * 0.35 ? 0 : max(0, lo - pad), hi + pad)
    }
    @ChartContentBuilder private func area(_ q: Serie, _ n: Int, _ v: Double, _ base: Double) -> some ChartContent {
        let c: Color = C.series[q.id], g = LinearGradient(colors: [c.opacity(0.32), c.opacity(0)], startPoint: .top, endPoint: .bottom)
        AreaMark(x: .value("x", Double(n)), yStart: .value("b", base), yEnd: .value("y", v)).interpolationMethod(.monotone).foregroundStyle(g)
    }
    @ChartContentBuilder private func line(_ q: Serie, _ n: Int, _ v: Double) -> some ChartContent {
        LineMark(x: .value("x", Double(n)), y: .value("y", v), series: .value("s", q.id)).interpolationMethod(.monotone).lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round)).foregroundStyle(C.series[q.id])
    }
    @ChartContentBuilder private func dot(_ q: Serie, _ n: Int, _ v: Double) -> some ChartContent {
        let size: CGFloat = n == i ? 90 : 42
        PointMark(x: .value("x", Double(n)), y: .value("y", v)).symbolSize(size).foregroundStyle(C.series[q.id])
    }
    @ChartContentBuilder private func serie(_ q: Serie, _ base: Double) -> some ChartContent {
        ForEach(Array(q.v.enumerated()), id: \.offset) { n, v in
            if s.count == 1 { area(q, n, v, base) }
            line(q, n, v)
            if q.v.count <= 14 || n == q.v.count - 1 || n == i { dot(q, n, v) }
        }
    }
    private func tip(_ i: Int) -> Tip { let l: [String] = s.compactMap { q in q.v.indices.contains(i) ? (s.count > 1 ? q.name + " " : "") + fmt(q.v[i]) : nil }; return Tip(v: l.joined(separator: "\n"), l: labels[i]) }
    @ChartContentBuilder private func mark(_ i: Int) -> some ChartContent {
        RuleMark(x: .value("x", Double(i))).foregroundStyle(C.dim.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3])).annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) { tip(i) }
    }
    private func chart(_ base: Double) -> some View { Chart { ForEach(s) { q in serie(q, base) }; if let i { mark(i) } } }
    private var reveal: some View { GeometryReader { g in Rectangle().frame(width: on ? g.size.width : 0) }.environment(\.layoutDirection, .leftToRight) }
    private var legend: some View { Flow(gap: 12) { ForEach(s) { q in HStack(spacing: 6) { Circle().fill(C.series[q.id]).frame(width: 9, height: 9); Text(q.name).ui(12, .m) } } } }
    var body: some View {
        let r = range, one = labels.count == 1, x0: Double = one ? -0.5 : -0.15, x1: Double = Double(max(labels.count - 1, 0)) + (one ? 0.5 : 0.15)
        VStack(alignment: .leading, spacing: 8) {
            chart(r.lo).chartXScale(domain: x0...x1).chartYScale(domain: r.lo...r.hi).chartXSelection(value: $sel).modifier(Axis(n: labels.count, labels: labels, tick: short, line: true)).chartLegend(.hidden).frame(height: h)
                .mask(alignment: .leading) { reveal }
                .onAppear { withAnimation(.easeOut(duration: 0.8).delay(0.15)) { on = true } }.sensoryFeedback(.selection, trigger: i)
            if s.count > 1 { legend }
        }
    }
}
/// Six muscle groups now and in the period before.
struct Hex: Shape { var v: [Double]; var f: Double; var animatableData: Double { get { f } set { f = newValue } }
    func path(in r: CGRect) -> Path {
        var p = Path()
        for (i, x) in v.enumerated() { let a: Double = Double(i) / Double(v.count) * 2 * Double.pi - Double.pi / 2, d: Double = Double(r.width) / 2 * x * f, q = CGPoint(x: Double(r.midX) + cos(a) * d, y: Double(r.midY) + sin(a) * d); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }
        p.closeSubpath(); return p
    }
}
struct Radar: View {
    var now: [String: Double]; var prev: [String: Double]; var nowL: String; var prevL: String; @State private var on = Demo.freeze
    private let S: CGFloat = 200, g: [String] = muscleGroups.map(\.id)
    private func label(_ i: Int, _ k: String) -> some View {
        let r: Double = Double(i) / 6 * 2 * Double.pi - Double.pi / 2, x = CGFloat(cos(r)) * (S / 2 + 34), y = CGFloat(sin(r)) * (S / 2 + 22)
        return VStack(spacing: 0) { Text(groupName(k)).ui(12, .m); Text(trim(rnd(now[k] ?? 0, 1))).num(14, C.dim) }.offset(x: x, y: y)
    }
    private func shape(_ m: [String: Double], _ top: Double, _ c: Color, _ fill: Double, _ st: StrokeStyle) -> some View { let v: [Double] = g.map { (m[$0] ?? 0) / top }, s = Hex(v: v, f: on ? 1 : 0); return ZStack { s.fill(c.opacity(fill)); s.stroke(c, style: st) } }
    private var grid: some View { ForEach([0.25, 0.5, 0.75, 1], id: \.self) { f in Hex(v: [1, 1, 1, 1, 1, 1], f: f).stroke(C.line, lineWidth: 1) } }
    var body: some View {
        let vals: [Double] = g.flatMap { [now[$0] ?? 0, prev[$0] ?? 0] }, top: Double = max(vals.max() ?? 0, 0.001)
        VStack(spacing: 10) {
            ZStack {
                grid
                shape(prev, top, C.series[1], 0.16, StrokeStyle(lineWidth: 2, dash: [5, 4]))
                shape(now, top, C.accent, 0.28, StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                ForEach(Array(g.enumerated()), id: \.offset) { i, k in label(i, k) }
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
        VStack(alignment: .leading, spacing: 8) { if title { Text(verbatim: "\(monthName(monthOf(month))) \(String(yearOf(month)))").ui(17, .s) }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 6) {
                ForEach(0..<7, id: \.self) { Text(dayShort(($0 + f) % 7)).ui(11, .m, C.dim) }; ForEach(50..<(50 + off), id: \.self) { _ in Color.clear.frame(height: 1) }
                ForEach(100..<(100 + n), id: \.self) { q in let i = q - 100, d = addDays(month, i), k = dayKey(d), on = has.contains(k), later = d > now
                    Button { tap?(d, on) } label: { Text(verbatim: "\(i + 1)").num(17, on ? C.on : later ? C.dim.opacity(0.45) : C.text).frame(width: 38, height: 38).background { if on { Circle().fill(C.accent) } else if k == today { Circle().strokeBorder(C.accent, lineWidth: 2) } }.contentShape(Circle()) }.buttonStyle(Press(scale: 0.85)).disabled(tap == nil || later).accessibilityLabel("\(i + 1) \(monthName(monthOf(d)))\(on ? ", " + t("تمرّنت", "trained") : "")") }
            } }
    }
}
/// Periods of 30 days, 3 months, a year, or everything (0).
struct Period: View { @Binding var v: Int; var body: some View { Seg($v, [(30, t("30 يوم", "30 days")), (90, t("3 شهور", "3 months")), (365, t("سنة", "Year")), (0, t("الكل", "All"))]) } }
func since(_ n: Int) -> Double { n == 0 ? 0 : nowMs() - Double(n) * 864e5 }
