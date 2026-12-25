import Foundation

func parseCSV(_ text: String) -> [[String]] {
    let s = Array(text.unicodeScalars.drop { $0 == "\u{FEFF}" }), nl = s.firstIndex(of: "\n") ?? s.count, head = s[..<nl], sep: Unicode.Scalar = head.filter { $0 == ";" }.count > head.filter { $0 == "," }.count ? ";" : ","
    var out: [[String]] = [], row: [String] = [], c = String.UnicodeScalarView(), q = false, i = 0
    func end() { row.append(String(c)); c = .init() }; func line() { end(); if row.contains(where: { !$0.isEmpty }) { out.append(row) }; row = [] }
    while i < s.count { let ch = s[i]
        if q { if ch == "\"" { if i + 1 < s.count && s[i + 1] == "\"" { c.append("\""); i += 1 } else { q = false } } else { c.append(ch) } }
        else if ch == "\"" { q = true } else if ch == sep { end() } else if ch == "\n" || ch == "\r" { if ch == "\r" && i + 1 < s.count && s[i + 1] == "\n" { i += 1 }; line() } else { c.append(ch) }
        i += 1 }
    line(); return out
}
private func esc(_ s: String) -> String { s.unicodeScalars.contains { "\",\n\r;".unicodeScalars.contains($0) } ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s }
private let mon = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
private func stamp(_ ms: Double) -> String { let c = cal.dateComponents([.year, .month, .day, .hour, .minute], from: Date(ms: ms)); return "\(c.day!) \(mon[c.month! - 1]) \(c.year!), " + String(format: "%02d:%02d", c.hour!, c.minute!) }
func parseCSVDate(_ s: String) -> Double? {
    let s = s.trimmingCharacters(in: .whitespaces), p = s.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init); guard p.count >= 3 else { return nil }
    if let m = mon.firstIndex(where: { p[1].lowercased().hasPrefix($0.lowercased()) }), let d = Int(p[0]), let y = Int(p[2]) { return cal.date(from: DateComponents(year: y, month: m + 1, day: d, hour: p.count > 3 ? Int(p[3]) : 12, minute: p.count > 4 ? Int(p[4]) : 0))?.ms }
    // 2026-04-20 18:30:00, 2026-04-20T18:30:00Z
    let z = s.hasSuffix("Z"), n = s.prefix(19).split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }; guard n.count >= 3, n[0] > 1900 else { return nil }
    var c = cal; if z { c.timeZone = TimeZone(identifier: "UTC")! }; return c.date(from: DateComponents(year: n[0], month: n[1], day: n[2], hour: n.count > 3 ? n[3] : 12, minute: n.count > 4 ? n[4] : 0, second: n.count > 5 ? n[5] : 0))?.ms
}
func exportWorkouts(_ ws: [Workout], _ name: (String) -> String) -> String {
    var rows = ["title,start_time,end_time,description,exercise_title,superset_id,exercise_notes,set_index,set_type,weight_kg,reps,distance_km,duration_seconds,rpe"]
    for w in ws.sorted(by: { $0.start > $1.start }) { for e in w.exs { for (i, s) in e.sets.enumerated() {
        let f: [String] = [w.title, stamp(w.start), stamp(w.start + w.dur * 1000), w.desc ?? "", name(e.exId), e.ss.map { String($0) } ?? "", e.note ?? "", String(i), s.type.rawValue, s.kg.map(plain) ?? "", s.reps.map { String($0) } ?? "", s.m.map { plain(rnd($0 / 1000, 4)) } ?? "", s.sec.map { String($0) } ?? "", s.rpe.map(plain) ?? ""]
        rows.append(f.map(esc).joined(separator: ",")) } } }
    return rows.joined(separator: "\n")
}
private func plain(_ d: Double) -> String { d == d.rounded() ? String(Int(d)) : String(d) }
func exportMeasures(_ ms: [Measure]) -> String { ([(["date"] + MeasureKey.allCases.map(\.rawValue)).joined(separator: ",")] + ms.sorted { $0.date > $1.date }.map { m in ([m.date] + MeasureKey.allCases.map { m[$0].map(plain) ?? "" }).joined(separator: ",") }).joined(separator: "\n") }

struct ImportResult { var workouts: [Workout]; var created: [Exercise]; var skipped: Int }
/// Reads a Strong export or a Hevy-format export, which is also the format this app writes.
func importCSV(_ text: String, _ all: [Exercise], strongUnit: WUnit = .kg) throws -> ImportResult {
    let rows = parseCSV(text); guard rows.count > 1 else { throw CodeError() }; let h = rows[0].map { $0.trimmingCharacters(in: .whitespaces).lowercased() }, hv = h.contains("exercise_title"); guard hv || h.contains("exercise name") else { throw CodeError() }
    let col = Dictionary(h.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
    func at(_ r: [String], _ k: String...) -> String { for x in k { if let i = col[x] { return i < r.count ? r[i].trimmingCharacters(in: .whitespaces) : "" } }; return "" }
    func norm(_ s: String) -> String { String(s.lowercased().filter { $0.isLetter || $0.isNumber }) }
    func dur(_ s: String) -> Double { var n = 0.0, d = ""; for c in s { if c.isNumber { d.append(c) } else if let v = Double(d) { if c == "h" { n += v * 3600; d = "" } else if c == "m" { n += v * 60; d = "" } else if c == "s" { n += v; d = "" } } }; return n }
    var by: [String: Exercise] = [:]; for e in all.reversed() { by[norm(e.name)] = e; if let a = e.ar { by[norm(a)] = e } }
    var created: [String: Exercise] = [:], order: [String] = [], ws: [String: Workout] = [:], skipped = 0
    for r in rows.dropFirst() {
        let title = hv ? at(r, "title") : at(r, "workout name"), exN = hv ? at(r, "exercise_title") : at(r, "exercise name"), so = hv ? "" : at(r, "set order")
        guard let start = parseCSVDate(hv ? at(r, "start_time") : at(r, "date")), !exN.isEmpty, !so.lowercased().contains("rest timer"), !so.lowercased().contains("note") else { skipped += 1; continue }
        let key = "\(start)\(title)"
        if ws[key] == nil {
            let d = hv ? parseCSVDate(at(r, "end_time")).map { max(0, ($0 - start) / 1000) } ?? 0 : h.contains("duration (sec)") ? num(at(r, "duration (sec)")) ?? 0 : dur(at(r, "duration", "workout duration")), note = hv ? at(r, "description") : at(r, "workout notes")
            ws[key] = Workout(title: title.isEmpty ? "Workout" : title, desc: note.isEmpty ? nil : note, start: start, dur: d, exs: []); order.append(key)
        }
        var kg: Double? = hv ? num(at(r, "weight_kg")) ?? num(at(r, "weight_lbs")).map { $0 * lbKg } : h.contains("weight (kg)") ? num(at(r, "weight (kg)")) : num(at(r, "weight")).map { let u = at(r, "weight unit"); return $0 * ((u.isEmpty ? strongUnit.rawValue : u).hasPrefix("lb") ? lbKg : 1) }
        var reps = num(at(r, "reps")).map { Int($0) }, sec = num(hv ? at(r, "duration_seconds") : at(r, "seconds")).map { Int($0) }
        var m: Double? = hv ? num(at(r, "distance_km")).map { $0 * 1000 } ?? num(at(r, "distance_miles")).map { $0 * 1609.344 } : h.contains("distance (meters)") ? num(at(r, "distance (meters)")) : num(at(r, "distance")).map { $0 * (at(r, "distance unit").hasPrefix("mi") ? 1609.344 : 1000) }
        if !hv { if kg == 0 { kg = nil }; if reps == 0 { reps = nil }; if sec == 0 { sec = nil }; if m == 0 { m = nil } }
        let nk = norm(exN)
        if by[nk] == nil {
            let hasM = (m ?? 0) > 0, hasR = (reps ?? 0) > 0, hasK = (kg ?? 0) > 0, hasS = (sec ?? 0) > 0, type: ExType = hasM ? .distance_duration : hasR ? (hasK ? .weight_reps : .reps_only) : hasS ? (hasK ? .weight_duration : .duration) : .weight_reps
            let low = exN.lowercased(), e = Exercise(id: "c_" + uid(), name: exN, eq: ["barbell", "dumbbell", "machine", "cable", "kettlebell"].first { low.contains("(\($0))") } ?? "other", type: type, m: "other", custom: true); by[nk] = e; created[e.id] = e
        } else if let e = by[nk], created[e.id]?.type == .reps_only, (kg ?? 0) > 0 { created[e.id]!.type = .weight_reps; by[nk] = created[e.id] }
        let ex = by[nk]!, idx = hv ? num(at(r, "set_index")).map { Int($0) } : nil; var w = ws[key]!
        if w.exs.last?.exId != ex.id || (idx == 0 && !(w.exs.last?.sets.isEmpty ?? true)) { let n = hv ? at(r, "exercise_notes") : ""; w.exs.append(WEx(exId: ex.id, note: n.isEmpty ? nil : n, ss: hv ? num(at(r, "superset_id")).map { Int($0) } : nil)) }
        let ty = hv ? SetType(rawValue: at(r, "set_type")) ?? .normal : ["W": .warmup, "D": .dropset, "F": .failure][so] ?? .normal
        w.exs[w.exs.count - 1].sets.append(WSet(type: ty, kg: kg.map { rnd($0, 3) }, reps: reps, sec: sec, m: m.map { rnd($0, 1) }, rpe: num(at(r, "rpe")), done: true)); ws[key] = w
    }
    return ImportResult(workouts: order.map { ws[$0]! }, created: Array(created.values), skipped: skipped)
}
