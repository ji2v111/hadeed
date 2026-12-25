import Foundation

/// Two-language text: t("عربي", "English"). Reading the language inside a view makes the view follow it.
var isAr: Bool { Store.shared.settings.lang == .ar }
func t(_ ar: String, _ en: String) -> String { isAr ? ar : en }

private let muscles: [String: (String, String)] = ["abdominals": ("البطن", "Abdominals"), "shoulders": ("الأكتاف", "Shoulders"), "biceps": ("البايسبس", "Biceps"), "triceps": ("الترايسبس", "Triceps"), "forearms": ("السواعد", "Forearms"), "quadriceps": ("الأفخاذ الأمامية", "Quadriceps"), "hamstrings": ("الأفخاذ الخلفية", "Hamstrings"), "calves": ("السمانة", "Calves"), "glutes": ("الأرداف", "Glutes"), "abductors": ("المبعدات", "Abductors"), "adductors": ("المقربات", "Adductors"), "lats": ("الظهر العريض", "Lats"), "upper_back": ("أعلى الظهر", "Upper Back"), "traps": ("الترابيس", "Traps"), "lower_back": ("أسفل الظهر", "Lower Back"), "chest": ("الصدر", "Chest"), "cardio": ("كارديو", "Cardio"), "neck": ("الرقبة", "Neck"), "full_body": ("الجسم كامل", "Full Body"), "other": ("أخرى", "Other")]
private let equips: [String: (String, String)] = ["none": ("بدون معدات", "None"), "barbell": ("بار", "Barbell"), "dumbbell": ("دمبل", "Dumbbell"), "kettlebell": ("كيتل بل", "Kettlebell"), "machine": ("جهاز", "Machine"), "cable": ("كيبل", "Cable"), "plate": ("صفيحة", "Plate"), "resistance_band": ("حبل مقاومة", "Resistance Band"), "suspension": ("أحزمة تعليق", "Suspension Band"), "other": ("أخرى", "Other")]
private let groups: [String: (String, String)] = ["back": ("الظهر", "Back"), "chest": ("الصدر", "Chest"), "core": ("البطن", "Core"), "shoulders": ("الأكتاف", "Shoulders"), "arms": ("الذراع", "Arms"), "legs": ("الأرجل", "Legs")]
private func pick(_ m: [String: (String, String)], _ k: String) -> String { m[k].map { t($0.0, $0.1) } ?? k }
func muscleName(_ k: String) -> String { pick(muscles, k) }
func equipName(_ k: String) -> String { pick(equips, k) }
func groupName(_ k: String) -> String { pick(groups, k) }
let allEquip = ["none", "barbell", "dumbbell", "cable", "machine", "kettlebell", "plate", "resistance_band", "suspension", "other"]
let allMuscles = ["chest", "lats", "upper_back", "lower_back", "traps", "shoulders", "biceps", "triceps", "forearms", "abdominals", "quadriceps", "hamstrings", "glutes", "calves", "adductors", "abductors", "neck", "cardio", "full_body", "other"]

extension ExType { var title: String { switch self {
    case .weight_reps: return t("وزن وتكرارات", "Weight & Reps"); case .reps_only: return t("تكرارات وزن الجسم", "Bodyweight Reps"); case .weighted_bodyweight: return t("وزن الجسم + وزن", "Weighted Bodyweight"); case .assisted_bodyweight: return t("وزن الجسم بمساعدة", "Assisted Bodyweight")
    case .duration: return t("وقت", "Duration"); case .weight_duration: return t("وقت ووزن", "Duration & Weight"); case .distance_duration: return t("مسافة ووقت", "Distance & Duration"); case .short_distance_weight: return t("وزن ومسافة", "Weight & Distance") } } }
extension SetType { var title: String { switch self { case .normal: return t("مجموعة عادية", "Normal Set"); case .warmup: return t("إحماء", "Warm Up Set"); case .failure: return t("حتى الفشل", "Failure Set"); case .dropset: return t("دروب سيت", "Drop Set") } } }
extension PRType { var title: String { switch self {
    case .weight: return t("أثقل وزن", "Heaviest Weight"); case .orm: return t("أفضل 1RM", "Best 1RM"); case .setvol: return t("أفضل حجم مجموعة", "Best Set Volume"); case .sessvol: return t("أفضل حجم جلسة", "Best Session Volume")
    case .reps: return t("أكثر تكرارات (مجموعة)", "Most Reps (Set)"); case .sessreps: return t("أكثر تكرارات (جلسة)", "Most Session Reps"); case .time: return t("أطول وقت", "Longest Time"); case .dist: return t("أطول مسافة", "Longest Distance") } } }
extension MeasureKey { var title: String { switch self {
    case .weight: return t("وزن الجسم", "Body Weight"); case .fat: return t("نسبة الدهون", "Body Fat"); case .lean: return t("الكتلة الصافية", "Lean Mass"); case .waist: return t("الخصر", "Waist"); case .neck: return t("الرقبة", "Neck"); case .shoulders: return t("الأكتاف", "Shoulders"); case .chest: return t("الصدر", "Chest")
    case .bicepL: return t("باي يسار", "Left Bicep"); case .bicepR: return t("باي يمين", "Right Bicep"); case .forearmL: return t("ساعد يسار", "Left Forearm"); case .forearmR: return t("ساعد يمين", "Right Forearm"); case .abdomen: return t("البطن", "Abdomen"); case .hips: return t("الورك", "Hips")
    case .thighL: return t("فخذ يسار", "Left Thigh"); case .thighR: return t("فخذ يمين", "Right Thigh"); case .calfL: return t("سمانة يسار", "Left Calf"); case .calfR: return t("سمانة يمين", "Right Calf") } }
    var isMass: Bool { self == .weight || self == .lean }
}
func exName(_ e: Exercise?) -> String { guard let e else { return t("تمرين محذوف", "Deleted exercise") }; return isAr ? e.ar ?? e.name : e.name }
/// Second line under a name: the English name when the Arabic one is shown, else the muscle.
func exSub(_ e: Exercise) -> String { isAr && e.ar != nil ? e.name : "\(muscleName(e.m)) · \(equipName(e.eq))" }

/* ---------- numbers and units ---------- */
private var st: Settings { Store.shared.settings }
func trim(_ n: Double) -> String { let r = rnd(n, 2); return r == r.rounded() && abs(r) < 1e15 ? String(Int(r)) : String(r) }
func nf(_ n: Double) -> String {
    let p = trim(n).split(separator: ".", maxSplits: 1), neg = p[0].hasPrefix("-"), d = Array(p[0].drop { $0 == "-" }); var o = ""
    for (i, c) in d.enumerated() { if i > 0 && (d.count - i) % 3 == 0 { o += "," }; o.append(c) }
    return (neg ? "-" : "") + o + (p.count > 1 ? "." + p[1] : "")
}
func unitOf(_ exId: String?) -> WUnit { exId.flatMap { st.unitFor[$0] } ?? st.weightUnit }
extension WUnit { var label: String { self == .kg ? t("كغ", "kg") : t("رطل", "lbs") }; func from(_ kg: Double) -> Double { rnd(self == .kg ? kg : kg / lbKg, 2) }; func toKg(_ v: Double) -> Double { self == .kg ? v : v * lbKg } }
func wt(_ kg: Double, _ exId: String? = nil) -> String { let u = unitOf(exId); return "\(nf(u.from(kg))) \(u.label)" }
func volNum(_ kg: Double) -> String { nf(st.weightUnit.from(kg).rounded()) }
func volText(_ kg: Double) -> String { "\(volNum(kg)) \(st.weightUnit.label)" }
extension DUnit { var label: String { self == .km ? t("كم", "km") : t("ميل", "mi") }; var meters: Double { self == .km ? 1000 : 1609.344 } }
func toD(_ m: Double) -> Double { rnd(m / st.distUnit.meters, 2) }
func fromD(_ v: Double) -> Double { v * st.distUnit.meters }
extension MeasureKey {
    var unit: String { isMass ? st.weightUnit.label : self == .fat ? "%" : st.bodyUnit == .cm ? t("سم", "cm") : t("إنش", "in") }
    func from(_ v: Double) -> Double { isMass ? st.weightUnit.from(v) : self == .fat || st.bodyUnit == .cm ? rnd(v, 1) : rnd(v / 2.54, 1) }
    func store(_ v: Double) -> Double { isMass ? st.weightUnit.toKg(v) : self == .fat || st.bodyUnit == .cm ? v : v * 2.54 }
}

/* ---------- time ---------- */
func clock(_ s: Int) -> String { let h = s / 3600, m = s % 3600 / 60, x = s % 60; return h > 0 ? String(format: "%d:%02d:%02d", h, m, x) : String(format: "%d:%02d", m, x) }
func human(_ s: Double) -> String { let n = Int(s), h = n / 3600, m = n % 3600 / 60; return h > 0 && m == 0 ? "\(h)\(t("س", "h"))" : h > 0 ? "\(h)\(t("س", "h")) \(m)\(t("د", "min"))" : m > 0 ? "\(m)\(t("د", "min"))" : n > 0 ? "\(n)\(t("ث", "s"))" : "0\(t("د", "min"))" }
func restText(_ s: Int) -> String { s == 0 ? t("مطفأ", "Off") : clock(s) }
private let mA = ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"], mE = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
private let dA = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"], dE = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"], dS = ["أحد", "اثن", "ثلا", "أرب", "خمي", "جمع", "سبت"]
/// Months count from 1.
func monthName(_ m: Int) -> String { t(mA[m - 1], mE[m - 1]) }
func dayName(_ d: Int) -> String { t(dA[d], dE[d]) }
func dayShort(_ d: Int) -> String { t(dS[d], String(dE[d].prefix(3))) }
func dayOf(_ d: Date) -> Int { cal.component(.day, from: d) }
func monthOf(_ d: Date) -> Int { cal.component(.month, from: d) }
func yearOf(_ d: Date) -> Int { cal.component(.year, from: d) }
func dateText(_ d: Date) -> String { "\(dayOf(d)) \(t(mA[monthOf(d) - 1], String(mE[monthOf(d) - 1].prefix(3)))) \(yearOf(d))" }
func timeText(_ d: Date) -> String { String(format: "%d:%02d", cal.component(.hour, from: d), cal.component(.minute, from: d)) }

/* ---------- counted nouns with Arabic number agreement: 1, 2, 3–10, 11+ ---------- */
enum Noun { case workout, ex, set, rep, rec, time, day, min, hour, routine, update, week, change
    var w: [String] { switch self {
        case .workout: return ["تمرين", "تمرينين", "تمارين", "workout", "workouts"]; case .ex: return ["تمرين", "تمرينين", "تمارين", "exercise", "exercises"]; case .set: return ["مجموعة", "مجموعتين", "مجموعات", "set", "sets"]; case .rep: return ["تكرار", "تكرارين", "تكرارات", "rep", "reps"]
        case .rec: return ["رقم قياسي", "رقمين قياسيين", "أرقام قياسية", "record", "records"]; case .time: return ["مرة", "مرتين", "مرات", "time", "times"]; case .day: return ["يوم", "يومين", "أيام", "day", "days"]; case .min: return ["دقيقة", "دقيقتين", "دقايق", "minute", "minutes"]
        case .hour: return ["ساعة", "ساعتين", "ساعات", "hour", "hours"]; case .routine: return ["روتين", "روتينين", "روتينات", "routine", "routines"]; case .update: return ["تحديث", "تحديثين", "تحديثات", "update", "updates"]; case .week: return ["أسبوع", "أسبوعين", "أسابيع", "week", "weeks"]; case .change: return ["تعديل", "تعديلين", "تعديلات", "change", "changes"] } } }
func cnt(_ n: Int, _ k: Noun) -> String { let w = k.w; return isAr ? (n == 1 ? w[0] : n == 2 ? w[1] : "\(nf(Double(n))) \((3...10).contains(n % 100) ? w[2] : w[0])") : "\(nf(Double(n))) \(n == 1 ? w[3] : w[4])" }
func streakWord(_ n: Int) -> String { n == 1 ? t("أسبوع متواصل", "week streak") : n == 2 ? t("أسبوعين متتاليين", "week streak") : (3...10).contains(n) ? t("أسابيع متتالية", "week streak") : t("أسبوع متتالي", "week streak") }
func ago(_ ms: Double, now: Double = nowMs()) -> String {
    let m = Int((now - ms) / 60000); if m < 1 { return t("الآن", "just now") }
    if m < 60 { return t("قبل \(cnt(m, .min))", "\(m) min ago") }; if m < 1440 { return t("قبل \(cnt(m / 60, .hour))", "\(m / 60) h ago") }
    if m < 10080 { return t("قبل \(cnt(m / 1440, .day))", "\(m / 1440) d ago") }; return dateText(Date(ms: ms))
}
func setText(_ s: WSet, _ ex: Exercise) -> String {
    var p: [String] = [], w = "", r = ""
    if let k = s.kg, k != 0 { w = (ex.type == .weighted_bodyweight ? "+" : ex.type == .assisted_bodyweight ? "-" : "") + wt(k, ex.id) }
    if let n = s.reps { r = s.repsMax != nil && s.repsMax != 0 && s.repsMax != n ? "\(n)-\(s.repsMax!)" : "\(n)" }
    if !w.isEmpty && !r.isEmpty { p.append("\(w) × \(r)") } else if !w.isEmpty { p.append(w) } else if !r.isEmpty { p.append("\(r) \(t("تكرار", "reps"))") }
    if let m = s.m, m != 0 { p.append(ex.type == .short_distance_weight ? "\(trim(m)) \(t("م", "m"))" : "\(trim(toD(m))) \(st.distUnit.label)") }
    if let x = s.sec, x != 0 { p.append(clock(x)) }
    return p.isEmpty ? "-" : p.joined(separator: " · ")
}
func prValue(_ h: PRHit) -> String { switch h.type {
    case .weight, .orm: return wt(h.type == .orm ? rnd(h.value, 1) : h.value, h.exId); case .setvol, .sessvol: return volText(h.value); case .reps, .sessreps: return cnt(Int(h.value), .rep); case .time: return clock(Int(h.value))
    case .dist: return Store.shared.ex(h.exId)?.type == .short_distance_weight ? "\(trim(h.value)) \(t("م", "m"))" : "\(trim(toD(h.value))) \(st.distUnit.label)" } }
/// Arabic-Indic digits and comma decimals are accepted wherever a number is typed.
func latin(_ s: String) -> String { String(s.compactMap { c in if let i = "٠١٢٣٤٥٦٧٨٩".firstIndex(of: c) { return Character(String("٠١٢٣٤٥٦٧٨٩".distance(from: "٠١٢٣٤٥٦٧٨٩".startIndex, to: i))) }; return c == "," || c == "٫" ? "." : c }) }
func num(_ s: String?) -> Double? { guard let s, let n = Double(latin(s).trimmingCharacters(in: .whitespaces)), n.isFinite else { return nil }; return n }
/// "1:30" → 90, "45" → 45.
func parseClock(_ s: String) -> Int? { let p = latin(s).split(separator: ":").map { Int($0.trimmingCharacters(in: .whitespaces)) }; guard !p.isEmpty, p.count <= 3, p.allSatisfy({ $0 != nil && $0! >= 0 }) else { return nil }; return p.reduce(0) { $0 * 60 + $1! } }
