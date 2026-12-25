import SwiftUI
import AVKit
import PhotosUI

struct WorkoutMenu: View {
    var w: Workout; var share: () -> Void; var after: () -> Void = {}; private let st = Store.shared; @Environment(Router.self) private var go
    var body: some View {
        Act(t("مشاركة التمرين", "Share Workout"), "square.and.arrow.up", go: share); Act(t("حفظ كروتين", "Save as Routine"), "list.clipboard") { Draft.from(w, go) }; Act(t("نسخ التمرين", "Copy Workout"), "plus.square.on.square", sub: t("يبدأ تمرين جديد بنفس المحتوى", "Starts a new workout with the same content")) { Go.copy(w) }; Act(t("تعديل التمرين", "Edit Workout"), "pencil") { go.go(.save(w.id)) }; Divider()
        Act(t("حذف التمرين", "Delete Workout"), "trash", danger: true) { Task { if await Ask.confirm(t("حذف التمرين؟", "Delete workout?"), t("ينحذف من سجلك وإحصائياتك نهائياً.", "It is removed from your history and statistics for good."), t("حذف", "Delete"), danger: true) { after(); withAnimation(.soft) { st.del(.workouts, w.id) }; Toast.show(t("انحذف", "Deleted")) } } }
    }
}
struct WCard: View {
    var w: Workout; var i = 0; private let st = Store.shared; @Environment(Router.self) private var go; @State private var share = false
    var body: some View {
        let T = st.total(w), pr = st.records.byWorkout[w.id]?.count ?? 0
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) { Button { go.go(.workout(w.id)) } label: { VStack(alignment: .leading, spacing: 0) { Text(w.title).ui(20, .b).lineLimit(1); HStack(spacing: 5) { if w.isPrivate == true { Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(C.dim) }; Text(ago(w.start)).ui(13, .r, C.dim) } }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(Press(scale: 0.98)); More(t("خيارات", "Options")) { WorkoutMenu(w: w) { share = true } } }
            Button { go.go(.workout(w.id)) } label: { VStack(alignment: .leading, spacing: 12) {
                if let d = w.desc { Text(d).ui(15).lineLimit(2) }
                HStack { Stat(l: t("المدة", "Time"), v: human(w.dur), size: 22); Stat(l: t("الحجم", "Volume"), v: volText(T.vol), size: 22); if pr > 0 { VStack(alignment: .leading, spacing: 0) { HStack(spacing: 4) { Image(systemName: "medal.fill").font(.system(size: 15)).foregroundStyle(C.accent); Text(verbatim: "\(pr)").num(22, C.text, .heavy) }; Text(t("أرقام قياسية", "Records")).ui(12, .m, C.dim).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading) } }
                HStack(alignment: .center, spacing: 8) { VStack(alignment: .leading, spacing: 7) { ForEach(w.exs.prefix(3)) { e in HStack(spacing: 9) { Thumb(ex: st.ex(e.exId), size: 38); Text(verbatim: "\(e.sets.count)×").num(15, C.dim); Text(exName(st.ex(e.exId))).ui(14, .m).lineLimit(1) } }; if w.exs.count > 3 { Text(w.exs.count == 4 ? t("+ تمرين واحد", "+ 1 more exercise") : t("+ \(cnt(w.exs.count - 3, .ex))", "+ \(w.exs.count - 3) more exercises")).ui(13, .r, C.dim) } }.frame(maxWidth: .infinity, alignment: .leading); BodyMap(m: muscleSets([w.exs], st.exMap)).frame(width: 108) }
            }.multilineTextAlignment(.leading).contentShape(Rectangle()) }.buttonStyle(Press(scale: 0.985))
            if let m = w.media, !m.isEmpty { MediaRow(m: m, size: 170) }
        }.padding(16).cardBack().appear(i).settles().sheet(isPresented: $share) { ShareSheet(w: w) }
    }
}
struct SetLines: View { var e: WEx; var ex: Exercise; var prs: [String: [PRHit]] = [:]
    var body: some View { VStack(spacing: 0) { ForEach(Array(e.sets.enumerated()), id: \.element.id) { j, q in HStack(spacing: 10) { Text(setLabel(q.type, workNumber(e.sets, j))).num(17, q.type == .warmup ? C.amber : q.type == .failure ? C.red : q.type == .dropset ? C.blue : C.dim).frame(width: 28); Text(setText(q, ex)).ui(15, .m); if let r = q.rpe { Text(verbatim: "RPE \(trim(r))").num(13, C.dim) }; Spacer(minLength: 0); if let p = prs[q.id]?.first { HStack(spacing: 4) { Image(systemName: "medal.fill").font(.system(size: 12)); Text(p.type.title).font(.ui(11, .s)).lineLimit(1) }.foregroundStyle(C.accentText) } }.frame(minHeight: 36) } } } }
struct WorkoutPage: View {
    var id: String; private let st = Store.shared; @Environment(Router.self) private var go; @State private var share = Demo.screen == "share"
    var body: some View {
        if let w = st.workouts[id] {
            let T = st.total(w), R = st.records, mm = muscleSets([w.exs], st.exMap, st.settings.countWarmups), tot = max(mm.values.reduce(0, +), 0.001), top = mm.sorted { ($0.value, $0.key) > ($1.value, $1.key) }
            Page(w.title) {
                HStack(spacing: 6) { if w.isPrivate == true { Image(systemName: "lock.fill").font(.system(size: 12)).foregroundStyle(C.dim) }; Text(dateText(w.date) + t("، ", ", ") + timeText(w.date)).ui(15, .r, C.dim) }; if let d = w.desc { Text(d).ui(16) }
                Card(i: 0) { HStack { Stat(l: t("المدة", "Time"), v: human(w.dur), size: 30); Stat(l: t("الحجم", "Volume"), v: volText(T.vol), size: 30) }; HStack { Stat(l: t("المجموعات", "Sets"), v: "\(T.sets)", size: 30); Stat(l: t("أرقام قياسية", "Records"), v: "\(R.byWorkout[id]?.count ?? 0)", size: 30) } }
                if let m = w.media, !m.isEmpty { MediaRow(m: m, size: 240) }
                Card(i: 1) { Text(t("توزيع العضلات", "Muscle split")).ui(19, .b); BodyMap(m: mm).frame(height: 230).frame(maxWidth: .infinity); ForEach(Array(top.prefix(6).enumerated()), id: \.element.key) { i, x in HBar(l: muscleName(x.key), v: x.value, top: top[0].value, text: "\(Int((x.value / tot * 100).rounded()))%", i: i) } }
                ForEach(Array(w.exs.enumerated()), id: \.element.id) { i, e in Card(i: i + 2) { ExHead(e: e); if let n = e.note { Text(n).ui(14) }; Line(); if let ex = st.ex(e.exId) { SetLines(e: e, ex: ex, prs: R.bySet) } } }
            }.toolbar { ToolbarItemGroup(placement: .primaryAction) { Button { share = true } label: { Image(systemName: "square.and.arrow.up") }.accessibilityLabel(t("مشاركة", "Share")); Menu { WorkoutMenu(w: w, share: { share = true }, after: go.back) } label: { Image(systemName: "ellipsis") }.accessibilityLabel(t("خيارات", "Options")) } }.sheet(isPresented: $share) { ShareSheet(w: w) }
        } else { Page(t("التمرين غير موجود", "Workout not found")) {} }
    }
}
struct ExHead: View { var e: WEx; var sub: String? = nil; @Environment(Router.self) private var go
    var body: some View { let ex = Store.shared.ex(e.exId); Button { if ex != nil { go.go(.exercise(e.exId)) } } label: { HStack(spacing: 12) { Thumb(ex: ex, size: 58); VStack(alignment: .leading, spacing: 1) { if let s = e.ss { Text(verbatim: "\(t("سوبرست", "Superset")) \(String(UnicodeScalar(UInt8(65 + s % 26))))").ui(12, .s, C.supersets[s % 6]) }; Text(exName(ex)).ui(17, .s, C.accentText); if let sub { Text(sub).ui(13, .r, C.dim) } }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) }.contentShape(Rectangle()) }.buttonStyle(Press(scale: 0.98)) } }
struct RoutinePage: View {
    var id: String; private let st = Store.shared; @Environment(Router.self) private var go; @State private var me = 0
    var body: some View {
        if let r = st.routines[id] {
            let ws = Array(st.sorted.filter { $0.routineId == id }.reversed()), v = ws.map { w -> Double in let x = st.total(w); return me == 0 ? st.settings.weightUnit.from(x.vol) : me == 1 ? Double(x.reps) : w.dur }
            Page(r.title) {
                if let f = r.exs.first, let ex = st.ex(f.exId) { Stage(ex: ex, height: 230).appear(0) }
                if let n = r.notes { Text(n).ui(16) }
                if ws.count > 1 { Card(i: 1) { Lines(labels: ws.map { "\(dayOf($0.date))/\(monthOf($0.date))" }, s: [Serie(id: 0, name: r.title, v: v)], fmt: { me == 0 ? "\(nf($0.rounded())) \(st.settings.weightUnit.label)" : me == 1 ? nf($0) : human($0) }).id(me); Seg($me, [(0, t("الحجم", "Volume")), (1, t("التكرارات", "Reps")), (2, t("المدة", "Duration"))]) } }
                ForEach(Array(r.exs.enumerated()), id: \.element.id) { i, e in Card(i: i + 2) { ExHead(e: e, sub: "\(t("الراحة", "Rest")): \(restText(e.rest))"); if let n = e.note { Text(n).ui(14) }; Line(); if let ex = st.ex(e.exId) { SetLines(e: e, ex: ex) } } }
            } bar: { Btn(t("ابدأ الروتين", "Start Routine"), "play.fill") { Go.routine(r) } }
                .toolbar { ToolbarItem(placement: .primaryAction) { Menu { RoutineMenu(r: r, after: go.back) } label: { Image(systemName: "ellipsis") }.accessibilityLabel(t("خيارات", "Options")) } }
        } else { Page(t("الروتين غير موجود", "Routine not found")) {} }
    }
}

/* ---------- photos and one video ---------- */
struct MediaRow: View { var m: [Media]; var size: CGFloat; @State private var open: Media?
    var body: some View { ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 10) { ForEach(m, id: \.uri) { x in Button { open = x } label: { Shot(m: x).frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)) }.buttonStyle(Press()).accessibilityLabel(x.type == .video ? t("فيديو", "Video") : t("صورة", "Photo")) } } }.scrollClipDisabled().fullScreenCover(item: $open) { Viewer(m: $0) } } }
extension Media: Identifiable { var id: String { uri } }
private struct Shot: View { var m: Media; var body: some View { ZStack { C.raised; if let i = MediaStore.image(m.uri) { Image(uiImage: i).resizable().scaledToFill() }; if m.type == .video { Image(systemName: "play.circle.fill").font(.system(size: 40)).foregroundStyle(.white).shadow(radius: 6) } } } }
private struct Viewer: View { var m: Media; @Environment(\.dismiss) private var out; @State private var p: AVPlayer?
    var body: some View { ZStack(alignment: .topTrailing) { Color.black.ignoresSafeArea(); if m.type == .video { VideoPlayer(player: p).onAppear { p = AVPlayer(url: Store.shared.mediaURL(m.uri)); p?.play() } } else if let i = MediaStore.image(m.uri, 2000) { Image(uiImage: i).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity) }; IconBtn(n: "xmark.circle.fill", label: t("إغلاق", "Close"), c: .white, size: 28) { p?.pause(); out() }.padding() } } }
/// A button that offers the camera or the library.
struct PickPhoto<V: View>: View {
    var max = 1; var video = false; var remove: (() -> Void)? = nil; var got: ([Media]) -> Void; @ViewBuilder var v: V; @State private var lib = false; @State private var cam = false; @State private var items: [PhotosPickerItem] = []; @State private var busy = false
    var body: some View { Menu { if UIImagePickerController.isSourceTypeAvailable(.camera) { Act(t("الكاميرا", "Camera"), "camera") { cam = true } }; Act(t("المكتبة", "Library"), "photo.on.rectangle") { lib = true }; if let remove { Divider(); Act(t("حذف", "Remove"), "trash", danger: true, go: remove) } } label: { v.opacity(busy ? 0.4 : 1).overlay { if busy { ProgressView() } } }
        .photosPicker(isPresented: $lib, selection: $items, maxSelectionCount: max, matching: video ? .any(of: [.images, .videos]) : .images).onChange(of: items) { _, n in guard !n.isEmpty else { return }; busy = true; Task { let m = await MediaStore.load(n); items = []; busy = false; if m.isEmpty { Toast.show(t("ما قدرنا نفتح الصورة", "Could not open that item"), .bad) } else { got(m) } } }
        .fullScreenCover(isPresented: $cam) { Camera { i in cam = false; if let m = i.flatMap(MediaStore.save) { got([m]) } }.ignoresSafeArea() } }
}
struct MediaEdit: View { @Binding var v: [Media]
    var body: some View { ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 10) {
        ForEach(v) { m in Shot(m: m).frame(width: 104, height: 104).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)).overlay(alignment: .topTrailing) { IconBtn(n: "xmark.circle.fill", label: t("حذف الصورة", "Remove"), c: .white, size: 21) { withAnimation(.pop) { v.removeAll { $0 == m } } }.shadow(radius: 4) } }
        if v.count < 3 { PickPhoto(max: 3 - v.count, video: true, got: { n in let all = v + n, vid = all.filter { $0.type == .video }; if vid.count > 1 { Toast.show(t("فيديو واحد فقط", "Only one video"), .bad) }; withAnimation(.pop) { v = Array((all.filter { $0.type == .image } + vid.prefix(1)).prefix(3)) } }) { VStack(spacing: 4) { Image(systemName: "photo.badge.plus").font(.system(size: 22, weight: .semibold)).foregroundStyle(C.accentText); Text(t("صورة أو فيديو", "Photo / video")).ui(12, .m, C.dim) }.frame(width: 104, height: 104).background { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(C.dim.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])) } } }
    } } } }

/* ---------- a picture of the workout to share ---------- */
struct ShareSheet: View {
    var w: Workout; @State private var bg = 0; @State private var i = 0; private let st = Store.shared
    private var kinds: [Int] { [0, 1, 2] + (st.records.byWorkout[w.id] == nil ? [] : [3]) }
    var body: some View { SheetBody(t("شارك تمرينك", "Share your workout")) {
        TabView(selection: $i) { ForEach(kinds, id: \.self) { k in ShareCard(w: w, kind: k, bg: bg).frame(width: 300, height: 375).background(bg == 2 ? Color(UIColor(0x4C6265)) : .clear).clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous)).shadow(color: .black.opacity(0.2), radius: 14, y: 6).tag(k) } }.tabViewStyle(.page(indexDisplayMode: .never)).frame(height: 400)
        HStack(spacing: 6) { ForEach(kinds, id: \.self) { k in Capsule().fill(k == i ? C.accent : C.ring).frame(width: k == i ? 20 : 7, height: 7) } }.frame(maxWidth: .infinity).animation(.pop, value: i)
        Seg($bg, [(0, t("داكن", "Dark")), (1, t("فاتح", "Light")), (2, t("شفاف", "Transparent"))])
        Btn(t("مشاركة الصورة", "Share image"), "square.and.arrow.up") { let r = ImageRenderer(content: ShareCard(w: w, kind: i, bg: bg).frame(width: 300, height: 375).environment(\.layoutDirection, isAr ? .rightToLeft : .leftToRight)); r.scale = 4; r.isOpaque = bg != 2; if let u = r.uiImage, let d = u.pngData() { let f = FileManager.default.temporaryDirectory.appendingPathComponent("hadeed.png"); if (try? d.write(to: f)) != nil { Ask.share([f]); return } }; Toast.show(t("ما قدرنا نجهز الصورة", "Could not create the image"), .bad) }
    } }
}
private struct ShareCard: View {
    var w: Workout; var kind: Int; var bg: Int; private let st = Store.shared
    var body: some View {
        let T = st.total(w), fg = Color(UIColor(bg == 1 ? 0x0C2B2F : 0xF1F8F7)), dim = Color(UIColor(bg == 1 ? 0x4F6B6E : bg == 2 ? 0xDCE9E8 : 0x9DB7B9)), ac = Color(UIColor(bg == 1 ? 0xB83E14 : 0xFF8D66)), streak = streakWeeks(st.sorted, st.settings.firstDay), best = w.exs.max { totals([$0], st.exMap, false).vol < totals([$1], st.exMap, false).vol }.flatMap { st.ex($0.exId) }, heavy = w.exs.flatMap(\.sets).compactMap(\.kg).max() ?? 0
        VStack(alignment: .leading, spacing: 0) {
            Text(w.title).ui(25, .b, fg).lineLimit(1); Text(dateText(w.date)).ui(13, .r, dim); Spacer(minLength: 6)
            switch kind {
            case 0: HStack(spacing: 4) { if let f = best.flatMap({ Figures.id($0.id) }), let i = Figures.still(f) { Image(uiImage: i).resizable().interpolation(.high).scaledToFit().frame(width: 128) }; BodyMap(m: muscleSets([w.exs], st.exMap)).frame(width: 128) }.frame(maxWidth: .infinity); Spacer(minLength: 6); HStack(spacing: 10) { cell(t("المدة", "Duration"), human(w.dur), fg, dim); Spacer(minLength: 0); cell(t("الحجم", "Volume"), volText(T.vol), fg, dim); Spacer(minLength: 0); cell(t("مجموعات", "Sets"), "\(T.sets)", fg, dim) }
            case 1: VStack(alignment: .leading, spacing: 8) { ForEach(w.exs.prefix(7)) { e in HStack { Text(verbatim: "\(e.sets.count)×").num(18, ac).frame(width: 32, alignment: .leading); Text(exName(st.ex(e.exId))).ui(14, .m, fg).lineLimit(1) } }; if w.exs.count > 7 { Text(verbatim: "+\(w.exs.count - 7)").num(15, dim) } }
            case 2: Barbell(side: plateLoad(min(max(heavy, 60), 320), bar: 20, plates: [25, 20, 15, 10, 5, 2.5, 1.25]).perSide, h: 92); Spacer(minLength: 6); VStack(spacing: 0) { Text(T.vol > 0 ? volText(T.vol) : nf(Double(T.reps))).num(56, ac, .heavy).lineLimit(1).minimumScaleFactor(0.5); Text(T.vol > 0 ? t("مجموع ما رفعته اليوم", "lifted today") : t("مجموع التكرارات", "total reps")).ui(15, .m, fg) }.frame(maxWidth: .infinity)
            default: HStack { Image(systemName: "medal.fill").font(.system(size: 26)).foregroundStyle(ac); Text(t("أرقام قياسية", "New records")).ui(21, .b, fg) }; VStack(alignment: .leading, spacing: 7) { ForEach(Array((st.records.byWorkout[w.id] ?? []).prefix(4).enumerated()), id: \.offset) { _, p in VStack(alignment: .leading, spacing: 0) { Text(exName(st.ex(p.exId))).ui(14, .s, fg).lineLimit(1); Text(verbatim: "\(p.type.title): \(prValue(p))").ui(12, .r, dim) } } }.padding(.top, 8) }
            Spacer(minLength: 6); HStack { Text(t("حديد", "Hadeed")).ui(17, .b, ac); Spacer(); Text(verbatim: "\(streak) \(streakWord(streak))").ui(12, .m, dim) }
        }.padding(22).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background { if bg != 2 { ZStack { Color(UIColor(bg == 0 ? 0x07191C : 0xEEF5F4)); RadialGradient(colors: [Color(UIColor(bg == 0 ? 0x1F5C65 : 0xBBDAD7)), .clear], center: .topTrailing, startRadius: 0, endRadius: 330); RadialGradient(colors: [Color(UIColor(0xFF7A4D)).opacity(0.28), .clear], center: .bottomLeading, startRadius: 0, endRadius: 240) } } }
    }
    private func cell(_ l: String, _ v: String, _ fg: Color, _ dim: Color) -> some View { VStack(alignment: .leading, spacing: 0) { Text(v).num(24, fg, .heavy).lineLimit(1).minimumScaleFactor(0.6).frame(height: 30, alignment: .bottomLeading); Text(l).ui(11, .m, dim) } }
}
