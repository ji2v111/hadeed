import Foundation
import Observation

/// Everything the app knows, kept in memory and written to the phone one file per record. Used from the main thread only.
@Observable final class Store {
    static var shared = Store(dir: Store.defaultDir)
    static var defaultDir: URL { FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("hadeed") }

    private(set) var workouts: [String: Workout] = [:]
    private(set) var routines: [String: Routine] = [:]
    private(set) var folders: [String: Folder] = [:]
    private(set) var measures: [String: Measure] = [:]
    private(set) var custom: [String: Exercise] = [:]
    var settings = Settings() { didSet { if settings != oldValue { file("settings", settings); onChange?() } } }
    var active: Active? { didSet { if active != oldValue { file("active", active) } } }
    var rest: Rest? { didSet { if rest != oldValue { file("rest", rest) } } }
    /// A write that the phone refused, usually because it is full.
    var storageError: String?

    @ObservationIgnored let dir: URL
    /// Told about every change that sync cares about.
    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored private let queue = DispatchQueue(label: "store", qos: .utility)
    @ObservationIgnored private var sortedCache: [Workout]?
    @ObservationIgnored private var mapCache: ExMap?
    @ObservationIgnored private var recCache: (warm: Bool, r: Records)?
    @ObservationIgnored private var lastCache: [String: [WSet]] = [:]

    init(dir: URL) {
        self.dir = dir; let fm = FileManager.default; for c in Coll.allCases { try? fm.createDirectory(at: dir.appendingPathComponent(c.rawValue), withIntermediateDirectories: true) }; try? fm.createDirectory(at: dir.appendingPathComponent("media"), withIntermediateDirectories: true)
        workouts = read(Workout.self); routines = read(Routine.self); folders = read(Folder.self); measures = read(Measure.self); custom = read(Exercise.self)
        if let d = try? Data(contentsOf: url("settings")) { settings = Settings.load(d) }
        active = one("active"); rest = one("rest")
    }
    private func url(_ n: String) -> URL { dir.appendingPathComponent(n + ".json") }
    private func one<T: Decodable>(_ n: String) -> T? { (try? Data(contentsOf: url(n))).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
    private func read<T: Record>(_ t: T.Type) -> [String: T] {
        let f = (try? FileManager.default.contentsOfDirectory(at: dir.appendingPathComponent(T.coll.rawValue), includingPropertiesForKeys: nil)) ?? []; var o: [String: T] = [:]; let dec = JSONDecoder()
        for u in f where u.pathExtension == "json" { if let d = try? Data(contentsOf: u), let v = try? dec.decode(T.self, from: d) { o[v.id] = v } }
        return o
    }
    private func name(_ c: Coll, _ id: String) -> String { c.rawValue + "/" + (id.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_"))) ?? "x") }
    private func file<T: Encodable>(_ n: String, _ v: T?) {
        let u = url(n), d = v.flatMap { try? JSONEncoder().encode($0) }
        queue.async { [weak self] in let me = self
            do { if let d { try d.write(to: u, options: .atomic) } else if FileManager.default.fileExists(atPath: u.path) { try FileManager.default.removeItem(at: u) } } catch { let m = error.localizedDescription; DispatchQueue.main.async { me?.storageError = m } }
        }
    }
    /// Waits until everything is on disk.
    func flush() { queue.sync {} }
    private func touched(_ c: Coll) { if c == .workouts { sortedCache = nil; lastCache = [:] }; if c == .custom { mapCache = nil }; if c == .workouts || c == .custom { recCache = nil }; onChange?() }

    func put(_ v: Workout) { workouts[v.id] = v; file(name(.workouts, v.id), v); touched(.workouts) }
    func put(_ v: Routine) { routines[v.id] = v; file(name(.routines, v.id), v); touched(.routines) }
    func put(_ v: Folder) { folders[v.id] = v; file(name(.folders, v.id), v); touched(.folders) }
    func put(_ v: Measure) { measures[v.id] = v; file(name(.measures, v.id), v); touched(.measures) }
    func put(_ v: Exercise) { custom[v.id] = v; file(name(.custom, v.id), v); touched(.custom) }
    func del(_ c: Coll, _ id: String) {
        switch c { case .workouts: workouts[id] = nil; case .routines: routines[id] = nil; case .folders: folders[id] = nil; case .measures: measures[id] = nil; case .custom: custom[id] = nil }
        file(name(c, id), nil as String?); touched(c)
    }
    func wipe() {
        for c in Coll.allCases { ids(c).forEach { del(c, $0) } }; active = nil; rest = nil; let l = settings.lang, th = settings.theme; settings = Settings(); settings.lang = l; settings.theme = th; settings.chosen = true
        let m = dir.appendingPathComponent("media"); queue.async { try? FileManager.default.removeItem(at: m); try? FileManager.default.createDirectory(at: m, withIntermediateDirectories: true) }
    }
    func ids(_ c: Coll) -> [String] { switch c { case .workouts: return Array(workouts.keys); case .routines: return Array(routines.keys); case .folders: return Array(folders.keys); case .measures: return Array(measures.keys); case .custom: return Array(custom.keys) } }
    func mediaURL(_ uri: String) -> URL { dir.appendingPathComponent(uri) }

    /* ---------- derived ---------- */
    var exMap: ExMap { let c = custom; if let m = mapCache { return m }; let m = Library.map.merging(c) { $1 }; mapCache = m; return m }
    func ex(_ id: String) -> Exercise? { custom[id] ?? Library.map[id] }
    /// Newest first.
    var sorted: [Workout] { let w = workouts; if let s = sortedCache { return s }; let s = w.values.sorted { $0.start > $1.start }; sortedCache = s; return s }
    var records: Records { let w = workouts, c = custom, warm = settings.countWarmups; _ = c; if let r = recCache, r.warm == warm { return r.r }; let r = computeRecords(Array(w.values), exMap, warm); recCache = (warm, r); return r }
    var routineList: [Routine] { routines.values.sorted { ($0.idx, $0.id) < ($1.idx, $1.id) } }
    var folderList: [Folder] { folders.values.sorted { ($0.idx, $0.id) < ($1.idx, $1.id) } }
    var measureList: [Measure] { measures.values.sorted { $0.date > $1.date } }
    func latestBW(before: Double = .infinity) -> Double? { measureList.first { ($0[.weight] ?? 0) > 0 && fromKey($0.date).ms <= max(before, 0) }?[.weight] ?? measureList.first { ($0[.weight] ?? 0) > 0 && before == .infinity }?[.weight] }
    func total(_ w: Workout) -> Totals { totals(w.exs, exMap, settings.countWarmups, w.bw) }
    func last(_ exId: String, _ routineId: String? = nil, before: Double = .infinity) -> [WSet] {
        let ws = sorted, mode = settings.prev, k = "\(exId)|\(mode)|\(routineId ?? "")|\(before)"; if let c = lastCache[k] { return c }; let r = lastSets(ws, exId, mode, routineId, before: before); lastCache[k] = r; return r
    }
    var nextIdx: Int { (routines.values.map(\.idx).max() ?? -1) + 1 }

    /* ---------- building workouts ---------- */
    /// Routine targets win when present; otherwise the last logged values are filled in.
    func prefill(_ exs: [WEx], routineId: String?, trainer: Bool) -> [WEx] {
        cloneExs(exs).map { e in
            let p = last(e.exId, routineId), x = ex(e.exId), up = trainer ? x.flatMap { overload(p, e.sets.compactMap { $0.repsMax ?? $0.reps }.max() ?? 0, $0) } : nil; var o = e
            o.sets = e.sets.indices.map { i in
                var s = e.sets[i]; let q = matchPrev(p, e.sets, i), range = s.repsMax != nil && s.repsMax != 0 && s.repsMax != s.reps
                if let up, s.type == .normal { s.kg = up.kg } else if s.kg == nil, x?.type.hasWeight == true { s.kg = q?.kg }
                if range { s.hint = "\(s.reps ?? 0)-\(s.repsMax!)"; s.reps = nil } else if s.reps == nil { s.reps = q?.reps }
                s.sec = s.sec ?? q?.sec; s.m = s.m ?? q?.m; return s
            }
            return o
        }
    }
    /// A fresh exercise block: same set count as last time, one empty set when never done.
    func makeEx(_ id: String, edit: Bool = false) -> WEx {
        let p = edit ? [] : lastSets(sorted, id, .any); let sets = p.isEmpty ? [WSet(done: edit ? true : nil)] : p.map { s in var s = s; s.id = uid(); s.done = nil; s.rpe = nil; return s }
        return WEx(exId: id, rest: settings.restFor[id] ?? settings.defaultRest, sets: sets)
    }
    /// The routine as it was actually trained: structure from the workout, rep ranges from the routine.
    func updated(_ r: Routine, from exs: [WEx]) -> Routine {
        var r = r; let old = r.exs
        r.exs = exs.map { e in let o = old.first { $0.exId == e.exId }; var n = e; n.id = uid(); n.note = o?.note
            n.sets = e.sets.enumerated().map { i, q in let t = o.flatMap { $0.sets.indices.contains(i) ? $0.sets[i] : nil }, range = (t?.repsMax ?? 0) > 0; return WSet(type: q.type, kg: q.kg, reps: range ? t?.reps : q.reps, repsMax: range ? t?.repsMax : nil, sec: q.sec, m: q.m) }; return n }
        return r
    }
}
