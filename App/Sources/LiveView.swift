import SwiftUI

struct Live: View {
    @State private var st = Store.shared; @Environment(Router.self) private var go; @State private var sheet: Sheet? = Demo.screen == "timer" ? .timer : nil; @State private var typing = Typing.shared
    enum Sheet: Int, Identifiable { case timer, dur, date; var id: Int { rawValue } }
    var body: some View {
        if st.active != nil { let a = Binding(get: { st.active ?? Active(title: "", start: nowMs(), exs: []) }, set: { if st.active != nil { st.active = $0 } }); page(a) } else { Backdrop() }
    }
    private func page(_ a: Binding<Active>) -> some View {
        let v = a.wrappedValue, T = totals(v.exs, st.exMap, st.settings.countWarmups, v.bw)
        return ScrollViewReader { sv in
            ScrollView { VStack(spacing: 14) {
                HStack(spacing: 8) {
                    Menu { clockMenu(v) } label: { VStack(alignment: .leading, spacing: 0) { TimelineView(.periodic(from: .now, by: 1)) { _ in Text(clock(elapsed(st.active ?? v))).num(30, v.pausedAt == nil ? C.accentText : C.dim, .heavy) }; HStack(spacing: 3) { Text(v.pausedAt == nil ? t("المدة", "Duration") : t("متوقف", "Paused")).ui(12, .m, C.dim); Image(systemName: "chevron.down").font(.system(size: 8, weight: .black)).foregroundStyle(C.dim) } }.frame(maxWidth: .infinity, alignment: .leading) }.accessibilityLabel(t("خيارات الوقت", "Time options"))
                    Stat(l: "\(t("الحجم", "Volume")) (\(st.settings.weightUnit.label))", v: volNum(T.vol), size: 30); Stat(l: t("المجموعات", "Sets"), v: "\(T.sets)", size: 30).frame(maxWidth: 70); BodyMap(m: muscleSets([v.exs], st.exMap)).frame(height: 66)
                }.padding(14).cardBack().animation(.pop, value: T.vol)
                if v.exs.isEmpty { Empty("dumbbell.fill", t("جاهز؟", "Ready?"), t("أضف أول تمرين وابدأ التسجيل.", "Add your first exercise to start logging."), ex: "Deadlift (Barbell)") }
                ExList(exs: a.exs, mode: .live, routineId: v.routineId) { id in withAnimation(.soft) { sv.scrollTo(id, anchor: .top) } }
                HStack { Btn(t("الإعدادات", "Settings"), "gearshape", .soft, small: true) { go.go(.logging) }; Btn(t("حذف التمرين", "Discard Workout"), nil, .danger, small: true) { Task { if await Go.discard() { Nav.shared.closeLive() } } } }.padding(.top, 6)
            }.padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 40) }.scrollDismissesKeyboard(.interactively).defaultScrollAnchor(Demo.bottom ? .bottom : nil)
        }
        .background { Backdrop() }
        .safeAreaInset(edge: .top, spacing: 0) { HStack(spacing: 2) { IconBtn(n: "chevron.down", label: t("تصغير", "Minimize"), size: 21) { Nav.shared.closeLive() }; Text(v.title).ui(17, .s).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading); SyncBadge(); IconBtn(n: "timer", label: t("المؤقت", "Timer")) { sheet = .timer }; Btn(t("إنهاء", "Finish"), small: true, wide: false, go: finish) }.padding(.horizontal, 10).frame(height: 54).background { Rectangle().fill(.ultraThinMaterial).overlay(C.bg.opacity(0.45)).ignoresSafeArea() } }
        .safeAreaInset(edge: .bottom, spacing: 0) { if let r = st.rest, typing.f == nil { RestBar(r: r).transition(.move(edge: .bottom).combined(with: .opacity)) } }
        .toolbar(.hidden, for: .navigationBar).toolbar { KeyBar() }
        .sheet(item: $sheet) { s in switch s { case .timer: TimerSheet(); case .dur: DurationPick(Double(elapsed(v))) { n in st.active?.start = (v.pausedAt ?? nowMs()) - n * 1000 - v.pausedMs }; case .date: DatePick(d: Date(ms: v.forDate ?? v.start)) { st.active?.forDate = $0.ms } } }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = st.settings.keepAwake }.onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
    @ViewBuilder private func clockMenu(_ v: Active) -> some View {
        if let p = v.pausedAt { Act(t("كمّل المؤقت", "Resume Workout Timer"), "play.fill") { st.active?.pausedMs += nowMs() - p; st.active?.pausedAt = nil } } else { Act(t("إيقاف المؤقت مؤقتاً", "Pause Workout Timer"), "pause.fill") { st.active?.pausedAt = nowMs() } }
        Act(t("عدّل المدة", "Edit duration"), "clock.arrow.2.circlepath") { sheet = .dur }; Act(t("عدّل التاريخ والوقت", "Edit date and time"), "calendar") { sheet = .date }
    }
    private func finish() { Task {
        let all = st.active?.exs.flatMap(\.sets) ?? [], done = all.filter(\.isDone).count, open = all.count - done
        guard done > 0 else { Toast.show(t("علّم مجموعة وحدة على الأقل", "Complete at least one set first"), .bad); Buzz.bad(); return }
        if open > 0, !(await Ask.confirm(t("في مجموعات ما خلصت", "Some sets are not done"), t("\(cnt(open, .set)) بدون علامة ما راح تنحفظ.", "\(cnt(open, .set)) without a tick will not be saved."), t("كمّل للحفظ", "Continue to save"))) { return }; go.go(.save(nil))
    } }
}
/// Above the keyboard: plate calculator for barbell weights, and a way to close it.
struct KeyBar: ToolbarContent { private let y = Typing.shared
    var body: some ToolbarContent { ToolbarItemGroup(placement: .keyboard) { if let f = y.f { Button { hideKeys(); y.plates = f } label: { Label(t("حاسبة الصفائح", "Plate Calculator"), systemImage: "circle.circle").labelStyle(.titleAndIcon).font(.ui(15, .s)) } }; Spacer(); Button(t("تم", "Done")) { hideKeys() }.font(.ui(16, .s)) } } }
@MainActor func hideKeys() { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
private struct RestBar: View { var r: Rest
    var body: some View { HStack(spacing: 8) {
        TimelineView(.periodic(from: .now, by: 0.2)) { _ in let l = max(0, (r.end - nowMs()) / 1000); Ring(p: l / r.total, w: 6) { Text(clock(Int(l.rounded(.up)))).num(19, C.text, .heavy) } }.frame(width: 62, height: 62)
        VStack(alignment: .leading, spacing: 0) { Text(t("راحة", "Rest")).ui(15, .s); if let e = r.exId { Text(exName(Store.shared.ex(e))).ui(12, .r, C.dim).lineLimit(1) } }.frame(maxWidth: .infinity, alignment: .leading)
        ForEach([-15, 15], id: \.self) { n in Btn("\u{200E}\(n > 0 ? "+" : "-")15", nil, .soft, small: true, wide: false) { RestTimer.add(n); Buzz.pick() } }; Btn(t("تخطي", "Skip"), small: true, wide: false) { RestTimer.stop() }
    }.padding(9).background { RoundedRectangle(cornerRadius: 30, style: .continuous).fill(.ultraThinMaterial).overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(C.card.opacity(0.8))).overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).strokeBorder(C.line)) }.shadow(color: .black.opacity(0.2), radius: 18, y: 8).padding(.horizontal, 12).padding(.bottom, 6) } }

/* ---------- saving ---------- */
struct SavePage: View {
    var id: String?; private let st = Store.shared; @Environment(Router.self) private var go
    @State private var title = ""; @State private var desc = ""; @State private var dur = 0.0; @State private var start = 0.0; @State private var priv = false; @State private var media: [Media] = []; @State private var ready = false; @State private var sheet: Int?
    private var old: Workout? { id.flatMap { st.workouts[$0] } }
    var body: some View {
        let exs = old?.exs ?? doneOnly(st.active?.exs ?? []), T = totals(exs, st.exMap, st.settings.countWarmups, old?.bw ?? st.active?.bw)
        Page(id == nil ? t("حفظ التمرين", "Save Workout") : t("تعديل التمرين", "Edit Workout"), large: false) {
            Field(t("اسم التمرين", "Workout title"), $title, size: 20, w: .s)
            Card(i: 1) { HStack { Stat(l: t("المدة", "Duration"), v: human(dur)); Stat(l: t("الحجم", "Volume"), v: volText(T.vol)); Stat(l: t("المجموعات", "Sets"), v: "\(T.sets)").frame(maxWidth: 80) } }
            Card(pad: 0, i: 2) { VStack(spacing: 0) {
                Item(t("المدة", "Duration"), icon: "timer", sub: human(dur)) { sheet = 0 }; Item(t("متى", "When"), icon: "calendar", sub: "\(dateText(Date(ms: start)))، \(timeText(Date(ms: start)))".replacingOccurrences(of: "،", with: isAr ? "،" : ",")) { sheet = 1 }
                if let old { Item(t("التمارين والمجموعات", "Exercises and sets"), icon: "dumbbell", sub: cnt(old.exs.count, .ex)) { Draft.workout(old, go) } }
                Switch(t("تمرين خاص", "Private workout"), sub: t("ما يوصل لـ Claude عن طريق الكونيكتر", "Hidden from the Claude connector"), $priv, last: true) }.padding(.horizontal, 16) }
            MediaEdit(v: $media); Field(t("كيف كان التمرين؟", "How did your workout go?"), $desc, lines: 3...8)
            if id == nil { Btn(t("حذف التمرين", "Discard Workout"), nil, .danger, small: true) { Task { if await Go.discard() { Nav.shared.closeLive() } } } }
        } bar: { Btn(t("حفظ التمرين", "Save Workout"), "checkmark") { Task { await save() } } }
            .sheet(item: Binding(get: { sheet.map { Which(id: $0) } }, set: { sheet = $0?.id })) { w in if w.id == 0 { DurationPick(dur) { dur = $0 } } else { DatePick(d: Date(ms: start)) { start = $0.ms } } }
            .onAppear { guard !ready else { if let o = old { title = o.title }; return }; ready = true; if let o = old { title = o.title; desc = o.desc ?? ""; dur = o.dur; start = o.start; priv = o.isPrivate == true; media = o.media ?? [] } else if let a = st.active { title = a.title; let e = Double(elapsed(a)); dur = a.forDate != nil ? min(e, 18000) : e; start = a.forDate ?? a.start; priv = !st.settings.publicDefault } }
    }
    private struct Which: Identifiable { var id: Int }
    private func save() async {
        let ti = title.trimmingCharacters(in: .whitespacesAndNewlines), de = desc.trimmingCharacters(in: .whitespacesAndNewlines); hideKeys()
        func fill(_ w: inout Workout) { w.title = ti.isEmpty ? t("تمرين", "Workout") : ti; w.desc = de.isEmpty ? nil : de; w.start = start; w.dur = dur; w.isPrivate = priv ? true : nil; w.media = media.isEmpty ? nil : media }
        if var o = old { fill(&o); st.put(o); Toast.show(t("تم الحفظ", "Saved")); go.back(); return }
        guard let a = st.active else { return }; let exs = cleanSupersets(doneOnly(a.exs)); var w = Workout(title: ti, start: start, dur: dur, exs: exs, routineId: a.routineId, bw: a.bw); fill(&w)
        if let r = a.routineId.flatMap({ st.routines[$0] }), structureChanged(r.exs, exs), await Ask.confirm(t("تحدّث الروتين؟", "Update routine?"), t("غيّرت تمارين أو مجموعات في \"\(r.title)\".", "You changed exercises or sets in \"\(r.title)\"."), t("حدّث الروتين", "Update Routine"), cancel: t("خلّ الروتين الأصلي", "Keep Original Routine")) { st.put(st.updated(r, from: exs)) }
        RestTimer.stop(); st.put(w); Buzz.ok(); go.go(.done(w.id)); st.active = nil
    }
}
struct DonePage: View {
    var id: String; private let st = Store.shared; @State private var share = false; @State private var on = Demo.freeze
    var body: some View {
        if let w = st.workouts[id] {
            let n = st.workouts.values.filter { $0.start <= w.start }.count, T = st.total(w), streak = streakWeeks(st.sorted, st.settings.firstDay), pr = st.records.byWorkout[id] ?? [], best = w.exs.max { totals([$0], st.exMap, false).vol < totals([$1], st.exMap, false).vol }
            Page("", large: false) {
                VStack(spacing: 2) { Stage(ex: best.flatMap { st.ex($0.exId) }, height: 250).scaleEffect(on ? 1 : 0.7).opacity(on ? 1 : 0); Text(t("عاش!", "Good work!")).font(.ui(44, .b)).foregroundStyle(C.text).scaleEffect(on ? 1 : 0.6); Text(t("التمرين رقم \(nf(Double(n)))", "Workout number \(nf(Double(n)))")).ui(19, .s, C.accentText) }.frame(maxWidth: .infinity).animation(.spring(response: 0.6, dampingFraction: 0.65), value: on)
                Card(i: 3) { HStack { num(t("دقيقة", "Minutes"), w.dur / 60); num("\(t("الحجم", "Volume")) (\(st.settings.weightUnit.label))", st.settings.weightUnit.from(T.vol)); num(t("المجموعات", "Sets"), Double(T.sets)) } }
                Card(i: 4) { HStack(spacing: 10) { Image(systemName: "flame.fill").font(.system(size: 26)).foregroundStyle(C.accent).symbolEffect(.bounce, value: on); VStack(alignment: .leading, spacing: 0) { Text(verbatim: "\(streak) \(streakWord(streak))").ui(19, .b); Text(t("آخر 7 أيام", "Last 7 days")).ui(13, .r, C.dim) } }; DayDots(days: (0..<7).map { addDays(Date(), $0 - 6) }, has: Set(st.sorted.map { dayKey($0.date) })) }
                if !pr.isEmpty { Card(i: 5) { HStack { Image(systemName: "medal.fill").font(.system(size: 22)).foregroundStyle(C.accent); Text(cnt(pr.count, .rec)).ui(19, .b) }; ForEach(Array(pr.enumerated()), id: \.offset) { _, p in HStack { VStack(alignment: .leading, spacing: 0) { Text(exName(st.ex(p.exId))).ui(15, .m).lineLimit(1); Text(p.type.title).ui(12, .r, C.dim) }; Spacer(); Text(prValue(p)).num(19, C.accentText) } } } }
            } bar: { HStack { Btn(t("مشاركة", "Share"), "square.and.arrow.up", .soft) { share = true }; Btn(t("تم", "Done")) { Nav.shared.home() } } }
                .overlay { if !Demo.freeze { Confetti() } }.navigationBarBackButtonHidden().sheet(isPresented: $share) { ShareSheet(w: w) }
                .onAppear { guard !on else { return }; on = true; Sound.play("pr", st.settings.prVol) }
        } else { Backdrop() }
    }
    private func num(_ l: String, _ v: Double) -> some View { VStack(alignment: .leading, spacing: 0) { Count(to: v, size: 32); Text(l).ui(12, .m, C.dim) }.frame(maxWidth: .infinity, alignment: .leading) }
}
private struct Confetti: View {
    @State private var t0 = Date(); @Environment(\.accessibilityReduceMotion) private var calm; private let col: [Color] = [0xD8383D, 0x2C6FD6, 0xF2B705, 0x1E9E63, 0xFF7A4D].map { (h: UInt32) in Color(UIColor(h)) }
    /// Little weight plates raining down.
    private func draw(_ g: inout GraphicsContext, _ z: CGSize, _ e: Double) {
        guard e < 4 else { return }
        for i in 0..<46 {
            let k = Double(i), wait: Double = Double(i % 12) * 0.05, long: Double = 2.3 + Double(i % 5) * 0.3, p: Double = (e - wait) / long; guard p > 0, p < 1 else { continue }
            let s: Double = 9 + Double(i % 4) * 3, across: Double = Double((i * 37) % 100) / 100, px: Double = Double(z.width) * across + sin(p * 7 + k) * 22, py: Double = -20 + p * (2 - p) * Double(z.height) * 0.75, w: Double = s * abs(cos(p * 9 + k)) + 2
            g.opacity = 1 - p * p * p; g.stroke(Path(ellipseIn: CGRect(x: px, y: py, width: w, height: s)), with: .color(col[i % 5]), lineWidth: 3.5)
        }
    }
    var body: some View { if !calm { TimelineView(.animation) { x in Canvas { g, z in draw(&g, z, x.date.timeIntervalSince(t0)) } }.allowsHitTesting(false).ignoresSafeArea().accessibilityHidden(true) } }
}

/* ---------- routine editor, also used for the sets of a saved workout ---------- */
struct Editor: View {
    @State private var d = Draft.shared; private let st = Store.shared; @Environment(Router.self) private var go
    var body: some View {
        let isR = d.workout == nil
        ScrollView { VStack(alignment: .leading, spacing: 14) {
            Field(isR ? t("اسم الروتين", "Routine title") : t("اسم التمرين", "Workout title"), $d.r.title, size: 20, w: .s)
            if isR { Field(t("ملاحظات الروتين", "Routine notes"), Binding(get: { d.r.notes ?? "" }, set: { d.r.notes = $0.isEmpty ? nil : $0 }), size: 15, lines: 1...4); if !st.folders.isEmpty { Flow { Chip(t("روتيناتي", "My Routines"), d.r.folderId == nil) { d.r.folderId = nil }; ForEach(st.folderList) { f in Chip(f.title, d.r.folderId == f.id, icon: "folder") { d.r.folderId = f.id } } } } }
            if d.r.exs.isEmpty { Empty("dumbbell.fill", t("ابدأ بإضافة تمرين", "Start by adding an exercise"), isR ? t("الروتين قالب تستخدمه كل مرة.", "A routine is a template you reuse.") : nil, ex: "Squat (Barbell)") }
            ExList(exs: $d.r.exs, mode: isR ? .routine : .edit)
        }.padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 40) }.scrollDismissesKeyboard(.interactively).background { Backdrop() }
            .navigationTitle(isR ? (d.isNew ? t("روتين جديد", "Create Routine") : t("تعديل الروتين", "Edit Routine")) : t("تعديل التمارين", "Edit exercises")).navigationBarTitleDisplayMode(.inline).navigationBarBackButtonHidden()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button { close() } label: { Image(systemName: "xmark") }.accessibilityLabel(t("إغلاق", "Close")) }; ToolbarItem(placement: .confirmationAction) { Button(t("حفظ", "Save"), action: save).font(.ui(17, .b)) }; KeyBar() }
    }
    private func close() { Task { if d.r != d.before, !(await Ask.confirm(t("تطلع بدون حفظ؟", "Leave without saving?"), t("التعديلات بتضيع.", "Your changes will be lost."), t("اطلع بدون حفظ", "Discard changes"), danger: true)) { return }; go.back() } }
    private func save() {
        hideKeys(); let ti = d.r.title.trimmingCharacters(in: .whitespacesAndNewlines); guard !ti.isEmpty else { return Toast.show(t("اكتب اسم أول", "Add a title first"), .bad) }; guard !d.r.exs.isEmpty else { return Toast.show(t("أضف تمرين واحد على الأقل", "Add at least one exercise"), .bad) }
        if let w0 = d.workout { if var w = st.workouts[w0.id] { w.title = ti; w.exs = d.r.exs.filter { !$0.sets.isEmpty }.map { var e = $0; e.sets = e.sets.map { var q = $0; q.done = true; q.hint = nil; return q }; return e }; st.put(w) } }
        else { var r = d.r; r.title = ti; r.exs = r.exs.map { var e = $0; e.sets = e.sets.map { var q = $0; q.done = nil; q.rpe = nil; q.hint = nil; if let m = q.repsMax, m < q.reps ?? 0 || m == 0 { q.repsMax = nil }; return q }; return e }; st.put(r) }
        Buzz.ok(); Toast.show(t("تم الحفظ", "Saved")); go.back()
    }
}
