import Foundation
import Observation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/* ---------- what leaves the phone: every collection except private workouts, and never a photo or a file path ---------- */
private let sortedEnc: JSONEncoder = { let e = JSONEncoder(); e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]; return e }()
func hash64(_ d: Data) -> String { var h: UInt64 = 0xcbf29ce484222325; for b in d { h = (h ^ UInt64(b)) &* 0x100000001b3 }; return String(h, radix: 36) }
struct Up { var c: Coll; var i: String; var d: Data }
struct Diff { var up: [Up] = []; var del: [(c: Coll, i: String)] = []; var now: [String: String] = [:]; var count: Int { up.count + del.count } }

extension Store {
    /// The record as the server may see it, or nil when it must stay here.
    func clean(_ c: Coll, _ i: String) -> Data? {
        switch c {
        case .workouts: guard var w = workouts[i], w.isPrivate != true else { return nil }; w.media = nil; w.isPrivate = nil; return try? sortedEnc.encode(w)
        case .routines: return routines[i].flatMap { try? sortedEnc.encode($0) }
        case .folders: return folders[i].flatMap { try? sortedEnc.encode($0) }
        case .measures: guard var m = measures[i] else { return nil }; m.photo = nil; return try? sortedEnc.encode(m)
        case .custom: guard var e = custom[i] else { return nil }; e.image = nil; return try? sortedEnc.encode(e)
        }
    }
    private func version(_ c: Coll, _ i: String) -> Int { var h = Hasher(); switch c { case .workouts: h.combine(workouts[i]); case .routines: h.combine(routines[i]); case .folders: h.combine(folders[i]); case .measures: h.combine(measures[i]); case .custom: h.combine(custom[i]) }; return h.finalize() }
    func has(_ c: Coll, _ i: String) -> Bool { switch c { case .workouts: return workouts[i] != nil; case .routines: return routines[i] != nil; case .folders: return folders[i] != nil; case .measures: return measures[i] != nil; case .custom: return custom[i] != nil } }

    func diff(_ sent: [String: String], cache: inout [String: (v: Int, h: String?)]) -> Diff {
        var o = Diff()
        for c in Coll.allCases { for i in ids(c) {
            let k = "\(c.rawValue):\(i)", v = version(c, i); if cache[k]?.v != v { cache[k] = (v, clean(c, i).map(hash64)) }; guard let h = cache[k]!.h else { continue }
            o.now[k] = h; if sent[k] != h, let d = clean(c, i) { o.up.append(Up(c: c, i: i, d: d)) }
        } }
        for k in sent.keys where o.now[k] == nil { let p = k.split(separator: ":", maxSplits: 1); if p.count == 2, let c = Coll(rawValue: String(p[0])) { o.del.append((c, String(p[1]))) } }
        return o
    }
    /// Applies what came from the server. A record edited here meanwhile is left alone and wins on the next round.
    func merge(_ items: [(c: Coll, i: String, d: Data?)], _ sent: inout [String: String]) -> Int {
        var n = 0; let dec = JSONDecoder()
        for (c, i, d) in items {
            let k = "\(c.rawValue):\(i)"; if has(c, i) { guard let cl = clean(c, i), hash64(cl) == sent[k] else { continue } } else if sent[k] != nil { continue }
            guard let d else { del(c, i); sent[k] = nil; n += 1; continue }
            switch c {
            case .workouts: guard var x = try? dec.decode(Workout.self, from: d) else { continue }; x.id = i; x.media = workouts[i]?.media; x.isPrivate = nil; put(x)
            case .routines: guard var x = try? dec.decode(Routine.self, from: d) else { continue }; x.id = i; put(x)
            case .folders: guard var x = try? dec.decode(Folder.self, from: d) else { continue }; x.id = i; put(x)
            case .measures: guard var x = try? dec.decode(Measure.self, from: d) else { continue }; x.id = i; x.photo = measures[i]?.photo; put(x)
            case .custom: guard var x = try? dec.decode(Exercise.self, from: d) else { continue }; x.id = i; x.custom = true; x.image = custom[i]?.image; put(x)
            }
            sent[k] = clean(c, i).map(hash64); n += 1
        }
        return n
    }
}

/* ---------- the engine ---------- */
enum SyncErr: String, Error { case net, key, url, server }
/// Sends one request to `<server>/sync`. Replaced in tests.
typealias Transport = (_ url: String, _ key: String, _ method: String, _ body: Data?) async throws -> Data
let httpTransport: Transport = { url, key, method, body in
    guard let u = URL(string: url + "/sync") else { throw SyncErr.url }; var r = URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25); r.httpMethod = method; r.httpBody = body
    r.setValue("Bearer \(key)", forHTTPHeaderField: "authorization"); r.setValue("application/json", forHTTPHeaderField: "content-type")
    let out: (Data, URLResponse); do { out = try await URLSession.shared.data(for: r) } catch { throw SyncErr.net }
    switch (out.1 as? HTTPURLResponse)?.statusCode ?? 0 { case 200: return out.0; case 401: throw SyncErr.key; case 404: throw SyncErr.url; default: throw SyncErr.server }
}
func cleanURL(_ s: String) -> String? {
    var x = s.trimmingCharacters(in: .whitespacesAndNewlines); while x.hasSuffix("/") { x.removeLast() }; if x.hasSuffix("/mcp") { x.removeLast(4) }; if !x.lowercased().hasPrefix("http://") && !x.lowercased().hasPrefix("https://") { x = "https://" + x }
    guard let c = URLComponents(string: x), let h = c.host, !h.isEmpty, c.scheme == "https" || ["localhost", "127.0.0.1"].contains(h) else { return nil }; return "\(c.scheme!)://\(h)" + (c.port.map { ":\($0)" } ?? "")
}

/// Keeps the phone and the server equal. Everything is saved here first; this only copies it out when there is internet.
@MainActor @Observable final class Syncer {
    struct Meta: Codable { var url: String, since = 0.0, sent: [String: String] = [:], last: Double? = nil }
    private(set) var url: String?
    private(set) var busy = false
    private(set) var last: Double?
    private(set) var err: SyncErr?
    private(set) var pulled = 0
    /// Changes on this phone that the server does not have yet.
    private(set) var pending = 0
    /// Set by the network monitor.
    var online = true { didSet { if online && !oldValue { attempt = 0; if url != nil { Task { await sync() } } } } }
    enum State { case unlinked, offline, busy, failed, waiting, synced }
    var state: State { url == nil ? .unlinked : busy ? .busy : !online ? .offline : err != nil ? .failed : pending > 0 ? .waiting : .synced }

    @ObservationIgnored let store: Store
    @ObservationIgnored let send: Transport
    @ObservationIgnored let saveKey: (String?) -> Void
    @ObservationIgnored private var meta: Meta?
    @ObservationIgnored private var key = ""
    @ObservationIgnored private var epoch = 0
    @ObservationIgnored private var attempt = 0
    @ObservationIgnored private var again = false
    @ObservationIgnored private var applying = false
    @ObservationIgnored private var running: Task<Bool, Never>?
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var cache: [String: (v: Int, h: String?)] = [:]
    /// Seconds to wait after a change, and after each failed try.
    @ObservationIgnored var settle = 2.0
    @ObservationIgnored var backoff: [Double] = [5, 15, 45, 120, 300]
    private var file: URL { store.dir.appendingPathComponent("sync.json") }

    init(store: Store, key: String?, send: @escaping Transport = httpTransport, saveKey: @escaping (String?) -> Void = { _ in }) {
        self.store = store; self.send = send; self.saveKey = saveKey
        if let d = try? Data(contentsOf: file), let m = try? JSONDecoder().decode(Meta.self, from: d) { meta = m; self.key = key ?? ""; url = m.url; last = m.last; err = key == nil ? .key : nil }
        count(); store.onChange = { [weak self] in MainActor.assumeIsolated { self?.changed() } }
    }
    private func save() { if let meta, let d = try? JSONEncoder().encode(meta) { try? d.write(to: file, options: .atomic) } else { try? FileManager.default.removeItem(at: file) } }
    private func count() { pending = meta.map { store.diff($0.sent, cache: &cache).count } ?? 0 }
    private func changed() { guard meta != nil, !applying else { return }; count(); if running != nil { again = true } else { later(settle) } }
    private func later(_ s: Double) { timer?.cancel(); timer = Task { [weak self] in try? await Task.sleep(nanoseconds: UInt64(s * 1e9)); if !Task.isCancelled { await self?.sync() } } }

    @discardableResult func sync() async -> Bool {
        if let r = running { again = true; return await r.value }; guard meta != nil, !key.isEmpty else { return false }; timer?.cancel()
        let r = Task { await go() }; running = r; let ok = await r.value; running = nil; count()
        if ok { attempt = 0; if again { again = false; later(settle) } } else if online, err == .net || err == .server { later(backoff[min(attempt, backoff.count - 1)]); attempt += 1; again = false }
        return ok
    }
    private func go() async -> Bool {
        let me = epoch; guard var m = meta else { return false }; busy = true; err = nil; defer { if me == epoch { busy = false } }
        do {
            var got = 0, more = true
            while more {
                let d = store.diff(m.sent, cache: &cache), up = d.up.prefix(150), del = d.del.prefix(300)
                let raw = try await send(m.url, key, "POST", body(m, Array(up), Array(del))); guard me == epoch else { return false }
                guard let r = try? JSONSerialization.jsonObject(with: raw) as? [String: Any], let rev = r["rev"] as? NSNumber, let items = r["items"] as? [[String: Any]] else { throw SyncErr.url }
                for u in up { let k = "\(u.c.rawValue):\(u.i)"; m.sent[k] = d.now[k] }; for x in del { m.sent["\(x.c.rawValue):\(x.i)"] = nil }
                let list = items.compactMap { x -> (c: Coll, i: String, d: Data?)? in guard let c = (x["c"] as? String).flatMap(Coll.init), let i = x["i"] as? String else { return nil }; return (c, i, (x["d"] as? [String: Any]).flatMap { try? JSONSerialization.data(withJSONObject: $0) }) }
                applying = true; got += store.merge(list, &m.sent); applying = false; m.since = rev.doubleValue; meta = m; save()
                more = r["more"] as? Bool == true || d.up.count > up.count || d.del.count > del.count
            }
            m.last = nowMs(); meta = m; save(); last = m.last; pulled = got; return true
        } catch { if me == epoch { err = error as? SyncErr ?? .server }; return false }
    }
    private func body(_ m: Meta, _ up: [Up], _ del: [(c: Coll, i: String)]) throws -> Data {
        let s = store.settings, o: [String: Any] = ["since": m.since, "up": try up.map { ["c": $0.c.rawValue, "i": $0.i, "d": try JSONSerialization.jsonObject(with: $0.d)] as [String: Any] }, "del": del.map { ["c": $0.c.rawValue, "i": $0.i] },
            "prefs": ["name": s.name, "lang": s.lang.rawValue, "weightUnit": s.weightUnit.rawValue, "distUnit": s.distUnit.rawValue, "bodyUnit": s.bodyUnit.rawValue, "firstDay": s.firstDay, "countWarmups": s.countWarmups, "defaultRest": s.defaultRest, "tz": TimeZone.current.identifier] as [String: Any]]
        return try JSONSerialization.data(withJSONObject: o)
    }
    /// Checks the address and key, then links and sends everything. Returns what is wrong, if anything.
    func link(_ address: String, _ k: String) async -> SyncErr? {
        guard let u = cleanURL(address) else { return .url }; let k = k.trimmingCharacters(in: .whitespacesAndNewlines)
        do { let d = try await send(u, k, "GET", nil); guard (try? JSONSerialization.jsonObject(with: d) as? [String: Any])?["app"] as? String == "hadeed" else { return .url } } catch { return error as? SyncErr ?? .server }
        epoch += 1; running?.cancel(); running = nil; busy = false; key = k; meta = Meta(url: u); url = u; last = nil; err = nil; saveKey(k); save(); count(); Task { await sync() }; return nil
    }
    func unlink() { epoch += 1; timer?.cancel(); running = nil; busy = false; meta = nil; key = ""; saveKey(nil); save(); url = nil; last = nil; err = nil; pulled = 0; pending = 0 }
    /// Removes everything on the server, then disconnects. The phone keeps its data.
    func eraseServer() async -> Bool { guard let m = meta else { return false }; do { _ = try await send(m.url, key, "DELETE", nil) } catch { return false }; unlink(); return true }
}
