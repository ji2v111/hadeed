import SwiftUI

/* ---------- motion ---------- */
struct Press: ButtonStyle { var scale = 0.96; func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? scale : 1).opacity(c.isPressed ? 0.9 : 1).animation(.spring(response: 0.25, dampingFraction: 0.65), value: c.isPressed).sensoryFeedback(.selection, trigger: c.isPressed) { _, n in n } } }
/// Rises into place, a beat after the one before it.
private struct Appear: ViewModifier {
    var i: Int; @State private var on = Demo.freeze; @Environment(\.accessibilityReduceMotion) private var calm
    func body(content: Content) -> some View { content.opacity(on ? 1 : 0).offset(y: on || calm ? 0 : 26).scaleEffect(on || calm ? 1 : 0.97, anchor: .top).onAppear { withAnimation(.soft.delay(Double(min(i, 8)) * 0.045)) { on = true } } }
}
extension View {
    func appear(_ i: Int = 0) -> some View { modifier(Appear(i: i)) }
    /// Cards settle as they enter the screen and sink as they leave.
    func settles() -> some View { scrollTransition(.interactive.threshold(.visible(0.08))) { v, p in v.scaleEffect(p.isIdentity ? 1 : 0.96).opacity(p.isIdentity ? 1 : 0.55) } }
    @ViewBuilder func maybe<V: View>(_ c: Bool, _ f: (Self) -> V) -> some View { if c { f(self) } else { self } }
}
/// Slow light behind every screen.
struct Backdrop: View {
    @State private var go = false; @Environment(\.accessibilityReduceMotion) private var calm; @Environment(\.colorScheme) private var scheme
    var body: some View {
        GeometryReader { g in let w = g.size.width
            ZStack {
                C.bg
                Ellipse().fill(RadialGradient(colors: [C.glow, C.glow.opacity(0)], center: .center, startRadius: 0, endRadius: w * 0.75)).frame(width: w * 1.7, height: w * 1.25).position(x: go ? w * 0.95 : w * 0.25, y: go ? -w * 0.02 : w * 0.12)
                Ellipse().fill(RadialGradient(colors: [C.accent.opacity(scheme == .dark ? 0.17 : 0.2), .clear], center: .center, startRadius: 0, endRadius: w * 0.5)).frame(width: w * 1.1, height: w * 0.9).position(x: go ? w * 0.05 : w * 0.85, y: go ? w * 0.16 : -w * 0.05)
            }
        }.ignoresSafeArea().accessibilityHidden(true).onAppear { guard !calm, !Demo.freeze else { return }; withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) { go = true } }
    }
}

/* ---------- surfaces ---------- */
struct Card<V: View>: View {
    var pad: CGFloat = 16; var i = 0; var spacing: CGFloat = 12; @ViewBuilder var v: V
    var body: some View { VStack(alignment: .leading, spacing: spacing) { v }.padding(pad).frame(maxWidth: .infinity, alignment: .leading).cardBack().appear(i).settles() }
}
extension View {
    func cardBack(_ r: CGFloat = 24) -> some View { background(C.card, in: RoundedRectangle(cornerRadius: r, style: .continuous)).overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(LinearGradient(colors: [C.line.opacity(0.9), C.line.opacity(0.25)], startPoint: .top, endPoint: .bottom), lineWidth: 1)) }
    func well(_ r: CGFloat = 14) -> some View { background(C.raised, in: RoundedRectangle(cornerRadius: r, style: .continuous)) }
}
struct Head<R: View>: View { var title: String; @ViewBuilder var right: R; init(_ t: String, @ViewBuilder right: () -> R = { EmptyView() }) { title = t; self.right = right() }; var body: some View { HStack { Text(title).ui(20, .b).accessibilityAddTraits(.isHeader); Spacer(); right }.padding(.top, 10) } }
struct Line: View { var body: some View { Rectangle().fill(C.line.opacity(0.7)).frame(height: 1) } }

/* ---------- controls ---------- */
struct Btn: View {
    enum Kind { case main, soft, ghost, danger }
    var title: String; var icon: String? = nil; var kind = Kind.main; var small = false; var wide = true; var busy = false; var go: () -> Void
    init(_ t: String, _ icon: String? = nil, _ kind: Kind = .main, small: Bool = false, wide: Bool = true, busy: Bool = false, go: @escaping () -> Void) { title = t; self.icon = icon; self.kind = kind; self.small = small; self.wide = wide; self.busy = busy; self.go = go }
    @Environment(\.isEnabled) private var on
    var body: some View {
        Button(action: go) {
            HStack(spacing: 8) { if busy { ProgressView().tint(fg) } else if let icon { Image(systemName: icon).font(.system(size: small ? 14 : 17, weight: .bold)) }; if !title.isEmpty { Text(title).font(.ui(small ? 14 : 17, .s)).lineLimit(1).minimumScaleFactor(0.8) } }
                .foregroundStyle(fg).padding(.horizontal, small ? 14 : 20).frame(maxWidth: wide ? .infinity : nil, minHeight: small ? 40 : 54)
                .background { let s = Capsule(); switch kind { case .main: s.fill(C.accent).overlay(s.strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom), lineWidth: 1)); case .soft: s.fill(C.raised).overlay(s.strokeBorder(C.line.opacity(0.7))); case .danger: s.fill(C.red.opacity(0.13)); case .ghost: s.fill(.clear) } }
                .contentShape(Capsule())
        }.buttonStyle(Press()).opacity(on ? 1 : 0.45)
    }
    private var fg: Color { switch kind { case .main: return C.on; case .soft: return C.text; case .danger: return C.red; case .ghost: return C.accentText } }
}
struct IconBtn: View {
    var n: String; var label: String; var c = C.text; var size: CGFloat = 19; var bg = false; var go: () -> Void
    var body: some View { Button(action: go) { IconFace(n: n, c: c, size: size, bg: bg) }.buttonStyle(Press(scale: 0.88)).accessibilityLabel(label) }
}
struct IconFace: View { var n: String; var c = C.text; var size: CGFloat = 19; var bg = false; var body: some View { Image(systemName: n).font(.system(size: size, weight: .semibold)).foregroundStyle(c).frame(width: 44, height: 44).background { if bg { Circle().fill(C.raised) } }.contentShape(Rectangle()) } }
/// The three dots.
struct More<M: View>: View { var label: String; var c = C.dim; @ViewBuilder var m: M; init(_ l: String, c: Color = C.dim, @ViewBuilder m: () -> M) { label = l; self.c = c; self.m = m() }; var body: some View { Menu { m } label: { IconFace(n: "ellipsis", c: c) }.accessibilityLabel(label) } }
struct Act: View { var t: String; var i: String; var sub: String? = nil; var danger = false; var go: () -> Void; init(_ t: String, _ i: String, sub: String? = nil, danger: Bool = false, go: @escaping () -> Void) { self.t = t; self.i = i; self.sub = sub; self.danger = danger; self.go = go }; var body: some View { Button(role: danger ? .destructive : nil, action: go) { Text(t); if let sub { Text(sub) }; Image(systemName: i) } } }
/// One choice in a menu, ticked when selected.
struct Pick: View { var t: String; var sub: String? = nil; var on: Bool; var go: () -> Void; var body: some View { Button(action: go) { Text(t); if let sub { Text(sub) }; if on { Image(systemName: "checkmark") } } } }

struct ChipFace: View { var t: String; var on = false; var icon: String? = nil; var body: some View { HStack(spacing: 6) { if let icon { Image(systemName: icon).font(.system(size: 12, weight: .bold)) }; Text(t).font(.ui(14, .m)).lineLimit(1) }.foregroundStyle(on ? C.on : C.text).padding(.horizontal, 14).frame(minHeight: 38).background(on ? C.accent : C.raised, in: Capsule()).overlay(Capsule().strokeBorder(on ? .clear : C.line.opacity(0.7))).contentShape(Capsule()) } }
struct Chip: View { var t: String; var on = false; var icon: String? = nil; var go: () -> Void; init(_ t: String, _ on: Bool = false, icon: String? = nil, go: @escaping () -> Void) { self.t = t; self.on = on; self.icon = icon; self.go = go }; var body: some View { Button { withAnimation(.pop) { go() } } label: { ChipFace(t: t, on: on, icon: icon) }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : []) } }
struct Seg<T: Hashable>: View {
    @Binding var v: T; var o: [(T, String)]; @Namespace private var ns
    init(_ v: Binding<T>, _ o: [(T, String)]) { _v = v; self.o = o }
    var body: some View { HStack(spacing: 0) { ForEach(o, id: \.0) { x in let on = x.0 == v
        Button { withAnimation(.pop) { v = x.0 } } label: { Text(x.1).font(.ui(14, on ? .s : .m)).lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(on ? C.on : C.dim).frame(maxWidth: .infinity, minHeight: 38).background { if on { Capsule().fill(C.accent).matchedGeometryEffect(id: "s", in: ns) } }.contentShape(Capsule()) }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : []) } }.padding(4).background(C.raised, in: Capsule()).sensoryFeedback(.selection, trigger: v) }
}
struct Field: View {
    var ph: String; @Binding var v: String; var size: CGFloat = 16; var w = Wt.r; var lines: ClosedRange<Int>? = nil; var keys = UIKeyboardType.default
    init(_ ph: String, _ v: Binding<String>, size: CGFloat = 16, w: Wt = .r, lines: ClosedRange<Int>? = nil, keys: UIKeyboardType = .default) { self.ph = ph; _v = v; self.size = size; self.w = w; self.lines = lines; self.keys = keys }
    @FocusState private var f: Bool
    var body: some View { Group { if let lines { TextField(text: $v, axis: .vertical) { Text(ph).foregroundStyle(C.dim) }.lineLimit(lines) } else { TextField(text: $v) { Text(ph).foregroundStyle(C.dim) } } }.ui(size, w).keyboardType(keys).focused($f).tint(C.accentText).padding(.horizontal, 16).padding(.vertical, 14).background(C.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(f ? C.accent : C.line, lineWidth: f ? 2 : 1)).animation(.easeOut(duration: 0.18), value: f).accessibilityLabel(ph).onTapGesture { f = true } }
}
/// One line in a settings list.
struct Item<R: View>: View {
    var icon: String? = nil; var t: String; var sub: String? = nil; var danger = false; var last = false; var chevron = true; @ViewBuilder var right: R; var go: (() -> Void)? = nil
    init(_ t: String, icon: String? = nil, sub: String? = nil, danger: Bool = false, last: Bool = false, chevron: Bool = true, @ViewBuilder right: () -> R = { EmptyView() }, go: (() -> Void)? = nil) { self.t = t; self.icon = icon; self.sub = sub; self.danger = danger; self.last = last; self.chevron = chevron; self.right = right(); self.go = go }
    var body: some View {
        VStack(spacing: 0) {
            if let go { Button(action: go) { face }.buttonStyle(Press(scale: 0.98)) } else { face }
            if !last { Line().padding(.leading, icon == nil ? 0 : 46) }
        }
    }
    private var face: some View { HStack(spacing: 12) { if let icon { Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(danger ? C.red : C.accentText).frame(width: 34, height: 34).background(danger ? C.red.opacity(0.13) : C.soft, in: RoundedRectangle(cornerRadius: 11, style: .continuous)) }
        VStack(alignment: .leading, spacing: 1) { Text(t).ui(16, .m, danger ? C.red : C.text); if let sub { Text(sub).ui(13, .r, C.dim) } }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading); right; if go != nil && chevron { Image(systemName: "chevron.forward").font(.system(size: 13, weight: .bold)).foregroundStyle(C.dim.opacity(0.7)) } }.padding(.vertical, 11).frame(minHeight: 56).contentShape(Rectangle()) }
}
/// A line whose tap opens a menu.
struct MenuItem<M: View>: View { var icon: String? = nil; var t: String; var sub: String; var last = false; @ViewBuilder var m: M; var body: some View { VStack(spacing: 0) { Menu { m } label: { HStack(spacing: 12) { if let icon { Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(C.accentText).frame(width: 34, height: 34).background(C.soft, in: RoundedRectangle(cornerRadius: 11, style: .continuous)) }; VStack(alignment: .leading, spacing: 1) { Text(t).ui(16, .m); Text(sub).ui(13, .r, C.dim) }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading); Image(systemName: "chevron.up.chevron.down").font(.system(size: 12, weight: .bold)).foregroundStyle(C.dim) }.padding(.vertical, 11).frame(minHeight: 56).contentShape(Rectangle()) }; if !last { Line().padding(.leading, icon == nil ? 0 : 46) } } } }
struct Switch: View { var t: String; var sub: String? = nil; @Binding var v: Bool; var last = false; init(_ t: String, sub: String? = nil, _ v: Binding<Bool>, last: Bool = false) { self.t = t; self.sub = sub; _v = v; self.last = last }; var body: some View { VStack(spacing: 0) { Toggle(isOn: $v) { VStack(alignment: .leading, spacing: 1) { Text(t).ui(16, .m); if let sub { Text(sub).ui(13, .r, C.dim) } } }.tint(C.accent).padding(.vertical, 11).frame(minHeight: 56); if !last { Line() } }.sensoryFeedback(.selection, trigger: v) } }

/* ---------- information ---------- */
struct Empty<V: View>: View {
    var ex: String? = nil; var icon: String; var t: String; var sub: String? = nil; @ViewBuilder var v: V
    init(_ icon: String, _ t: String, _ sub: String? = nil, ex: String? = nil, @ViewBuilder v: () -> V = { EmptyView() }) { self.icon = icon; self.t = t; self.sub = sub; self.ex = ex; self.v = v() }
    var body: some View { VStack(spacing: 10) { if let ex, let e = Library.byName[ex] { Stage(ex: e, height: 190).padding(.bottom, 4) } else { Image(systemName: icon).font(.system(size: 34, weight: .semibold)).foregroundStyle(C.accentText).frame(width: 84, height: 84).background(C.soft, in: Circle()) }; Text(t).ui(18, .s); if let sub { Text(sub).ui(14, .r, C.dim) }; v }.multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 20).appear() }
}
/// A number that rolls to its value.
struct Count: View { var to: Double; var size: CGFloat = 30; var c = C.text; var fmt: (Double) -> String = { nf($0.rounded()) }; @State private var v = 0.0; var body: some View { Text(fmt(Demo.freeze ? to : v)).num(size, c, .heavy).contentTransition(.numericText(value: v)).onAppear { withAnimation(.easeOut(duration: 0.8).delay(0.12)) { v = to } }.onChange(of: to) { withAnimation(.pop) { v = to } } } }
struct Stat: View { var l: String; var v: String; var size: CGFloat = 26; var c = C.text; var body: some View { VStack(alignment: .leading, spacing: 0) { Text(v).num(size, c, .heavy).lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText()); Text(l).ui(12, .m, C.dim).lineLimit(1).minimumScaleFactor(0.8) }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine) } }
struct Ring<V: View>: View { var p: Double; var w: CGFloat = 8; var c = C.accent; @ViewBuilder var v: V; var body: some View { ZStack { Circle().inset(by: w / 2).stroke(C.ring, lineWidth: w); Circle().inset(by: w / 2).trim(from: 0, to: max(0, min(1, p))).stroke(c, style: StrokeStyle(lineWidth: w, lineCap: .round)).rotationEffect(.degrees(-90)).animation(.linear(duration: 0.3), value: p); v } } }
struct HBar: View { var l: String; var v: Double; var top: Double; var text: String; var i = 0; var c = C.accent; var go: (() -> Void)? = nil; @State private var on = Demo.freeze
    var body: some View { let f = VStack(spacing: 6) { HStack { Text(l).ui(15, .m).lineLimit(1); Spacer(); Text(text).num(16, C.dim) }; GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(C.ring); Capsule().fill(c).frame(width: max(7, g.size.width * (on ? v / max(top, 0.001) : 0))) } }.frame(height: 7) }.padding(.vertical, 5).contentShape(Rectangle()).onAppear { withAnimation(.soft.delay(Double(i) * 0.05)) { on = true } }
        if let go { Button(action: go) { f }.buttonStyle(Press(scale: 0.98)) } else { f.accessibilityElement(children: .combine) } } }
struct DayDots: View { var days: [Date]; var has: Set<String>; var body: some View { let today = dayKey(Date()); HStack(spacing: 4) { ForEach(days, id: \.self) { d in let k = dayKey(d), on = has.contains(k); VStack(spacing: 5) { Text(dayShort(weekday(d))).ui(11, .m, k == today ? C.text : C.dim); ZStack { Circle().fill(on ? C.accent : C.raised); if on { Image(systemName: "checkmark").font(.system(size: 13, weight: .black)).foregroundStyle(C.on) } else { Text(verbatim: "\(dayOf(d))").num(15, k == today ? C.text : C.dim) }; if k == today && !on { Circle().strokeBorder(C.accent, lineWidth: 2) } }.frame(width: 36, height: 36) }.frame(maxWidth: .infinity).accessibilityElement(children: .ignore).accessibilityLabel("\(dayName(weekday(d))) \(on ? t("تمرّنت", "trained") : "")") } } } }
/// Wraps its children like words.
struct Flow: Layout {
    var gap: CGFloat = 8
    private func rows(_ w: CGFloat, _ s: Subviews) -> [[(Int, CGSize)]] { var o: [[(Int, CGSize)]] = [[]], x: CGFloat = 0; for i in s.indices { let z = s[i].sizeThatFits(.unspecified); if x + z.width > w, !o[o.count - 1].isEmpty { o.append([]); x = 0 }; o[o.count - 1].append((i, z)); x += z.width + gap }; return o }
    func sizeThatFits(proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) -> CGSize { let w = p.width ?? 320, r = rows(w, s); return CGSize(width: w, height: r.map { $0.map(\.1.height).max() ?? 0 }.reduce(0, +) + gap * CGFloat(max(0, r.count - 1))) }
    func placeSubviews(in b: CGRect, proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) { var y = b.minY; for r in rows(b.width, s) { var x = b.minX; let h = r.map(\.1.height).max() ?? 0; for (i, z) in r { s[i].place(at: CGPoint(x: x, y: y + (h - z.height) / 2), proposal: ProposedViewSize(z)); x += z.width + gap }; y += h + gap } }
}

/* ---------- pages ---------- */
struct Page<V: View, B: View>: View {
    var title: String; var large = true; var spacing: CGFloat = 14; @ViewBuilder var v: V; @ViewBuilder var bar: B
    init(_ t: String, large: Bool = true, spacing: CGFloat = 14, @ViewBuilder v: () -> V, @ViewBuilder bar: () -> B = { EmptyView() }) { title = t; self.large = large; self.spacing = spacing; self.v = v(); self.bar = bar() }
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: spacing) { v }.padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 28) }
            .scrollDismissesKeyboard(.interactively).defaultScrollAnchor(Demo.bottom ? .bottom : nil).background { Backdrop() }.navigationTitle(title).navigationBarTitleDisplayMode(large ? .large : .inline)
            .safeAreaInset(edge: .bottom, spacing: 0) { if B.self != EmptyView.self { bar.padding(.horizontal, 16).padding(.vertical, 10).background(LinearGradient(colors: [C.bg.opacity(0), C.bg], startPoint: .top, endPoint: .center).ignoresSafeArea()) } }
    }
}
/// The body of a bottom sheet, as tall as its content.
struct SheetBody<V: View>: View { var title: String; var spacing: CGFloat = 16; @ViewBuilder var v: V; @State private var h: CGFloat = 420; init(_ t: String, spacing: CGFloat = 16, @ViewBuilder v: () -> V) { title = t; self.spacing = spacing; self.v = v() }
    var body: some View { ScrollView { VStack(alignment: .leading, spacing: spacing) { if !title.isEmpty { Text(title).ui(22, .b).accessibilityAddTraits(.isHeader) }; v }.padding(.horizontal, 20).padding(.top, 26).padding(.bottom, 16).background(GeometryReader { g in Color.clear.onAppear { h = g.size.height }.onChange(of: g.size.height) { _, n in h = n } }) }.scrollBounceBehavior(.basedOnSize).presentationDetents([.height(min(h, 760))]).presentationDragIndicator(.visible).presentationCornerRadius(32).presentationBackground(C.card) } }
/// A drag-to-reorder list for a sheet.
struct Reorder<T: Identifiable>: View { var title: String; @State var l: [T]; var name: (T) -> String; var done: ([T]) -> Void; @Environment(\.dismiss) private var out
    var body: some View { NavigationStack { List { ForEach(l) { x in Text(name(x)).ui(16, .m).listRowBackground(C.raised) }.onMove { l.move(fromOffsets: $0, toOffset: $1) } }.environment(\.editMode, .constant(.active)).scrollContentBackground(.hidden).background(C.card).navigationTitle(title).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button(t("تم", "Done")) { done(l); out() }.font(.ui(16, .s)) } } }.presentationDetents([.medium, .large]).presentationCornerRadius(32) } }
