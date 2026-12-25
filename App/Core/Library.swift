import Foundation

struct ProgramItem: Decodable, Hashable { var name: String; var sets: Int; var lo: Int; var hi: Int; var rest: Int
    init(from d: Decoder) throws { var c = try d.unkeyedContainer(); name = try c.decode(String.self); sets = try c.decode(Int.self); lo = try c.decode(Int.self); hi = try c.decode(Int.self); rest = try c.decode(Int.self) } }
struct ProgramDay: Decodable, Hashable { var ar: String; var en: String; var x: [ProgramItem]; var title: String { t(ar, en) } }
struct Program: Decodable, Identifiable, Hashable { var id: String; var ar: String; var en: String; var dAr: String; var dEn: String; var level: String; var goal: String; var gear: String; var cat: String? = nil; var routines: [ProgramDay]; var title: String { t(ar, en) } }

/// The bundled exercise list, programs and trainer tables.
enum Library {
    static var dir: URL = Bundle.main.resourceURL ?? URL(fileURLWithPath: ".")
    private static func read<T: Decodable>(_ n: String, _ f: T) -> T { for p in ["\(n).json", "data/\(n).json"] { if let d = try? Data(contentsOf: dir.appendingPathComponent(p)), let v = try? JSONDecoder().decode(T.self, from: d) { return v } }; return f }
    static let all: [Exercise] = read("exercises", [])
    static let programs: [Program] = read("programs", [])
    static let pool: [String: [String: [String]]] = read("trainer", [:])
    static let map: ExMap = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    static let byName: [String: Exercise] = Dictionary(all.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
}
let levels = ["beginner", "intermediate", "advanced"], goals = ["muscle", "strength", "fitness"], gears = ["gym", "dumbbell", "none"]
func levelName(_ k: String) -> String { k == "beginner" ? t("مبتدئ", "Beginner") : k == "intermediate" ? t("متوسط", "Intermediate") : t("متقدم", "Advanced") }
func goalName(_ k: String) -> String { k == "muscle" ? t("بناء عضل", "Build muscle") : k == "strength" ? t("قوة", "Strength") : t("لياقة", "Fitness") }
func gearName(_ k: String) -> String { k == "gym" ? t("نادي كامل", "Full gym") : k == "dumbbell" ? t("دمبل", "Dumbbells") : t("بدون معدات", "No equipment") }
extension ProgramDay {
    func build(folderId: String?, idx: Int) -> Routine {
        Routine(title: title, folderId: folderId, idx: idx, exs: x.compactMap { i in guard let ex = Library.byName[i.name] else { return nil }
            return WEx(exId: ex.id, rest: i.rest, sets: (0..<i.sets).map { _ in ex.type.hasTime ? WSet(sec: i.lo) : WSet(reps: i.lo, repsMax: i.hi > i.lo ? i.hi : nil) }) })
    }
    /// The same day as if it were done, for muscle maps.
    var asDone: [WEx] { x.compactMap { i in Library.byName[i.name].map { ex in WEx(exId: ex.id, sets: (0..<i.sets).map { _ in WSet(done: true) }) } } }
}

/* ---------- trainer: fixed rules, no AI ---------- */
struct TrainerInput: Codable, Hashable { var goal = "muscle"; var level = "beginner"; var gear = "gym"; var days = 3; var mins = 60; var focus = "balanced"; var cardio = false }
let trainerFocus: [(id: String, slot: String?)] = [("balanced", nil), ("chest", "fly"), ("back", "row"), ("shoulders", "lateral"), ("arms", "curl"), ("legs", "quad"), ("glutes", "glute"), ("core", "core")]
func focusName(_ k: String) -> String { k == "balanced" ? t("متوازن", "Balanced") : k == "glutes" ? muscleName(k) : groupName(k) }
private let full = [["squat", "press", "row", "ohp", "ham", "curl", "core"], ["hinge", "incline", "pull", "lateral", "quad", "tri", "core"], ["squat", "row", "press", "glute", "rear", "calf", "core"]]
private let up = [["press", "row", "ohp", "pull", "lateral", "curl", "tri"], ["incline", "pull", "fly", "row", "rear", "tri", "curl"]], lo = [["squat", "hinge", "quad", "ham", "calf", "core"], ["hinge", "squat", "glute", "quad", "calf", "core"]]
private let compound: Set = ["squat", "hinge", "press", "incline", "row", "pull", "ohp"]
func trainerPlan(_ days: Int) -> [(title: String, slots: [String])] {
    let F = { (i: Int) in (t("جسم كامل \(["أ", "ب", "ج"][i % 3])", "Full Body \(["A", "B", "C"][i % 3])"), full[i % 3]) }, U = { (i: Int) in (t("علوي \(i + 1)", "Upper \(i + 1)"), up[i]) }, L = { (i: Int) in (t("سفلي \(i + 1)", "Lower \(i + 1)"), lo[i]) }
    let P = [(t("دفع", "Push"), ["press", "ohp", "incline", "lateral", "fly", "tri"]), (t("سحب", "Pull"), ["pull", "row", "rear", "curl", "core"]), (t("أرجل", "Legs"), ["squat", "hinge", "quad", "ham", "calf", "core"])]
    if days <= 3 { return (0..<max(1, days)).map(F) }; if days == 4 { return [U(0), L(0), U(1), L(1)] }; if days == 5 { return P + [U(1), L(1)] }
    return P + P.map { ($0.0 + " 2", $0.1) }
}
func trainerBuild(_ a: TrainerInput) -> [Routine] {
    let n = a.level == "advanced" ? 4 : 3, c = a.goal == "strength" ? (4, 6) : a.goal == "muscle" ? (6, 10) : (10, 15), i = a.goal == "strength" ? (8, 12) : a.goal == "muscle" ? (10, 15) : (12, 20)
    let restC = a.goal == "strength" ? 180 : a.goal == "muscle" ? 120 : 60, restI = a.goal == "fitness" ? 45 : 75; var uses: [String: Int] = [:]
    return trainerPlan(a.days).map { day in
        var slots = day.slots; if let f = trainerFocus.first(where: { $0.id == a.focus })?.slot, a.days <= 3 || slots.contains(f) || (f == "curl" && slots.contains("tri")) { slots.insert(f, at: min(3, slots.count)) }
        var left = a.mins * 60 - 300 - (a.cardio ? 600 : 0), exs: [WEx] = [], used = Set<String>()
        for s in slots {
            let opts = (Library.pool[s]?[a.gear] ?? []).compactMap { Library.byName[$0] }.filter { !used.contains($0.id) }; if opts.isEmpty { continue }
            let k = uses[s] ?? 0; uses[s] = k + 1; let ex = opts[k % opts.count], comp = compound.contains(s), rest = comp ? restC : restI, cost = n * (45 + rest)
            if exs.count >= 3 && cost > left { continue }; left -= cost; used.insert(ex.id); let r = comp ? c : i
            exs.append(WEx(exId: ex.id, rest: rest, sets: (0..<n).map { _ in ex.type == .duration ? WSet(sec: 40) : WSet(reps: r.0, repsMax: r.1) }))
        }
        if a.cardio, let ex = Library.byName[a.gear == "gym" ? "Treadmill" : "Running"] { exs.append(WEx(exId: ex.id, sets: [WSet(sec: 600)])) }
        return Routine(title: day.title, exs: exs, trainer: true)
    }
}

/* ---------- search ---------- */
func searchKey(_ s: String) -> String {
    var o = ""; for c in s.lowercased() { switch c { case "أ", "إ", "آ": o.append("ا"); case "ة": o.append("ه"); case "ى": o.append("ي"); case "a"..."z", "0"..."9", " ": o.append(c); default: if let u = c.unicodeScalars.first?.value, (0x0621...0x064A).contains(u) { o.append(c) } } }; return o
}

/* ---------- routine codes ---------- */
struct CodeError: Error {}
func routineCode(_ rs: [Routine], title: String? = nil, custom: [String: Exercise]) -> String {
    let r: [[String: Any]] = rs.map { r in
        var o: [String: Any] = ["t": r.title, "x": r.exs.map { e -> [String: Any] in
            var x: [String: Any] = ["i": e.exId, "r": e.rest, "q": e.sets.map { q -> [Any] in [q.type.rawValue, q.repsMax != nil ? q.reps as Any? ?? NSNull() : NSNull(), q.repsMax as Any? ?? NSNull(), q.sec as Any? ?? NSNull()] }]
            if let s = e.ss { x["s"] = s }; if let n = e.note { x["n"] = n }
            if var c = custom[e.exId] { c.image = nil; if let d = try? JSONEncoder().encode(c), let j = try? JSONSerialization.jsonObject(with: d) { x["c"] = j } }
            return x }]
        if let n = r.notes { o["n"] = n }; return o }
    var o: [String: Any] = ["r": r]; if let title { o["title"] = title }
    let s = (try? JSONSerialization.data(withJSONObject: o, options: .sortedKeys)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    return "HADEED1:" + (s.addingPercentEncoding(withAllowedCharacters: .alphanumerics.intersection(CharacterSet(charactersIn: "\u{0}"..."\u{7F}")).union(CharacterSet(charactersIn: "-_.!~*'()"))) ?? "")
}
func parseRoutineCode(_ text: String) throws -> (title: String?, routines: [Routine], custom: [Exercise]) {
    guard let i = text.range(of: "HADEED1:") else { throw CodeError() }; let raw = String(text[i.upperBound...].prefix { !$0.isWhitespace })
    guard let s = raw.removingPercentEncoding, let d = try JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any], let list = d["r"] as? [[String: Any]], !list.isEmpty else { throw CodeError() }
    var custom: [Exercise] = []
    let rs = try list.map { r -> Routine in
        guard let xs = r["x"] as? [[String: Any]] else { throw CodeError() }
        return Routine(title: r["t"] as? String ?? "", notes: r["n"] as? String, exs: try xs.map { e in
            guard let id = e["i"] as? String else { throw CodeError() }
            if let c = e["c"] as? [String: Any], let j = try? JSONSerialization.data(withJSONObject: c), var x = try? JSONDecoder().decode(Exercise.self, from: j) { x.id = id; x.custom = true; x.image = nil; custom.append(x) }
            return WEx(exId: id, note: e["n"] as? String, rest: min(3600, max(0, e["r"] as? Int ?? 0)), ss: e["s"] as? Int, sets: (e["q"] as? [[Any]] ?? []).map { q in let g = { (n: Int) in q.count > n ? q[n] as? Int : nil }; return WSet(type: SetType(rawValue: q.first as? String ?? "") ?? .normal, reps: g(1), repsMax: g(2), sec: g(3)) })
        })
    }
    return (d["title"] as? String, rs, custom)
}
