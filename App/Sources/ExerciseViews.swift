import SwiftUI

struct ExercisePage: View {
    var id: String; private let st = Store.shared; @Environment(Router.self) private var go; @State private var tab = 0; @State private var per = 90; @State private var met: PRType?; @State private var open = false
    var body: some View { if let ex = st.ex(id) { page(ex) } else { Page(t("التمرين غير موجود", "Exercise not found")) {} } }
    private func page(_ ex: Exercise) -> some View {
        let ws = st.sorted.filter { $0.exs.contains { $0.exId == id } }, best = st.records.best[id] ?? [:]
        return Page(exName(ex), large: false) {
            Stage(ex: ex, height: 310).appear(0)
            VStack(spacing: 2) { Text(exName(ex)).ui(25, .b).multilineTextAlignment(.center); if isAr, ex.ar != nil { Text(ex.name).ui(14, .r, C.dim) }; HStack(spacing: 7) { ChipFace(t: muscleName(ex.m), icon: "target"); ChipFace(t: equipName(ex.eq), icon: "dumbbell") }.padding(.top, 8) }.frame(maxWidth: .infinity).appear(1)
            Seg($tab, [(0, t("ملخص", "Summary")), (1, t("السجل", "History")), (2, t("الطريقة", "How to"))])
            switch tab { case 0: summary(ex, ws, best); case 1: history(ex, ws); default: how(ex) }
        }.toolbar { ToolbarItemGroup(placement: .primaryAction) {
            Button { Ask.share([([exName(ex)] + ex.type.prs.compactMap { p in best[p].map { "\(p.title): \(prValue(PRHit(type: p, value: $0, exId: id)))" } }).joined(separator: "\n")]) } label: { Image(systemName: "square.and.arrow.up") }.accessibilityLabel(t("مشاركة", "Share"))
            Menu { if ex.type.hasWeight { UnitMenu(id: id) }; if ex.custom == true { Act(t("تعديل التمرين", "Edit Exercise"), "pencil") { go.go(.exerciseEdit(id: id, from: nil)) } }; Act(t("تكرار التمرين", "Duplicate Exercise"), "plus.square.on.square", sub: t("نسخة خاصة فيك وبسجل جديد", "Your own copy with a fresh history")) { go.go(.exerciseEdit(id: nil, from: id)) }
                if ex.custom == true { Divider(); Act(t("حذف التمرين", "Delete Exercise"), "trash", danger: true) { Task { if !ws.isEmpty || st.routines.values.contains(where: { $0.exs.contains { $0.exId == id } }) { return Toast.show(t("التمرين مستخدم في سجلك أو روتيناتك، ما ينحذف", "It is used in your history or routines, so it cannot be deleted"), .bad) }; if await Ask.confirm(t("حذف التمرين؟", "Delete exercise?"), "", t("حذف", "Delete"), danger: true) { go.back(); st.del(.custom, id) } } } } } label: { Image(systemName: "ellipsis") }.accessibilityLabel(t("خيارات", "Options")) } }
    }
    @ViewBuilder private func summary(_ ex: Exercise, _ ws: [Workout], _ best: [PRType: Double]) -> some View {
        let mets = ex.type.prs + (ex.type == .weight_reps ? [.sessreps] : []), me = met ?? mets[0], pts = ws.filter { $0.start > since(per) }.map { w in (w, sessionMetric(me, w.exs.filter { $0.exId == id }.flatMap(\.sets), ex, st.settings.countWarmups, w.bw)) }.filter { $0.1 > 0 }.reversed(), sr = setRecords(ws, id)
        if !best.isEmpty { Card(i: 2) { HStack { Image(systemName: "medal.fill").foregroundStyle(C.accent); Text(t("الأرقام القياسية", "Personal Records")).ui(19, .b) }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) { ForEach(ex.type.prs.filter { best[$0] != nil }, id: \.self) { p in Button { if let w = ws.first(where: { w in abs(sessionMetric(p, w.exs.filter { $0.exId == id }.flatMap(\.sets), ex, st.settings.countWarmups, w.bw) - best[p]!) < 1e-6 }) { go.go(.workout(w.id)) } } label: { VStack(alignment: .leading, spacing: 0) { Text(prValue(PRHit(type: p, value: best[p]!, exId: id))).num(24, C.accentText, .heavy).lineLimit(1).minimumScaleFactor(0.7); Text(p.title).ui(12, .m, C.dim).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading).padding(12).well() }.buttonStyle(Press()) } } } }
        Card(i: 3) { if pts.isEmpty { Empty("chart.xyaxis.line", t("ما في بيانات بهذي الفترة", "No data in this period")) } else { let l = Array(pts); Lines(labels: l.map { "\(dayOf($0.0.date))/\(monthOf($0.0.date))" }, s: [Serie(id: 0, name: me.title, v: l.map(\.1))], fmt: { prValue(PRHit(type: me, value: $0, exId: id)) }).id("\(me)\(per)") }
            ScrollView(.horizontal, showsIndicators: false) { HStack { ForEach(mets, id: \.self) { p in Chip(p.title, p == me) { met = p } } } }.scrollClipDisabled(); Seg($per, [(90, t("3 شهور", "3 months")), (365, t("سنة", "Year")), (0, t("كل الوقت", "All time"))]) }
        if !sr.isEmpty { Card(i: 4) { Button { withAnimation(.soft) { open.toggle() } } label: { HStack { Text(t("أرقام المجموعات", "Set Records")).ui(19, .b); Spacer(); Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold)).foregroundStyle(C.dim).rotationEffect(.degrees(open ? 180 : 0)) }.contentShape(Rectangle()) }.buttonStyle(.plain); if open { ForEach(sr) { r in Button { go.go(.workout(r.wId)) } label: { HStack { Text(cnt(r.reps, .rep)).ui(15, .m, C.dim); Spacer(); Text(wt(r.kg, id)).num(19) }.frame(minHeight: 36).contentShape(Rectangle()) }.buttonStyle(Press(scale: 0.98)) } } } }
        Card(i: 5) { HStack { VStack(alignment: .leading, spacing: 2) { Text(t("العضلة الأساسية", "Primary")).ui(13, .r, C.dim); Text(muscleName(ex.m)).ui(18, .s); if !ex.s.isEmpty { Text(t("العضلات المساعدة", "Secondary")).ui(13, .r, C.dim).padding(.top, 6); Text(ex.s.map(muscleName).joined(separator: isAr ? "، " : ", ")).ui(15, .m) } }.frame(maxWidth: .infinity, alignment: .leading); BodyMap(m: ex.weights).frame(width: 150) } }
    }
    @ViewBuilder private func history(_ ex: Exercise, _ ws: [Workout]) -> some View {
        if ws.isEmpty { Empty("clock.arrow.circlepath", t("ما سجّلته قبل", "Not logged yet")) }
        ForEach(Array(ws.prefix(60).enumerated()), id: \.element.id) { i, w in Button { go.go(.workout(w.id)) } label: { Card(i: i) { HStack { Text(w.title).ui(17, .s); Spacer(); Text(dateText(w.date)).ui(13, .r, C.dim) }; Line(); ForEach(w.exs.filter { $0.exId == id }) { e in if let n = e.note { Text(n).ui(13, .r, C.dim) }; SetLines(e: e, ex: ex, prs: st.records.bySet) } } }.buttonStyle(Press(scale: 0.98)) }
    }
    @ViewBuilder private func how(_ ex: Exercise) -> some View {
        if !ex.steps.isEmpty { Card(i: 0) { if isAr { Text(verbatim: "الشرح متوفر بالإنجليزي حالياً.").ui(13, .r, C.dim) }; VStack(alignment: .leading, spacing: 14) { ForEach(Array(ex.steps.enumerated()), id: \.offset) { i, s in HStack(alignment: .firstTextBaseline, spacing: 12) { Text(verbatim: "\(i + 1)").num(20, C.accentText, .heavy).frame(width: 22); Text(s).ui(16).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true) } } }.environment(\.layoutDirection, .leftToRight).frame(maxWidth: .infinity, alignment: .leading) } }
        Card(i: 1) { BodyMap(m: ex.weights).frame(height: 230).frame(maxWidth: .infinity); Text(verbatim: "\(equipName(ex.eq)) · \(ex.type.title)").ui(13, .r, C.dim).frame(maxWidth: .infinity) }
        Card(i: 2) { HStack { Image(systemName: "pin.fill").foregroundStyle(C.accentText); Text(t("ملاحظات مثبتة", "Pinned notes")).ui(17, .s) }; if let p = st.settings.pinned[id] { Text(p).ui(15) }; Btn(st.settings.pinned[id] == nil ? t("أضف ملاحظة", "Add Note") : t("تعديل", "Edit"), nil, .soft, small: true) { pinNote(id) } }
    }
}

struct ExerciseEdit: View {
    var id: String?; var from: String?; private let st = Store.shared; @Environment(Router.self) private var go; @State private var e = Exercise(id: "c_" + uid(), name: "", eq: "barbell", type: .weight_reps, m: "chest", custom: true); @State private var ready = false
    var body: some View {
        Page(id == nil ? t("تمرين جديد", "Create Exercise") : t("تعديل التمرين", "Edit Exercise"), large: false) {
            PickPhoto(remove: e.image == nil ? nil : { e.image = nil }, got: { e.image = $0.first?.uri }) { ZStack { Plate(); if let u = e.image, let i = MediaStore.image(u, 500) { Image(uiImage: i).resizable().scaledToFill().frame(width: 130, height: 130).clipShape(Circle()) } else { VStack(spacing: 4) { Image(systemName: "camera.fill").font(.system(size: 26)).foregroundStyle(C.accentText); Text(t("أضف صورة", "Add image")).ui(12, .m, C.dim) } } }.frame(width: 150, height: 150) }.frame(maxWidth: .infinity)
            Field(t("اسم التمرين", "Exercise name"), $e.name, size: 19, w: .s)
            Card(pad: 0) { VStack(spacing: 0) { MenuItem(icon: "dumbbell", t: t("المعدات", "Equipment"), sub: equipName(e.eq)) { ForEach(allEquip, id: \.self) { x in Pick(t: equipName(x), on: e.eq == x) { e.eq = x } } }; MenuItem(icon: "target", t: t("العضلة الأساسية", "Primary Muscle Group"), sub: muscleName(e.m)) { ForEach(allMuscles, id: \.self) { x in Pick(t: muscleName(x), on: e.m == x) { e.m = x } } }
                if id == nil { MenuItem(icon: "list.number", t: t("نوع التمرين", "Exercise Type"), sub: e.type.title, last: true) { ForEach(ExType.allCases, id: \.self) { x in Pick(t: x.title, on: e.type == x) { e.type = x } } } } else { Item(t("نوع التمرين", "Exercise Type"), icon: "list.number", sub: e.type.title + t(" (ما يتغير بعد الحفظ)", " (fixed after saving)"), last: true) } }.padding(.horizontal, 16) }
            Text(t("عضلات أخرى", "Other Muscles")).ui(17, .s); Flow { ForEach(allMuscles.filter { $0 != e.m && $0 != "cardio" && $0 != "other" }, id: \.self) { x in Chip(muscleName(x), e.s.contains(x)) { if let i = e.s.firstIndex(of: x) { e.s.remove(at: i) } else { e.s.append(x) } } } }
        } bar: { Btn(id == nil ? t("حفظ", "Save") : t("تحديث", "Update"), "checkmark", go: save) }
            .onAppear { guard !ready else { return }; ready = true; if let o = (id ?? from).flatMap(st.ex) { var x = o; x.id = id ?? "c_" + uid(); if from != nil { x.name = "\(exName(o)) (\(t("نسخة", "copy")))"; x.ar = nil }; x.custom = true; x.pop = nil; e = x } }
    }
    private func save() { var x = e; x.name = x.name.trimmingCharacters(in: .whitespacesAndNewlines); guard !x.name.isEmpty else { return Toast.show(t("اكتب اسم التمرين", "Add a name"), .bad) }; x.s.removeAll { $0 == x.m }; if x.type == .assisted_bodyweight { x.bw = 1 }; st.put(x); Toast.show(t("تم الحفظ", "Saved")); hideKeys(); go.back() }
}
