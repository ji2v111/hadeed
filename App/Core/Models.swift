import Foundation

// Weights are always stored in kg, distances in meters, durations in seconds and dates in epoch milliseconds,
// so a record means the same thing on the phone, on the server and to Claude.

enum ExType: String, Codable, CaseIterable { case weight_reps, reps_only, weighted_bodyweight, assisted_bodyweight, duration, weight_duration, distance_duration, short_distance_weight }
enum SetType: String, Codable, CaseIterable { case warmup, normal, failure, dropset }
enum PRType: String, Codable, CaseIterable { case weight, orm = "1rm", setvol, sessvol, reps, sessreps, time, dist }

/// JSON numbers may arrive as 8 or 8.0. Both are the integer 8.
extension KeyedDecodingContainer {
    func int(_ k: Key) -> Int? { if let i = try? decodeIfPresent(Int.self, forKey: k) { return i }; guard let d = try? decodeIfPresent(Double.self, forKey: k), d.isFinite, abs(d) < 1e15 else { return nil }; return Int(d.rounded()) }
    func opt<T: Decodable>(_ k: Key, _ t: T.Type = T.self) -> T? { (try? decodeIfPresent(T.self, forKey: k)) ?? nil }
}

struct Exercise: Codable, Identifiable, Hashable {
    var id: String; var name: String; var ar: String? = nil; var eq: String; var type: ExType; var m: String; var s: [String] = []; var steps: [String] = []
    var pop: Int? = nil; var bw: Int? = nil; var custom: Bool? = nil; var image: String? = nil
}
extension Exercise {
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); name = try c.decode(String.self, forKey: .name); ar = c.opt(.ar); eq = c.opt(.eq) ?? "other"; type = c.opt(.type) ?? .weight_reps
        m = c.opt(.m) ?? "other"; s = c.opt(.s) ?? []; steps = c.opt(.steps) ?? []; pop = c.int(.pop); bw = c.int(.bw); custom = c.opt(.custom); image = c.opt(.image)
    }
}

struct WSet: Codable, Identifiable, Hashable {
    var id: String = uid(); var type: SetType = .normal
    var kg: Double? = nil; var reps: Int? = nil; var repsMax: Int? = nil; var sec: Int? = nil; var m: Double? = nil; var rpe: Double? = nil; var done: Bool? = nil; var hint: String? = nil
    var isDone: Bool { done == true }
}
extension WSet {
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = c.opt(.id) ?? uid(); type = c.opt(.type) ?? .normal; kg = c.opt(.kg); reps = c.int(.reps); repsMax = c.int(.repsMax); sec = c.int(.sec); m = c.opt(.m); rpe = c.opt(.rpe); done = c.opt(.done); hint = c.opt(.hint)
    }
}

struct WEx: Codable, Identifiable, Hashable { var id: String = uid(); var exId: String; var note: String? = nil; var rest: Int = 0; var ss: Int? = nil; var sets: [WSet] = [] }
extension WEx {
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = c.opt(.id) ?? uid(); exId = try c.decode(String.self, forKey: .exId); note = c.opt(.note); rest = c.int(.rest) ?? 0; ss = c.int(.ss); sets = c.opt(.sets) ?? []
    }
}

struct Media: Codable, Hashable { enum Kind: String, Codable { case image, video }; var uri: String; var type: Kind }

/// Everything the store keeps in a collection.
protocol Record: Codable, Identifiable, Hashable where ID == String { static var coll: Coll { get } }
enum Coll: String, Codable, CaseIterable { case workouts, routines, folders, measures, custom }

struct Workout: Record {
    static let coll = Coll.workouts
    var id: String = uid(); var title: String; var desc: String? = nil; var start: Double; var dur: Double; var exs: [WEx]; var isPrivate: Bool? = nil; var routineId: String? = nil; var media: [Media]? = nil; var bw: Double? = nil
    enum CodingKeys: String, CodingKey { case id, title, desc, start, dur, exs, isPrivate = "private", routineId, media, bw }
    var date: Date { Date(ms: start) }
}
extension Workout {
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = c.opt(.id) ?? uid(); title = c.opt(.title) ?? ""; desc = c.opt(.desc); start = try c.decode(Double.self, forKey: .start); dur = c.opt(.dur) ?? 0; exs = c.opt(.exs) ?? []; isPrivate = c.opt(.isPrivate); routineId = c.opt(.routineId); media = c.opt(.media); bw = c.opt(.bw)
    }
}

struct Routine: Record { static let coll = Coll.routines; var id: String = uid(); var title: String; var notes: String? = nil; var folderId: String? = nil; var idx: Int = 0; var exs: [WEx]; var trainer: Bool? = nil }
extension Routine {
    init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); id = c.opt(.id) ?? uid(); title = c.opt(.title) ?? ""; notes = c.opt(.notes); folderId = c.opt(.folderId); idx = c.int(.idx) ?? 0; exs = c.opt(.exs) ?? []; trainer = c.opt(.trainer) }
}
struct Folder: Record { static let coll = Coll.folders; var id: String = uid(); var title: String; var idx: Int = 0; var closed: Bool? = nil }
extension Folder { init(from d: Decoder) throws { let c = try d.container(keyedBy: CodingKeys.self); id = c.opt(.id) ?? uid(); title = c.opt(.title) ?? ""; idx = c.int(.idx) ?? 0; closed = c.opt(.closed) } }

enum MeasureKey: String, Codable, CaseIterable { case weight, fat, lean, waist, neck, shoulders, chest, bicepL, bicepR, forearmL, forearmR, abdomen, hips, thighL, thighR, calfL, calfR }
struct Measure: Record {
    static let coll = Coll.measures
    var id: String; var date: String; var v: [String: Double] = [:]; var photo: String? = nil
    subscript(_ k: MeasureKey) -> Double? { get { v[k.rawValue] } set { v[k.rawValue] = newValue } }
}
extension Exercise: Record { static let coll = Coll.custom }

struct Active: Codable, Hashable { var title: String; var start: Double; var exs: [WEx]; var routineId: String? = nil; var pausedAt: Double? = nil; var pausedMs: Double = 0; var forDate: Double? = nil; var bw: Double? = nil }
struct Rest: Codable, Hashable { var end: Double; var total: Double; var exId: String? = nil }

enum Vol: String, Codable, CaseIterable { case high, normal, low, off }
enum WUnit: String, Codable { case kg, lb }
enum DUnit: String, Codable { case km, mi }
enum BUnit: String, Codable { case cm, `in` }
enum PrevMode: String, Codable { case any, routine }
enum Lang: String, Codable { case ar, en }
enum ThemeMode: String, Codable { case system, dark, light }
struct WarmStep: Codable, Hashable { var pct: Int; var reps: Int }

struct Settings: Codable, Equatable {
    /// `nil` until the person chooses on first launch.
    var chosen = false
    var lang = Lang.ar; var theme = ThemeMode.system
    var name = ""; var bio = ""; var avatar: String? = nil; var birth = ""
    var weightUnit = WUnit.kg; var distUnit = DUnit.km; var bodyUnit = BUnit.cm; var firstDay = 6
    var timerSound = "bell"; var timerVol = Vol.normal; var checkVol = Vol.low; var prVol = Vol.normal
    var defaultRest = 90; var prev = PrevMode.any; var warmupCalc = true
    var warmupSets = [WarmStep(pct: 40, reps: 10), WarmStep(pct: 60, reps: 6), WarmStep(pct: 80, reps: 3)]; var plateRound = 2.5; var dbRound = 2.0
    var countWarmups = true; var keepAwake = true; var plateCalc = true; var rpe = false; var smartSS = true; var inlineTimer = true; var livePR = true; var notifyRest = true; var publicDefault = true
    var plates = [25, 20, 15, 10, 5, 2.5, 1.25]; var platesOn = [25, 20, 15, 10, 5, 2.5, 1.25]; var bars = [20.0, 15, 10]; var bar = 20.0
    var unitFor: [String: WUnit] = [:]; var restFor: [String: Int] = [:]; var barFor: [String: Double] = [:]; var pinned: [String: String] = [:]

    /// Reads saved settings over the defaults, so a new version can add a setting without losing the old ones.
    static func load(_ data: Data) -> Settings {
        guard let base = try? JSONSerialization.jsonObject(with: JSONEncoder().encode(Settings())) as? [String: Any], let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return Settings() }
        func make(_ o: [String: Any]) -> Settings? { (try? JSONSerialization.data(withJSONObject: o)).flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } }
        if let s = make(base.merging(saved) { $1 }) { return s }
        // One bad value must not reset the rest.
        var o = base; for (k, v) in saved { var n = o; n[k] = v; if make(n) != nil { o = n } }; if let s = make(o) { return s }
        return Settings()
    }
}

let lbKg = 0.45359237
func nowMs() -> Double { (Date().timeIntervalSince1970 * 1000).rounded() }
extension Date { init(ms: Double) { self.init(timeIntervalSince1970: ms / 1000) }; var ms: Double { (timeIntervalSince1970 * 1000).rounded() } }
func uid() -> String { String(Int(nowMs()), radix: 36) + String((0..<7).map { _ in "abcdefghijklmnopqrstuvwxyz0123456789".randomElement()! }) }
func rnd(_ n: Double, _ d: Int = 2) -> Double { let f = pow(10.0, Double(d)); return ((n + 1e-12) * f).rounded() / f }
