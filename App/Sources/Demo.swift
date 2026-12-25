import Foundation

/// Made-up data for screenshots and tests on a simulator. Release builds contain none of it.
enum Demo {
    #if DEBUG
    private static let env = ProcessInfo.processInfo.environment
    static let on = env["HADEED_DEMO"] == "1", freeze = env["HADEED_FREEZE"] == "1", screen = env["HADEED_SCREEN"] ?? "home", bottom = env["HADEED_BOTTOM"] == "1", live = ["live", "timer", "plates", "picker", "rpe"].contains(screen)
    @MainActor static func seed() {
        guard on else { return }
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("demo-\(uid())"), s = Store(dir: d); Store.shared = s
        s.settings.chosen = screen != "welcome"; s.settings.lang = env["HADEED_LANG"] == "en" ? .en : .ar; s.settings.theme = env["HADEED_THEME"] == "light" ? .light : .dark; s.settings.name = t("سالم", "Alex"); s.settings.rpe = screen == "rpe"
        guard screen != "empty", screen != "welcome" else { return }
        func id(_ n: String) -> String { Library.byName[n]?.id ?? Library.all[0].id }
        let plan: [(String, String, [(String, Double, Int, Int)])] = [
            ("دفع", "Push", [("Bench Press (Barbell)", 70, 8, 4), ("Incline Bench Press (Dumbbell)", 26, 10, 3), ("Overhead Press (Barbell)", 40, 8, 3), ("Lateral Raise (Dumbbell)", 10, 14, 3), ("Triceps Pushdown (Cable)", 30, 12, 3)]),
            ("سحب", "Pull", [("Deadlift (Barbell)", 110, 5, 3), ("Lat Pulldown (Cable)", 55, 10, 4), ("Bent Over Row (Barbell)", 60, 8, 3), ("Face Pull (Cable)", 22, 15, 3), ("Bicep Curl (Barbell)", 28, 10, 3)]),
            ("أرجل", "Legs", [("Squat (Barbell)", 90, 6, 4), ("Leg Press (Machine)", 160, 10, 3), ("Romanian Deadlift (Barbell)", 75, 10, 3), ("Leg Extension (Machine)", 45, 12, 3), ("Standing Calf Raise (Machine)", 70, 15, 4)])]
        let f = Folder(title: t("دفع سحب أرجل", "Push Pull Legs")); s.put(f); var rs: [Routine] = []
        for (i, p) in plan.enumerated() { let r = Routine(title: t(p.0, p.1), folderId: f.id, idx: i, exs: p.2.enumerated().map { j, x in WEx(exId: id(x.0), rest: j == 0 ? 150 : 90, sets: [WSet(type: .warmup, kg: (x.1 / 2 / 2.5).rounded() * 2.5, reps: 10)].filter { _ in j == 0 } + (0..<x.3).map { _ in WSet(reps: x.2, repsMax: x.2 + 2) }) }); s.put(r); rs.append(r) }
        s.put(Routine(title: t("تمرين البيت", "Home session"), idx: 9, exs: ["Push Up", "Squat (Bodyweight)", "Plank"].map { n in WEx(exId: id(n), rest: 60, sets: (0..<3).map { _ in n == "Plank" ? WSet(sec: 45) : WSet(reps: 15) }) }))
        let now = cal.date(bySettingHour: 18, minute: 20, second: 0, of: Date())!; var k = 0
        for back in stride(from: 82, through: 1, by: -1) where [0, 2, 4, 5].contains((82 - back) % 7) && back != 23 {
            let r = rs[k % 3], g = 1 + Double(82 - back) / 82 * 0.16, st = addDays(now, -back).ms - Double(k * 137 % 60) * 60000
            let exs = r.exs.enumerated().map { j, e -> WEx in let base = plan[k % 3].2[j]; var e = e; e.id = uid(); e.sets = e.sets.enumerated().map { q, x in let kg = x.type == .warmup ? x.kg! : (base.1 * g / 2.5).rounded() * 2.5; return WSet(type: x.type, kg: kg, reps: x.type == .warmup ? 10 : base.2 + ((k + q) % 3) - (q > 2 ? 1 : 0) + 1, rpe: x.type == .warmup ? nil : 8, done: true) }; return e }
            s.put(Workout(title: r.title, desc: k == 20 ? t("طاقة ممتازة اليوم", "Great energy today") : nil, start: st, dur: Double(3100 + k * 211 % 1500), exs: exs, routineId: r.id, bw: 80)); k += 1
        }
        for i in 0..<12 { let q = dayKey(addDays(now, -7 * (11 - i))); s.put(Measure(id: q, date: q, v: ["weight": rnd(84.2 - Double(i) * 0.35 + (i % 3 == 0 ? 0.4 : 0), 1), "waist": rnd(90 - Double(i) * 0.4, 1), "fat": rnd(21 - Double(i) * 0.25, 1)])) }
        if live || screen == "done" || screen == "home-live" || screen == "save" {
            var a = Active(title: rs[0].title, start: nowMs() - 1520_000, exs: s.prefill(rs[0].exs, routineId: rs[0].id, trainer: false), routineId: rs[0].id, bw: 80)
            for i in 0..<(live ? 1 : 3) { for j in a.exs[i].sets.indices.prefix(live ? 3 : 9) { a.exs[i].sets[j].reps = a.exs[i].sets[j].reps ?? 9; a.exs[i].sets[j].kg = a.exs[i].sets[j].kg ?? 80; a.exs[i].sets[j].done = true } }; s.active = a; if live { s.rest = Rest(end: nowMs() + 71_000, total: 150, exId: a.exs[0].exId) }
        }
        let n = Nav.shared, bench = id("Bench Press (Barbell)"), lastW = s.sorted[0].id
        switch screen {
        case "workout": n.tab = 1; case "profile": n.tab = 2; case "live", "timer", "picker", "rpe": n.liveOn = true; case "plates": n.liveOn = true; Typing.shared.plates = .init(ex: Library.byName["Bench Press (Barbell)"]!, kg: 82.5) { _ in }; case "save": n.liveOn = true; n.live.path = [.save(nil)]
        case "done": n.liveOn = true; n.live.path = [.done(s.sorted[1].id)]
        case "exercise": n.main.path = [.exercise(bench)]; case "exercises": n.main.path = [.exercises]; case "routine": n.main.path = [.routine(rs[0].id)]; case "detail", "share": n.main.path = [.workout(lastW)]; case "editor": n.main.path = [.editor]; Draft.shared.r = rs[1]; Draft.shared.before = rs[1]
        case "explore": n.main.path = [.explore]; case "program": n.main.path = [.program(Library.programs[0].id)]; case "trainer": n.main.path = [.trainer]; case "calendar": n.main.path = [.calendar]; case "measures": n.main.path = [.measures]; case "measure": n.main.path = [.measure(nil)]
        case "stats": n.main.path = [.stats]; case "sets": n.main.path = [.sets]; case "dist": n.main.path = [.dist]; case "week": n.main.path = [.week]; case "main": n.main.path = [.main]; case "month": n.main.path = [.month]; case "year": n.main.path = [.year]
        case "settings": n.main.path = [.settings]; case "advanced": n.main.path = [.settings, .advanced]; case "claude": n.main.path = [.claude]; case "units": n.main.path = [.units]; case "logging": n.main.path = [.logging]; case "warmup": n.main.path = [.warmup]; case "data": n.main.path = [.data]; case "me": n.main.path = [.me]; case "newex": n.main.path = [.exerciseEdit(id: nil, from: nil)]
        default: break }
    }
    #else
    static let on = false, freeze = false, bottom = false, live = false, screen = ""
    #endif
}
