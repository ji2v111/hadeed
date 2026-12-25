import SwiftUI

struct Explore: View {
    @State private var l: String?; @State private var g: String?; @State private var e: String?; @Environment(Router.self) private var go
    var body: some View {
        let r = Library.programs.filter { (l == nil || $0.level == l) && (g == nil || $0.goal == g) && (e == nil || $0.gear == e) }, a = r.filter { $0.cat == nil }, b = r.filter { $0.cat != nil }
        Page(t("استكشف", "Explore")) {
            ScrollView(.horizontal, showsIndicators: false) { HStack { filter(t("المستوى", "Level"), levels, levelName, $l); filter(t("الهدف", "Goal"), goals, goalName, $g); filter(t("المعدات", "Equipment"), gears, gearName, $e) } }.scrollClipDisabled()
            if !a.isEmpty { Head(t("برامج", "Programs")) }; ForEach(Array(a.enumerated()), id: \.element.id) { i, p in card(p, i) }
            if !b.isEmpty { Head(t("روتينات مفردة", "Single routines")) }; ForEach(Array(b.enumerated()), id: \.element.id) { i, p in card(p, i) }
            if r.isEmpty { Empty("line.3.horizontal.decrease.circle", t("ما في برنامج بهذي الفلاتر", "No program matches these filters")) }
        }
    }
    private func filter(_ n: String, _ o: [String], _ name: @escaping (String) -> String, _ v: Binding<String?>) -> some View { Menu { Pick(t: t("الكل", "All"), on: v.wrappedValue == nil) { v.wrappedValue = nil }; ForEach(o, id: \.self) { x in Pick(t: name(x), on: v.wrappedValue == x) { v.wrappedValue = x } } } label: { ChipFace(t: v.wrappedValue.map(name) ?? n, on: v.wrappedValue != nil, icon: "chevron.down") } }
    private func card(_ p: Program, _ i: Int) -> some View {
        let day = p.routines[i % p.routines.count], first = Library.byName[day.x[i / 2 % day.x.count].name]
        return Button { go.go(.program(p.id)) } label: { HStack(spacing: 6) { VStack(alignment: .leading, spacing: 5) { Text(p.title).ui(20, .b); Text(t(p.dAr, p.dEn)).ui(13, .r, C.dim).lineLimit(3); Text(verbatim: "\(levelName(p.level)) · \(goalName(p.goal)) · \(gearName(p.gear))").ui(12, .s, C.accentText) }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading); ZStack { Plate(); if let f = first.flatMap({ Figures.id($0.id) }), let im = Figures.still(f) { Image(uiImage: im).resizable().interpolation(.high).scaledToFit() } }.frame(width: 122, height: 122) }.padding(16).cardBack() }.buttonStyle(Press(scale: 0.98)).appear(i).settles()
    }
}
struct ProgramPage: View {
    var id: String; private let st = Store.shared; @Environment(Router.self) private var go
    var body: some View {
        if let p = Library.programs.first(where: { $0.id == id }) {
            Page(p.title) {
                Text(t(p.dAr, p.dEn)).ui(16); Card(i: 0) { BodyMap(m: muscleSets(p.routines.map(\.asDone), st.exMap)).frame(height: 230).frame(maxWidth: .infinity); Text(verbatim: "\(levelName(p.level)) · \(goalName(p.goal)) · \(gearName(p.gear))").ui(13, .m, C.dim).frame(maxWidth: .infinity) }
                ForEach(Array(p.routines.enumerated()), id: \.offset) { i, d in Card(i: i + 1) { HStack { Text(d.title).ui(20, .b); Spacer(); if p.routines.count > 1 { Btn(t("احفظ", "Save"), nil, .soft, small: true, wide: false) { st.put(d.build(folderId: nil, idx: st.nextIdx)); Toast.show(t("انحفظ الروتين", "Routine saved")) } } }
                    ForEach(Array(d.x.enumerated()), id: \.offset) { _, x in if let ex = Library.byName[x.name] { Button { go.go(.exercise(ex.id)) } label: { HStack(spacing: 12) { Thumb(ex: ex, size: 50); Text(exName(ex)).ui(15, .m).lineLimit(2).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading); Text(verbatim: "\(x.sets) × \(ex.type.hasTime ? clock(x.lo) : x.lo == x.hi ? "\(x.lo)" : "\(x.lo)-\(x.hi)")").num(17, C.dim) }.contentShape(Rectangle()) }.buttonStyle(Press(scale: 0.98)) } } } }
            } bar: { Btn(p.routines.count > 1 ? t("احفظ البرنامج", "Save Program") : t("احفظ الروتين", "Save Routine"), "square.and.arrow.down") {
                var f: String?; if p.routines.count > 1 { let x = Folder(title: p.title, idx: (st.folderList.last?.idx ?? -1) + 1); st.put(x); f = x.id }; let b = st.nextIdx; for (i, d) in p.routines.enumerated() { st.put(d.build(folderId: f, idx: b + i)) }
                Toast.show(p.routines.count > 1 ? t("انحفظ البرنامج في روتيناتك", "Program saved to your routines") : t("انحفظ الروتين", "Routine saved")); go.path = []; withAnimation(.pop) { Nav.shared.tab = 1 } } }
        } else { Page(t("البرنامج غير موجود", "Program not found")) {} }
    }
}

struct Trainer: View {
    private let st = Store.shared; @Environment(Router.self) private var go; @State private var step = -1; @State private var a = TrainerInput(); @State private var ready = false
    private struct Q { var q: String; var o: [(String, String, String?)]; var cur: String; var set: (String) -> Void }
    private var qs: [Q] { [
        Q(q: t("وش هدفك الأول؟", "What is your top goal?"), o: goals.map { ($0, goalName($0), nil) }, cur: a.goal) { a.goal = $0 },
        Q(q: t("كم خبرتك بالتمرين؟", "How much training experience do you have?"), o: [("beginner", levelName("beginner"), t("أقل من 6 شهور", "Under 6 months")), ("intermediate", levelName("intermediate"), t("من 6 شهور إلى سنتين", "6 months to 2 years")), ("advanced", levelName("advanced"), t("أكثر من سنتين", "Over 2 years"))], cur: a.level) { a.level = $0 },
        Q(q: t("وش المعدات المتوفرة؟", "What equipment do you have?"), o: gears.map { ($0, gearName($0), nil) }, cur: a.gear) { a.gear = $0 },
        Q(q: t("كم يوم بالأسبوع؟", "How often do you want to work out?"), o: (2...6).map { ("\($0)", cnt($0, .day), nil) }, cur: "\(a.days)") { a.days = Int($0)! },
        Q(q: t("كم مدة التمرين؟", "How long should workouts be?"), o: [30, 45, 60, 75, 90].map { ("\($0)", cnt($0, .min), nil) }, cur: "\(a.mins)") { a.mins = Int($0)! },
        Q(q: t("أي عضلة تبي تركز عليها؟", "Which muscle group do you want to focus on?"), o: trainerFocus.map { ($0.id, focusName($0.id), nil) }, cur: a.focus) { a.focus = $0 }] }
    var body: some View {
        let rs = st.routineList.filter { $0.trainer == true }
        Group { if step == -2 || (!ready && !rs.isEmpty) { program(rs) } else if step < 0 { intro } else if step >= qs.count { last } else { ask(qs[step]) } }.onAppear { if !ready { ready = true; step = rs.isEmpty ? -1 : -2 } }
    }
    private var intro: some View { Page(t("المدرب", "Trainer")) {
        Stage(ex: Library.byName["Overhead Press (Barbell)"], height: 270).appear(0); Text(t("برنامج على مقاسك", "A program that fits you")).ui(28, .b); Text(t("جاوب 6 أسئلة، والمدرب يوزع أيامك وتمارينك، ويقترح متى تزيد الوزن حسب أدائك. حساب ثابت، بدون ذكاء اصطناعي.", "Answer 6 questions. Trainer plans your days and exercises, and tells you when to add weight from your results. Fixed rules, no AI.")).ui(16, .r, C.dim)
        Card(pad: 0, i: 1) { VStack(spacing: 0) { Item(t("أيامك وتمارينك مرتبة", "Your week, planned"), icon: "calendar", sub: t("حسب وقتك ومعداتك", "Around your time and equipment")); Item(t("يقول لك متى تزيد الوزن", "Knows when to add weight"), icon: "arrow.up.right", sub: t("إذا وصلت لأعلى تكرارات بكل المجموعات", "Once every set reaches the top of the range")); Item(t("يتابع قوتك", "Tracks your strength"), icon: "chart.xyaxis.line", sub: t("رسم 1RM لتمارينك الرئيسية", "1RM chart for your main lifts"), last: true) }.padding(.horizontal, 16) }
    } bar: { Btn(t("ابدأ مع المدرب", "Start with Trainer")) { withAnimation(.soft) { step = 0 } } } }
    private func ask(_ q: Q) -> some View { Page("\(step + 1) / \(qs.count)", large: false) {
        HStack(spacing: 5) { ForEach(qs.indices, id: \.self) { i in Capsule().fill(i <= step ? C.accent : C.ring).frame(height: 5) } }
        VStack(alignment: .leading, spacing: 11) { Text(q.q).ui(30, .b).padding(.vertical, 10); ForEach(Array(q.o.enumerated()), id: \.offset) { i, x in let on = q.cur == x.0; Button { Buzz.pick(); q.set(x.0); Task { try? await Task.sleep(for: .milliseconds(200)); withAnimation(.soft) { step += 1 } } } label: { HStack { VStack(alignment: .leading, spacing: 0) { Text(x.1).ui(18, .s); if let d = x.2 { Text(d).ui(13, .r, C.dim) } }; Spacer(); Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 22)).foregroundStyle(on ? C.accent : C.line) }.padding(.horizontal, 18).frame(minHeight: 66).background(C.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(on ? C.accent : C.line, lineWidth: on ? 2 : 1)) }.buttonStyle(Press(scale: 0.98)).appear(i) } }.id(step).transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))
    }.navigationBarBackButtonHidden().toolbar { ToolbarItem(placement: .cancellationAction) { Button { withAnimation(.soft) { step = step > 0 ? step - 1 : st.routines.values.contains { $0.trainer == true } ? -2 : -1 } } label: { Text(t("السابق", "Back")).font(.ui(16, .s)) } } } }
    private var last: some View { Page(t("آخر خطوة", "Last step")) {
        Card(pad: 0) { Switch(t("أضف كارديو", "Add cardio"), sub: t("10 دقائق في نهاية كل تمرين", "10 minutes at the end of each workout"), $a.cardio, last: true).padding(.horizontal, 16) }
        Card(i: 1) { Text(t("قبل ما تبدأ", "Before you start")).ui(18, .s); Text(t("راجع طبيبك إذا عندك إصابة أو حالة صحية. البرنامج ما يغني عن رأي مختص.", "Check with a doctor if you have an injury or a health condition. This program does not replace professional advice.")).ui(15, .r, C.dim) }
    } bar: { Btn(t("موافق، جهّز البرنامج", "Agree and build my program"), go: make) } }
    private func make() {
        let old = st.routines.values.filter { $0.trainer == true }, f = Folder(title: t("برنامج المدرب", "Trainer program"), idx: (st.folderList.first?.idx ?? 1) - 1); old.forEach { st.del(.routines, $0.id) }
        for x in Set(old.compactMap(\.folderId)) where !st.routines.values.contains(where: { $0.folderId == x }) { st.del(.folders, x) }
        st.put(f); let b = st.nextIdx; for (i, r) in trainerBuild(a).enumerated() { var r = r; r.folderId = f.id; r.idx = b + i; r.trainer = true; st.put(r) }; Buzz.ok(); Toast.show(t("برنامجك جاهز", "Your program is ready")); withAnimation(.soft) { step = -2 }
    }
    private func program(_ rs: [Routine]) -> some View {
        let ws = st.sorted, next = st.nextRoutine, main = Array(NSOrderedSet(array: rs.compactMap { $0.exs.first?.exId }).array.prefix(3)) as? [String] ?? []
        return Page(t("المدرب", "Trainer")) {
            if let n = next { Card(pad: 18, i: 0) { Stage(ex: n.exs.first.flatMap { st.ex($0.exId) }, height: 220); Text(t("التمرين الجاي", "Next workout")).ui(13, .m, C.dim); Text(n.title).ui(28, .b)
                ForEach(n.exs) { e in if let ex = st.ex(e.exId) { let o = overload(lastSets(ws, e.exId, .any), e.sets.compactMap { $0.repsMax ?? $0.reps }.max() ?? 0, ex), q = e.sets.first; HStack { Text(exName(ex)).ui(15, .m).lineLimit(1); Spacer(); if let o { HStack(spacing: 4) { if o.up { Image(systemName: "arrow.up").font(.system(size: 13, weight: .black)).foregroundStyle(C.mint) }; Text(wt(o.kg, ex.id)).num(18, o.up ? C.mint : C.text) } } else { Text(verbatim: "\(e.sets.count) × \(q?.sec.map { "\($0)\(t("ث", "s"))" } ?? "\(q?.reps ?? 0)-\(q?.repsMax ?? q?.reps ?? 0)")").num(16, C.dim) } } } }
                Btn(t("ابدأ", "Start"), "play.fill") { Go.routine(n) } } }
            Text(t("إذا وصلت لأعلى تكرارات بكل المجموعات، الوزن يزيد لك في المرة الجاية.", "When every set reaches the top of the range, the next weight goes up.")).ui(13, .r, C.dim); Head(t("تقدّمك", "Progress report"))
            ForEach(Array(main.enumerated()), id: \.element) { i, id in if let ex = st.ex(id) { let l = Array(ws.filter { $0.exs.contains { $0.exId == id } }.prefix(20).reversed()), v = l.map { w in sessionMetric(.orm, w.exs.filter { $0.exId == id }.flatMap(\.sets), ex, false) }; Card(i: i + 1) { Text(exName(ex)).ui(17, .s); if v.filter({ $0 > 0 }).count > 1 { Lines(labels: l.map { "\(dayOf($0.date))/\(monthOf($0.date))" }, s: [Serie(id: 0, name: "1RM", v: v)], fmt: { wt($0.rounded(), id) }, h: 150) } else { Text(t("يطلع الرسم بعد جلستين.", "The chart appears after two sessions.")).ui(13, .r, C.dim) } } } }
            Card(pad: 0) { VStack(spacing: 0) { ForEach(Array(rs.enumerated()), id: \.element.id) { i, r in let n = ws.filter { $0.routineId == r.id }.count; Item(r.title, sub: n == 0 ? t("ما بدأ", "Not started") : t("سويته \(cnt(n, .time))", "Done \(cnt(n, .time))"), last: i == rs.count - 1) { go.go(.routine(r.id)) } } }.padding(.horizontal, 16) }
        }.toolbar { ToolbarItem(placement: .primaryAction) { Button(t("برنامج جديد", "New")) { Task { if await Ask.confirm(t("تسوي برنامج جديد؟", "Build a new program?"), t("يستبدل برنامج المدرب الحالي. سجل تمارينك يبقى.", "It replaces the current trainer program. Your history stays."), t("كمّل", "Continue")) { withAnimation(.soft) { step = 0 } } } }.font(.ui(16, .s)) } }
    }
}
