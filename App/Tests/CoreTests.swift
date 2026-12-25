import XCTest
@testable import HadeedCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private let ex = Exercise(id: "bench", name: "Bench Press (Barbell)", eq: "barbell", type: .weight_reps, m: "chest", s: ["triceps", "shoulders"])
private let map: ExMap = ["bench": ex, "pull": Exercise(id: "pull", name: "Pull Up", eq: "none", type: .weighted_bodyweight, m: "lats", bw: 1), "dip": Exercise(id: "dip", name: "Assisted Dip", eq: "machine", type: .assisted_bodyweight, m: "chest")]
private func s(_ kg: Double?, _ r: Int?, _ t: SetType = .normal, done: Bool = true) -> WSet { WSet(type: t, kg: kg, reps: r, done: done) }
private func w(_ start: Double, _ sets: [WSet], _ id: String = "bench", routine: String? = nil) -> Workout { Workout(title: "t", start: start, dur: 60, exs: [WEx(exId: id, sets: sets)], routineId: routine) }
private func tmp() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("hd-" + uid()) }
private let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

final class CoreTests: XCTestCase {
    override func setUp() { Library.dir = root.appendingPathComponent("Resources"); Store.shared = Store(dir: tmp()) }

    func testNumbers() {
        XCTAssertEqual(oneRM(100, 1), 100); XCTAssertEqual(oneRM(100, 10), 133.33, accuracy: 0.01); XCTAssertEqual(oneRM(50, 40), 100)
        XCTAssertEqual(totals([WEx(exId: "bench", sets: [s(20, 10, .warmup), s(100, 5), s(100, 5, done: false)])], map, true), Totals(vol: 700, sets: 2, reps: 15))
        XCTAssertEqual(totals([WEx(exId: "bench", sets: [s(20, 10, .warmup), s(100, 5)])], map, false).vol, 500)
        XCTAssertEqual(setVolume(s(10, 5), map["pull"], 80), 450); XCTAssertEqual(setVolume(s(30, 10), map["dip"], 80), 500); XCTAssertEqual(setVolume(s(30, 10), map["dip"]), 0)
        XCTAssertEqual([nf(1234567), nf(1234.5), nf(-1000), trim(2.50)], ["1,234,567", "1,234.5", "-1,000", "2.5"])
        XCTAssertEqual(num("٨٢٫٥"), 82.5); XCTAssertEqual(num("82,5"), 82.5); XCTAssertNil(num("")); XCTAssertEqual(parseClock("1:30"), 90); XCTAssertEqual(parseClock("١:٠٥:٠٠"), 3900); XCTAssertNil(parseClock("a"))
    }
    func testRecords() {
        let a = w(1, [s(100, 5)]), b = w(2, [s(105, 5), s(100, 5)]), c = w(3, [s(90, 5)]), r = computeRecords([c, b, a], map, true)
        XCTAssertNil(r.byWorkout[a.id], "the first session is the baseline"); XCTAssertEqual(Set(r.byWorkout[b.id]!.map(\.type)), [.weight, .orm, .setvol, .sessvol]); XCTAssertNil(r.byWorkout[c.id]); XCTAssertEqual(r.bySet[b.exs[0].sets[0].id]?.count, 3)
        XCTAssertEqual(setRecords([a, b, c], "bench").map(\.kg), [105])
    }
    func testPrevious() {
        let a = w(1, [s(20, 10, .warmup), s(100, 5), s(95, 6)], routine: "r"), b = w(2, [s(60, 12)])
        XCTAssertEqual(lastSets([a, b], "bench", .any).map(\.kg), [60]); XCTAssertEqual(lastSets([a, b], "bench", .routine, "r").count, 3)
        let now = [s(nil, nil), s(nil, nil, .warmup), s(nil, nil)]; XCTAssertEqual((0..<3).map { matchPrev(a.exs[0].sets, now, $0)?.kg }, [100, 20, 95])
    }
    func testStreakAndDates() {
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 20))! // Wednesday
        let ws = [2, 9, 16].map { w(addDays(now, -$0).ms, [s(1, 1)]) }; XCTAssertEqual(streakWeeks(ws, 6, now: now), 3); XCTAssertEqual(streakWeeks([], 6, now: now), 0); XCTAssertEqual(restDays(ws, now: now), 2)
        XCTAssertEqual(dayKey(weekStart(now, 6)), "2026-12-19"); XCTAssertEqual(dayKey(weekStart(now, 0)), "2026-12-20"); XCTAssertEqual(dayKey(fromKey("2026-02-03")), "2026-02-03")
    }
    func testPlates() {
        XCTAssertEqual(plateLoad(100, bar: 20, plates: [25, 20, 15, 10, 5, 2.5, 1.25]), Load(perSide: [25, 15], total: 100)); XCTAssertEqual(plateLoad(101, bar: 20, plates: [25, 20, 10]).total, 100); XCTAssertEqual(plateLoad(10, bar: 20, plates: [25]).perSide, []); XCTAssertEqual(plateLoad(135, bar: 45, plates: [45, 25, 10]).perSide, [45])
        XCTAssertEqual(warmups(100, Settings().warmupSets, step: 2.5, bar: 20).map(\.w), [40, 60, 80])
    }
    func testSupersetsAndOverload() {
        var l = [WEx(exId: "bench", ss: 0, sets: [s(1, 1)]), WEx(exId: "x"), WEx(exId: "pull", ss: 0, sets: [s(1, 1, done: false)])]; XCTAssertEqual(nextInSuperset(l, 0), 2); l[2].sets[0].done = true; XCTAssertNil(nextInSuperset(l, 0))
        XCTAssertNil(cleanSupersets([l[0], l[1]])[0].ss); XCTAssertFalse(shouldRest(WEx(exId: "a", rest: 60, sets: [s(1, 1), s(1, 1, .dropset)]), 0))
        XCTAssertEqual(overload([s(100, 10), s(100, 10)], 10, ex)?.kg, 102.5); XCTAssertEqual(overload([s(100, 10), s(100, 9)], 10, ex)?.up, false)
    }
    func testLibraryAndTrainer() {
        XCTAssertEqual(Library.all.count, 911); XCTAssertEqual(Set(Library.all.map(\.id)).count, 911)
        for p in Library.programs { for d in p.routines { XCTAssertEqual(d.build(folderId: nil, idx: 0).exs.count, d.x.count, p.id) } }
        for g in goals { for q in gears { for l in levels { for n in 2...6 { let r = trainerBuild(TrainerInput(goal: g, level: l, gear: q, days: n)); XCTAssertEqual(r.count, n); XCTAssert(r.allSatisfy { $0.exs.count >= 3 }, "\(g) \(q) \(n)") } } } }
    }
    func testCSV() throws {
        let ws = [Workout(title: "Push, \"A\"", desc: "a\nb", start: cal.date(from: DateComponents(year: 2026, month: 4, day: 2, hour: 7, minute: 5))!.ms, dur: 3600, exs: [WEx(exId: "bench", note: "n;1", ss: 1, sets: [s(82.5, 8), s(40, 10, .warmup)])])]
        let r = try importCSV(exportWorkouts(ws) { _ in ex.name }, [ex]); XCTAssertEqual(r.workouts.count, 1); let x = r.workouts[0]; XCTAssertEqual([x.title, x.desc!, x.exs[0].note!], ["Push, \"A\"", "a\nb", "n;1"]); XCTAssertEqual(x.start, ws[0].start); XCTAssertEqual(x.dur, 3600); XCTAssertEqual(x.exs[0].sets.map(\.kg), [82.5, 40]); XCTAssertEqual(x.exs[0].sets[1].type, .warmup)
        let strong = "Date;Workout Name;Duration;Exercise Name;Set Order;Weight;Reps;Seconds\r\n2026-01-02 10:00:00;A;1h 5m;Bench Press (Barbell);1;100;5;0\r\n2026-01-02 10:00:00;A;1h 5m;My Move;W;0;12;0\r\n2026-01-02 10:00:00;A;1h 5m;My Move;Rest Timer;0;0;90"
        let q = try importCSV(strong, [ex], strongUnit: .lb); XCTAssertEqual(q.workouts[0].dur, 3900); XCTAssertEqual(q.workouts[0].exs[0].sets[0].kg!, 45.359, accuracy: 0.001); XCTAssertEqual(q.created.map(\.type), [.reps_only]); XCTAssertEqual(q.skipped, 1); XCTAssertThrowsError(try importCSV("a,b\n1,2", []))
    }
    func testRoutineCode() throws {
        let c = Exercise(id: "c_1", name: "خاص", eq: "other", type: .reps_only, m: "chest", custom: true, image: "media/x.jpg"), r = Routine(title: "دفع & سحب", exs: [WEx(exId: "c_1", note: "n", rest: 90, ss: 2, sets: [WSet(reps: 8, repsMax: 12), WSet(type: .warmup, sec: 30)])])
        let code = routineCode([r], title: "F", custom: ["c_1": c]); XCTAssertFalse(code.contains("x.jpg")); let o = try parseRoutineCode("خذ " + code + " شكرا"); XCTAssertEqual(o.title, "F"); XCTAssertEqual(o.routines[0].title, r.title); XCTAssertEqual(o.routines[0].exs[0].sets[0].repsMax, 12); XCTAssertEqual(o.routines[0].exs[0].sets[1].sec, 30); XCTAssertEqual(o.custom.first?.name, "خاص"); XCTAssertThrowsError(try parseRoutineCode("HADEED1:zz"))
        // A code made by version 1 of the app.
        let v1 = "HADEED1:" + #"{"r":[{"t":"A","x":[{"i":"bench","r":60,"q":[["normal",8,12,null],["normal",null,null,null]]}]}]}"#.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!; XCTAssertEqual(try parseRoutineCode(v1).routines[0].exs[0].sets.count, 2)
    }
    func testArabicCounts() { Store.shared.settings.lang = .ar; XCTAssertEqual([1, 2, 5, 11, 103].map { cnt($0, .set) }, ["مجموعة", "مجموعتين", "5 مجموعات", "11 مجموعة", "103 مجموعات"]); Store.shared.settings.lang = .en; XCTAssertEqual(cnt(1, .set), "1 set") }

    func testStoreSurvivesRestart() {
        let d = tmp(); var a: Store? = Store(dir: d); let x = w(5, [s(80, 8)]); a!.put(x); a!.put(Folder(id: "a/b:c", title: "F")); a!.settings.rpe = true; a!.active = Active(title: "live", start: 1, exs: x.exs); a!.flush(); a = nil
        let b = Store(dir: d); XCTAssertEqual(b.workouts[x.id], x); XCTAssertEqual(b.folders["a/b:c"]?.title, "F"); XCTAssert(b.settings.rpe); XCTAssertEqual(b.active?.title, "live"); b.del(.workouts, x.id); b.active = nil; b.flush(); let c = Store(dir: d); XCTAssert(c.workouts.isEmpty); XCTAssertNil(c.active)
        XCTAssertEqual(Settings.load(Data(#"{"lang":"en","gone":1,"rpe":true,"firstDay":"bad"}"#.utf8)).lang, .en)
    }
    func testPrefill() {
        let st = Store(dir: tmp()); st.put(w(1, [s(100, 10), s(100, 10)], "Barbell_Bench_Press_-_Medium_Grip")); let id = "Barbell_Bench_Press_-_Medium_Grip"; guard st.ex(id) != nil else { return XCTFail("exercise id") }
        let r = [WEx(exId: id, sets: [WSet(reps: 8, repsMax: 10), WSet(reps: 5)])], a = st.prefill(r, routineId: nil, trainer: true)[0].sets; XCTAssertEqual(a[0].kg, 102.5); XCTAssertEqual(a[0].hint, "8-10"); XCTAssertNil(a[0].reps); XCTAssertEqual(a[1].reps, 5); XCTAssertEqual(st.prefill(r, routineId: nil, trainer: false)[0].sets[1].kg, 100); XCTAssertEqual(st.makeEx(id).sets.count, 2)
    }
}

/// A server in memory with the same rules as the Worker, and a switch for the internet.
@MainActor private final class FakeServer {
    var rows: [String: (rev: Int, d: Any?)] = [:], rev = 0, up = true, calls = 0, key = "secret"
    func handle(_ url: String, _ k: String, _ method: String, _ body: Data?) throws -> Data {
        calls += 1; if !up { throw SyncErr.net }; if k != key { throw SyncErr.key }; if method == "GET" { return Data(#"{"app":"hadeed"}"#.utf8) }; if method == "DELETE" { rows = [:]; return Data("{}".utf8) }
        let b = try JSONSerialization.jsonObject(with: body!) as! [String: Any], since = Int(b["since"] as! Double); var mine = Set<String>()
        for x in (b["up"] as! [[String: Any]]) + (b["del"] as! [[String: Any]]) { rev += 1; let k = "\(x["c"]!):\(x["i"]!)"; mine.insert(k); rows[k] = (rev, x["d"]) }
        let items = rows.filter { $0.value.rev > since && !mine.contains($0.key) }.map { k, v -> [String: Any] in let p = k.split(separator: ":", maxSplits: 1); return ["c": String(p[0]), "i": String(p[1]), "d": v.d ?? NSNull()] }
        return try JSONSerialization.data(withJSONObject: ["rev": rev, "items": items, "more": false])
    }
}
@MainActor final class SyncTests: XCTestCase {
    private func make(_ srv: FakeServer, _ dir: URL = tmp()) -> (Store, Syncer) { let st = Store(dir: dir), y = Syncer(store: st, key: FileManager.default.fileExists(atPath: dir.appendingPathComponent("sync.json").path) ? srv.key : nil, send: { u, k, m, b in try await MainActor.run { try srv.handle(u, k, m, b) } }); y.settle = 0.02; y.backoff = [0.05]; return (st, y) }
    private func until(_ what: String, _ f: () -> Bool) async { for _ in 0..<200 { if f() { return }; try? await Task.sleep(nanoseconds: 10_000_000) }; XCTFail("timed out: " + what) }

    func testOfflineWorkoutUploadsWhenInternetReturns() async {
        let srv = FakeServer(), d = tmp(); var (st, y) = make(srv, d); let e = await y.link("my.server.dev/mcp/", "secret"); XCTAssertNil(e); await until("first sync") { y.state == .synced }; XCTAssertEqual(y.url, "https://my.server.dev")
        srv.up = false; y.online = false; let x = w(10, [s(100, 5)]); st.put(x); XCTAssertEqual(y.pending, 1); XCTAssertEqual(y.state, .offline); try? await Task.sleep(nanoseconds: 120_000_000); XCTAssertNil(srv.rows["workouts:" + x.id])
        // The app is closed offline and opened again: the workout is still waiting.
        st.flush(); (st, y) = make(srv, d); y.online = false; XCTAssertEqual(y.pending, 1); XCTAssertEqual(y.url, "https://my.server.dev")
        srv.up = true; y.online = true; await until("upload") { srv.rows["workouts:" + x.id] != nil && y.state == .synced }; XCTAssertEqual(y.pending, 0); XCTAssertNotNil(y.last)
        let n = srv.calls; try? await Task.sleep(nanoseconds: 100_000_000); XCTAssertEqual(srv.calls, n, "nothing is sent when nothing changed")
    }
    func testRetriesWhenServerIsDownWithInternet() async { let srv = FakeServer(); let (st, y) = make(srv); _ = await y.link("a.dev", "secret"); await until("sync") { y.state == .synced }; srv.up = false; st.put(Folder(id: "f", title: "F")); await until("failure") { y.state == .failed }; srv.up = true; await until("retry") { srv.rows["folders:f"] != nil && y.state == .synced } }
    func testPrivateAndPhotosStay() async {
        let srv = FakeServer(); let (st, y) = make(srv); var p = w(1, [s(1, 1)]); p.isPrivate = true; st.put(p); var o = w(2, [s(1, 1)]); o.media = [Media(uri: "media/a.jpg", type: .image)]; st.put(o); st.put(Measure(id: "m", date: "2026-01-01", v: ["weight": 80], photo: "media/b.jpg"))
        _ = await y.link("a.dev", "secret"); await until("sync") { y.state == .synced }; XCTAssertNil(srv.rows["workouts:" + p.id]); XCTAssertEqual(srv.rows.count, 2); XCTAssertFalse("\(srv.rows)".contains("media")); XCTAssertEqual(st.workouts[o.id]?.media?.count, 1)
        o.isPrivate = true; st.put(o); await until("taken back") { srv.rows["workouts:" + o.id].map { $0.d == nil || $0.d is NSNull } ?? false }
    }
    func testServerChangesArriveAndLocalEditsWin() async {
        let srv = FakeServer(); let (st, y) = make(srv); st.put(Routine(id: "r", title: "old", exs: [])); st.put(Routine(id: "e", title: "mine", exs: [])); _ = await y.link("a.dev", "secret"); await until("sync") { y.state == .synced }
        for (k, v) in ["routines:r": "new", "routines:e": "theirs", "routines:n": "added"] { srv.rev += 1; srv.rows[k] = (srv.rev, ["title": v, "exs": [["exId": "bench", "rest": 90.0, "sets": [["reps": 8.0]]]]] as [String: Any]) }
        y.settle = 60; st.put(Routine(id: "e", title: "edited here", exs: [])); let ok = await y.sync(); XCTAssert(ok); XCTAssertEqual(st.routines["r"]?.title, "new"); XCTAssertEqual(st.routines["e"]?.title, "edited here"); XCTAssertEqual(st.routines["n"]?.exs[0].sets[0].reps, 8); XCTAssertEqual((srv.rows["routines:e"]?.d as? [String: Any])?["title"] as? String, "edited here"); XCTAssertEqual(y.pending, 0)
        srv.rev += 1; srv.rows["routines:n"] = (srv.rev, nil); await y.sync(); XCTAssertNil(st.routines["n"])
    }
    func testWrongKey() async { let (_, y) = make(FakeServer()); let e = await y.link("a.dev", "nope"), f = await y.link("http://a.dev", "secret"); XCTAssertEqual(e, .key); XCTAssertEqual(f, .url); XCTAssertEqual(y.state, .unlinked) }
    func testLargeHistoryIsSentInParts() async { let srv = FakeServer(); let (st, y) = make(srv); for i in 0..<400 { st.put(w(Double(i), [s(1, 1)])) }; _ = await y.link("a.dev", "secret"); await until("sync") { y.state == .synced }; XCTAssertEqual(srv.rows.count, 400) }
}

/// The app's own sync code against the real Worker: HADEED_SERVER=http://localhost:8791 HADEED_KEY=... swift test
@MainActor final class WorkerTests: XCTestCase {
    func testRealWorker() async throws {
        let v = ProcessInfo.processInfo.environment; guard let u = v["HADEED_SERVER"], let key = v["HADEED_KEY"] else { throw XCTSkip("no server given") }
        func device() -> (Store, Syncer) { let st = Store(dir: tmp()); let y = Syncer(store: st, key: nil); y.settle = 0.05; return (st, y) }
        let (a, x) = device(), (b, y) = device(); let bad = await x.link(u, "wrong"); XCTAssertEqual(bad, .key)
        let t0 = nowMs(); let set = WSet(kg: 82.5, reps: 7, rpe: 8.5, done: true); let done = Workout(title: "دفع", start: t0 - 864e5, dur: 3600, exs: [WEx(exId: "Bench", rest: 90, sets: [set])]); a.put(done); var secret = done; secret.id = uid(); secret.title = "hidden"; secret.isPrivate = true; a.put(secret)
        let e = await x.link(u, key); XCTAssertNil(e); let first = await x.sync(); XCTAssert(first); XCTAssertEqual(x.state, .synced)
        // Another device receives it, changes it, and the change comes back.
        let e2 = await y.link(u, key); XCTAssertNil(e2); _ = await y.sync(); XCTAssertEqual(b.workouts[done.id]?.exs[0].sets[0].kg, 82.5); XCTAssertEqual(b.workouts[done.id]?.exs[0].sets[0].rpe, 8.5); XCTAssertNil(b.workouts[secret.id])
        b.put(Routine(id: "r1", title: "from b", exs: [WEx(exId: "Bench", rest: 90, sets: [WSet(reps: 8, repsMax: 10)])])); _ = await y.sync(); for _ in 0..<50 where a.routines["r1"] == nil { _ = await x.sync(); try await Task.sleep(nanoseconds: 20_000_000) }; XCTAssertEqual(a.routines["r1"]?.exs[0].sets[0].repsMax, 10)
        a.del(.routines, "r1"); _ = await x.sync()
        // A round already on its way may miss the deletion; the next one brings it.
        for _ in 0..<50 where b.routines["r1"] != nil { _ = await y.sync(); try await Task.sleep(nanoseconds: 20_000_000) }; XCTAssertNil(b.routines["r1"])
        let gone = await x.eraseServer(); XCTAssert(gone)
    }
}
