import Foundation

/// Rep → % of 1RM (reps 1…30). Above 30 reps it stays at 50%.
private let pct: [Double] = [100, 97, 94, 92, 89, 86, 83, 81, 78, 75, 73, 71, 70, 68, 67, 65, 64, 63, 61, 60, 59, 58, 57, 56, 55, 54, 53, 52, 51, 50]
func oneRM(_ kg: Double, _ reps: Int) -> Double { reps < 1 || kg == 0 ? 0 : kg / (pct[min(reps, 30) - 1] / 100) }

extension ExType {
    var hasWeight: Bool { [.weight_reps, .weighted_bodyweight, .assisted_bodyweight, .weight_duration, .short_distance_weight].contains(self) }
    var hasReps: Bool { [.weight_reps, .reps_only, .weighted_bodyweight, .assisted_bodyweight].contains(self) }
    var hasTime: Bool { [.duration, .weight_duration, .distance_duration].contains(self) }
    var hasDist: Bool { [.distance_duration, .short_distance_weight].contains(self) }
    /// Which records this type can earn.
    var prs: [PRType] {
        switch self {
        case .weight_reps: return [.weight, .orm, .setvol, .sessvol]
        case .assisted_bodyweight, .reps_only: return [.reps, .sessreps]
        case .weighted_bodyweight: return [.weight, .setvol]
        case .duration: return [.time]
        case .weight_duration: return [.weight, .time]
        case .distance_duration: return [.dist, .time]
        case .short_distance_weight: return [.weight, .dist]
        }
    }
}
extension PRType { var isSession: Bool { self == .sessvol || self == .sessreps } }

typealias ExMap = [String: Exercise]
func setVolume(_ s: WSet, _ ex: Exercise?, _ bw: Double? = nil) -> Double {
    guard let ex, let r = s.reps, r > 0 else { return 0 }; let kg = s.kg ?? 0, b = bw ?? 0
    switch ex.type {
    case .weight_reps: return kg * Double(r)
    case .weighted_bodyweight: return ((ex.bw != nil && ex.bw != 0 ? b : 0) + kg) * Double(r)
    case .assisted_bodyweight: return b > 0 ? max(0, b - kg) * Double(r) : 0
    default: return 0
    }
}
func counted(_ s: WSet, _ warm: Bool) -> Bool { s.isDone && (warm || s.type != .warmup) }
struct Totals: Equatable { var vol = 0.0; var sets = 0; var reps = 0 }
func totals(_ exs: [WEx], _ map: ExMap, _ warm: Bool, _ bw: Double? = nil) -> Totals {
    var t = Totals(); for e in exs { let x = map[e.exId]; for s in e.sets where counted(s, warm) { t.sets += 1; t.reps += s.reps ?? 0; t.vol += setVolume(s, x, bw) } }; return t
}

func setMetric(_ p: PRType, _ s: WSet, _ ex: Exercise, _ bw: Double? = nil) -> Double {
    switch p { case .weight: return s.kg ?? 0; case .orm: return oneRM(s.kg ?? 0, s.reps ?? 0); case .setvol: return setVolume(s, ex, bw); case .reps: return Double(s.reps ?? 0); case .time: return Double(s.sec ?? 0); case .dist: return s.m ?? 0; default: return 0 }
}
func sessionMetric(_ p: PRType, _ sets: [WSet], _ ex: Exercise, _ warm: Bool, _ bw: Double? = nil) -> Double {
    let ok = sets.filter { counted($0, warm) }
    if p == .sessvol { return ok.reduce(0) { $0 + setVolume($1, ex, bw) } }
    if p == .sessreps { return ok.reduce(0) { $0 + Double($1.reps ?? 0) } }
    return ok.reduce(0) { max($0, setMetric(p, $1, ex, bw)) }
}
struct PRHit: Hashable { var type: PRType; var value: Double; var exId: String }
struct Records { var bySet: [String: [PRHit]] = [:]; var byWorkout: [String: [PRHit]] = [:]; var best: [String: [PRType: Double]] = [:] }

/// Walks history oldest → newest. The first time an exercise is logged sets the baseline and earns no medal.
func computeRecords(_ ws: [Workout], _ map: ExMap, _ warm: Bool) -> Records {
    var r = Records()
    for w in ws.sorted(by: { $0.start < $1.start }) {
        var order: [String] = [], byEx: [String: [WSet]] = [:]; for e in w.exs { if byEx[e.exId] == nil { order.append(e.exId) }; byEx[e.exId, default: []] += e.sets }
        var hits: [PRHit] = []
        for id in order {
            guard let ex = map[id], let sets = byEx[id] else { continue }; let prev = r.best[id] ?? [:]; var next = prev
            for p in ex.type.prs {
                let v = sessionMetric(p, sets, ex, warm, w.bw); if v <= 0 || v <= (prev[p] ?? 0) + 1e-6 { continue }
                next[p] = v
                if prev[p] != nil {
                    let h = PRHit(type: p, value: v, exId: id); hits.append(h)
                    if !p.isSession, let s = sets.first(where: { counted($0, warm) && setMetric(p, $0, ex, w.bw) >= v - 1e-6 }) { r.bySet[s.id, default: []].append(h) }
                }
            }
            r.best[id] = next
        }
        if !hits.isEmpty { r.byWorkout[w.id] = hits }
    }
    return r
}
/// Best weight for each rep count.
struct SetRecord: Identifiable { var reps: Int; var kg: Double; var wId: String; var id: Int { reps } }
func setRecords(_ ws: [Workout], _ exId: String) -> [SetRecord] {
    var m: [Int: SetRecord] = [:]
    for w in ws { for e in w.exs where e.exId == exId { for s in e.sets where s.isDone { if let r = s.reps, r > 0, let k = s.kg, k > (m[r]?.kg ?? 0) { m[r] = SetRecord(reps: r, kg: k, wId: w.id) } } } }
    return m.values.sorted { $0.reps < $1.reps }
}

/// Last logged sets of an exercise; with `.routine` only sessions of the same routine count.
func lastSets(_ ws: [Workout], _ exId: String, _ mode: PrevMode, _ routineId: String? = nil, before: Double = .infinity) -> [WSet] {
    var best: Workout?
    for w in ws where w.start < before && (mode == .any || routineId == nil || w.routineId == routineId) && w.start > (best?.start ?? -.infinity) { if w.exs.contains(where: { $0.exId == exId && $0.sets.contains { $0.isDone } }) { best = w } }
    return best?.exs.filter { $0.exId == exId }.flatMap(\.sets).filter(\.isDone) ?? []
}
/// Warm-ups line up with warm-ups, working sets with working sets.
func matchPrev(_ prev: [WSet], _ sets: [WSet], _ i: Int) -> WSet? {
    guard sets.indices.contains(i) else { return nil }; let warm = sets[i].type == .warmup, n = sets[..<i].filter { ($0.type == .warmup) == warm }.count, p = prev.filter { ($0.type == .warmup) == warm }
    return n < p.count ? p[n] : nil
}

let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.locale = Locale(identifier: "en_US_POSIX"); return c }()
func dayKey(_ d: Date) -> String { let c = cal.dateComponents([.year, .month, .day], from: d); return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!) }
func fromKey(_ k: String) -> Date { let p = k.split(separator: "-").compactMap { Int($0) }; guard p.count == 3 else { return Date(timeIntervalSince1970: 0) }; return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) ?? Date(timeIntervalSince1970: 0) }
/// 0 = Sunday … 6 = Saturday.
func weekday(_ d: Date) -> Int { cal.component(.weekday, from: d) - 1 }
func addDays(_ d: Date, _ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: d)! }
func weekStart(_ d: Date, _ first: Int) -> Date { let s = cal.startOfDay(for: d); return addDays(s, -((weekday(s) - first + 7) % 7)) }
func monthStart(_ d: Date, _ off: Int = 0) -> Date { cal.date(byAdding: .month, value: off, to: cal.date(from: cal.dateComponents([.year, .month], from: d))!)! }
/// Consecutive weeks with a workout. The current week does not break the streak until it ends.
func streakWeeks(_ ws: [Workout], _ first: Int, now: Date = Date()) -> Int {
    let weeks = Set(ws.filter { $0.start <= now.ms }.map { dayKey(weekStart($0.date, first)) }); var c = weekStart(now, first), n = 0
    if !weeks.contains(dayKey(c)) { c = addDays(c, -7) }
    while weeks.contains(dayKey(c)) { n += 1; c = addDays(c, -7) }
    return n
}
func restDays(_ ws: [Workout], now: Date = Date()) -> Int? { guard let l = ws.map(\.start).filter({ $0 <= now.ms }).max() else { return nil }; return cal.dateComponents([.day], from: cal.startOfDay(for: Date(ms: l)), to: cal.startOfDay(for: now)).day }

/// Primary muscle = 1 set, each secondary muscle = 0.5.
func muscleSets(_ ws: [[WEx]], _ map: ExMap, _ warm: Bool = true) -> [String: Double] {
    var o: [String: Double] = [:]
    for exs in ws { for e in exs { guard let ex = map[e.exId] else { continue }; let n = Double(e.sets.filter { counted($0, warm) }.count); if n == 0 { continue }; o[ex.m, default: 0] += n; for m in ex.s { o[m, default: 0] += n / 2 } } }
    return o
}
let muscleGroups: [(id: String, m: [String])] = [("back", ["lats", "upper_back", "lower_back", "traps"]), ("chest", ["chest"]), ("core", ["abdominals"]), ("shoulders", ["shoulders", "neck"]), ("arms", ["biceps", "triceps", "forearms"]), ("legs", ["quadriceps", "hamstrings", "glutes", "calves", "adductors", "abductors"])]
let legMuscles = muscleGroups[5].m
func groupSets(_ m: [String: Double]) -> [String: Double] { Dictionary(uniqueKeysWithValues: muscleGroups.map { g in (g.id, g.m.reduce(0) { $0 + (m[$1] ?? 0) }) }) }

/// Closest loadable weight when every plate type is available in unlimited pairs. Values share one unit.
struct Load: Equatable { var perSide: [Double]; var total: Double }
func plateLoad(_ target: Double, bar: Double, plates: [Double]) -> Load {
    let K = 1000.0, ps = Array(Set(plates)).filter { $0 > 0 }.sorted(by: >), side = min(max(0, (target - bar) / 2), 1000); if ps.isEmpty || side <= 0 { return Load(perSide: [], total: bar) }
    func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
    let unit = ps.map { Int(($0 * K).rounded()) }.reduce(0, gcd), top = Int(((side * K + ps[0] * K) / Double(unit)).rounded(.up)), inf = Int.max / 2
    var cnt = [Int](repeating: inf, count: top + 1), from = [Int](repeating: 0, count: top + 1); cnt[0] = 0; let us = ps.map { Int(($0 * K).rounded()) / unit }
    if top > 0 { for i in 1...top { for (j, u) in us.enumerated() where u <= i && cnt[i - u] + 1 < cnt[i] { cnt[i] = cnt[i - u] + 1; from[i] = j } } }
    let want = side * K / Double(unit); var bi = 0; for i in 0...top where cnt[i] < inf && abs(Double(i) - want) < abs(Double(bi) - want) - 1e-9 { bi = i }
    var out: [Double] = []; while bi > 0 { out.append(ps[from[bi]]); bi -= us[from[bi]] }
    out.sort(by: >); return Load(perSide: out, total: rnd(bar + 2 * out.reduce(0, +), 3))
}
func roundTo(_ v: Double, _ step: Double) -> Double { step > 0 ? rnd((v / step).rounded() * step, 3) : v }
func warmups(_ target: Double, _ method: [WarmStep], step: Double, bar: Double) -> [(w: Double, reps: Int)] { method.map { (max(bar, roundTo(target * Double($0.pct) / 100, step)), $0.reps) } }

func elapsed(_ a: Active, _ now: Double = nowMs()) -> Int { max(0, Int(((a.pausedAt ?? now) - a.start - a.pausedMs) / 1000)) }

/// After ticking a set: where a superset continues.
func nextInSuperset(_ exs: [WEx], _ i: Int) -> Int? {
    guard let ss = exs[i].ss else { return nil }; let idx = exs.indices.filter { exs[$0].ss == ss }, at = idx.firstIndex(of: i)!
    for n in 1...idx.count { let k = idx[(at + n) % idx.count]; if k != i && exs[k].sets.contains(where: { !$0.isDone }) { return k } }
    return nil
}
/// Groups with one member are not supersets.
func cleanSupersets(_ exs: [WEx]) -> [WEx] { var c: [Int: Int] = [:]; exs.forEach { if let s = $0.ss { c[s, default: 0] += 1 } }; return exs.map { e in var e = e; if let s = e.ss, c[s]! < 2 { e.ss = nil }; return e } }
/// Rest starts after a set unless the next set is a drop set.
func shouldRest(_ e: WEx, _ i: Int) -> Bool { e.rest > 0 && !(e.sets.indices.contains(i + 1) && e.sets[i + 1].type == .dropset) }
/// The "update routine?" question only appears for structural changes.
func structureChanged(_ a: [WEx], _ b: [WEx]) -> Bool { a.map { [$0.exId] + $0.sets.map(\.type.rawValue) } != b.map { [$0.exId] + $0.sets.map(\.type.rawValue) } }
func setValid(_ s: WSet, _ t: ExType) -> Bool {
    if t.hasReps { return (s.reps ?? 0) > 0 }
    if t == .distance_duration { return (s.m ?? 0) > 0 || (s.sec ?? 0) > 0 }
    if t == .short_distance_weight { return (s.m ?? 0) > 0 }
    return (s.sec ?? 0) > 0
}
/// Progressive overload: when every working set reached the top of the range, add weight.
func overload(_ prev: [WSet], _ repsMax: Int, _ ex: Exercise) -> (kg: Double, up: Bool)? {
    let work = prev.filter { $0.type == .normal && ($0.kg ?? 0) > 0 && ($0.reps ?? 0) > 0 }; guard let kg = work.compactMap(\.kg).max() else { return nil }
    let up = work.allSatisfy { $0.reps! >= repsMax && $0.kg! >= kg }, lower = legMuscles.contains(ex.m) || ex.m == "lower_back", step = ex.eq == "dumbbell" ? 2.0 : lower ? 5 : 2.5
    return (up ? rnd(kg + step) : kg, up)
}
func setLabel(_ t: SetType, _ n: Int) -> String { switch t { case .warmup: return "W"; case .dropset: return "D"; case .failure: return "F"; default: return String(n) } }
func workNumber(_ sets: [WSet], _ i: Int) -> Int { sets[...i].filter { $0.type == .normal || $0.type == .failure }.count }
/// What gets stored: only ticked sets, and only exercises that still have some. Ids are kept.
func doneOnly(_ exs: [WEx]) -> [WEx] { exs.map { e in var e = e; e.sets = e.sets.filter(\.isDone).map { s in var s = s; s.hint = nil; return s }; return e }.filter { !$0.sets.isEmpty } }
func cloneExs(_ exs: [WEx], keepDone: Bool = false) -> [WEx] { exs.map { e in var e = e; e.id = uid(); e.sets = e.sets.map { s in var s = s; s.id = uid(); if !keepDone { s.done = nil; s.rpe = nil }; return s }; return e } }
