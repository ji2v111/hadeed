import SwiftUI

/// Chooses exercises for a workout or routine. Has its own pages for details and for creating one.
struct PickerSheet: View { var single = false; var done: ([String]) -> Void; @State private var go = Router(); @Environment(\.dismiss) private var out
    var body: some View { NavigationStack(path: $go.path) { Picker_(single: single) { done($0); out() }.toolbar { ToolbarItem(placement: .cancellationAction) { Button { out() } label: { Image(systemName: "xmark") }.accessibilityLabel(t("إغلاق", "Close")) } }.routes() }.environment(go).presentationCornerRadius(32).environment(\.layoutDirection, isAr ? .rightToLeft : .leftToRight) } }
/// The library: recent first, then your own, then popular, then everything.
struct Picker_: View {
    var single = false; var done: (([String]) -> Void)? = nil
    private let st = Store.shared; @Environment(Router.self) private var go; @State private var q = ""; @State private var eq: String?; @State private var mu: String?; @State private var sel: [String] = []; @FocusState private var typing: Bool
    private struct Part: Identifiable { var id: String; var l: [Exercise] }
    private static var keys: [String: String] = [:]
    private func key(_ e: Exercise) -> String { if e.custom != true, let k = Self.keys[e.id] { return k }; let k = searchKey("\(e.name) \(e.ar ?? "") \(e.eq) \(equipName(e.eq)) \(muscleName(e.m))"); if e.custom != true { Self.keys[e.id] = k }; return k }
    private func parts(_ counts: [String: Int], _ recent: [String]) -> [Part] {
        let w = searchKey(q).split(separator: " ").map(String.init), all = st.custom.values.sorted { $0.name < $1.name } + Library.all, ok = all.filter { e in (eq == nil || e.eq == eq) && (mu == nil || e.m == mu) && (w.isEmpty || { let k = key(e); return w.allSatisfy(k.contains) }()) }, by = Dictionary(ok.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }), r = recent.prefix(12).compactMap { by[$0] }, rs = Set(r.map(\.id))
        return [Part(id: t("الأخيرة", "Recent Exercises"), l: r), Part(id: t("تماريني الخاصة", "My Exercises"), l: ok.filter { $0.custom == true && !rs.contains($0.id) }), Part(id: t("الشائعة", "Popular Exercises"), l: ok.filter { $0.custom != true && $0.pop != nil && !rs.contains($0.id) }), Part(id: t("كل التمارين", "All Exercises"), l: ok.filter { $0.custom != true && $0.pop == nil && !rs.contains($0.id) })].filter { !$0.l.isEmpty }
    }
    var body: some View {
        var counts: [String: Int] = [:], recent: [String] = []; for w in st.sorted { for i in Set(w.exs.map(\.exId)) { if counts[i] == nil { recent.append(i) }; counts[i, default: 0] += 1 } }; let ps = parts(counts, recent)
        return ScrollView { LazyVStack(alignment: .leading, spacing: 4, pinnedViews: .sectionHeaders) {
            ForEach(ps) { p in Section { ForEach(p.l) { e in row(e, counts[e.id]) } } header: { Text(p.id).ui(13, .s, C.dim).padding(.vertical, 7).padding(.horizontal, 12).background(.ultraThinMaterial, in: Capsule()).padding(.top, 6).accessibilityAddTraits(.isHeader) } }
            if ps.isEmpty { Empty("magnifyingglass", t("ما لقينا هذا التمرين", "No exercise found"), t("تقدر تنشئه بنفسك.", "You can create it yourself.")) { Btn(t("إنشاء تمرين", "Create exercise"), "plus", small: true, wide: false) { go.go(.exerciseEdit(id: nil, from: nil)) } } }
        }.padding(.horizontal, 16).padding(.bottom, 40) }.scrollDismissesKeyboard(.immediately).background { Backdrop() }
            .safeAreaInset(edge: .top, spacing: 0) { VStack(spacing: 10) {
                HStack(spacing: 10) { Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .bold)).foregroundStyle(C.dim); TextField(text: $q) { Text(t("ابحث عن تمرين", "Search exercise")).foregroundStyle(C.dim) }.ui(16).focused($typing).autocorrectionDisabled().submitLabel(.search); if !q.isEmpty { Button { q = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(C.dim) }.accessibilityLabel(t("مسح", "Clear")) } }.padding(.horizontal, 14).frame(height: 48).background(C.card, in: Capsule()).overlay(Capsule().strokeBorder(typing ? C.accent : C.line, lineWidth: typing ? 2 : 1))
                HStack { filter(t("كل المعدات", "All Equipment"), "dumbbell", allEquip, equipName, $eq); filter(t("كل العضلات", "All Muscles"), "figure.arms.open", allMuscles, muscleName, $mu) }
            }.padding(.horizontal, 16).padding(.bottom, 10).padding(.top, 4).background { Rectangle().fill(.ultraThinMaterial).overlay(C.bg.opacity(0.4)).ignoresSafeArea() } }
            .safeAreaInset(edge: .bottom) { if !sel.isEmpty { Btn(t("أضف \(cnt(sel.count, .ex))", "Add \(cnt(sel.count, .ex))")) { done?(sel) }.padding(.horizontal, 16).padding(.bottom, 8).transition(.move(edge: .bottom).combined(with: .opacity)) } }
            .navigationTitle(done == nil ? t("التمارين", "Exercises") : single ? t("استبدال التمرين", "Replace Exercise") : t("أضف تمرين", "Add Exercise")).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .primaryAction) { Button(t("إنشاء", "Create")) { go.go(.exerciseEdit(id: nil, from: nil)) }.font(.ui(16, .s)) } }
    }
    private func filter(_ all: String, _ icon: String, _ o: [String], _ name: @escaping (String) -> String, _ v: Binding<String?>) -> some View { Menu { Pick(t: all, on: v.wrappedValue == nil) { v.wrappedValue = nil }; ForEach(o, id: \.self) { x in Pick(t: name(x), on: v.wrappedValue == x) { v.wrappedValue = x } } } label: { HStack(spacing: 7) { Image(systemName: icon).font(.system(size: 13, weight: .bold)); Text(v.wrappedValue.map(name) ?? all).font(.ui(14, .m)).lineLimit(1); Image(systemName: "chevron.down").font(.system(size: 10, weight: .black)) }.foregroundStyle(v.wrappedValue == nil ? C.text : C.on).frame(maxWidth: .infinity, minHeight: 40).background(v.wrappedValue == nil ? C.raised : C.accent, in: Capsule()) } }
    private func row(_ e: Exercise, _ n: Int?) -> some View { let k = sel.firstIndex(of: e.id)
        return HStack(spacing: 0) { Button { if let done { if single { done([e.id]) } else { withAnimation(.pop) { if let k { sel.remove(at: k) } else { sel.append(e.id) } } } } else { go.go(.exercise(e.id)) } } label: { HStack(spacing: 12) { Thumb(ex: e, size: 62); VStack(alignment: .leading, spacing: 1) { Text(exName(e)).ui(16, .m).lineLimit(2); Text(exSub(e)).ui(12, .r, C.dim).lineLimit(1) }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading); if let n { Text(verbatim: "\(n)×").num(14, C.dim) }
            if let k { Text(verbatim: "\(k + 1)").num(16, C.on).frame(width: 30, height: 30).background(C.accent, in: Circle()).transition(.scale) } }.contentShape(Rectangle()) }.buttonStyle(Press(scale: 0.98)).accessibilityAddTraits(k != nil ? .isSelected : [])
            if done != nil && k == nil { IconBtn(n: "info.circle", label: t("تفاصيل", "Details"), c: C.dim) { go.go(.exercise(e.id)) } } }
            .padding(6).background(k != nil ? C.raised : .clear, in: RoundedRectangle(cornerRadius: 22, style: .continuous)) }
}
