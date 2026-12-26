import SwiftUI

/// Which sheet belongs to which exercise. Each sheet is six frames wide and shows one person performing the movement.
enum Figures {
    private struct Index: Decodable { var cols: Int; var loops: [String: [Double]]; var slow: [String]; var index: [String: String] }
    private static let idx: Index = { (Bundle.main.url(forResource: "figures", withExtension: "json", subdirectory: "data")).flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Index.self, from: $0) } ?? Index(cols: 6, loops: [:], slow: [], index: [:]) }()
    private static let slow = Set(idx.slow)
    static let cols = 6
    static func id(_ ex: String) -> String? { idx.index[ex] }
    /// How a sheet plays: cycles run straight through; lifts go up with intent, hold, and come down under control.
    struct Reel: Equatable { var count = 24; var steps: [Step] = []; var start = 17; struct Step: Equatable { var frame: Int; var time: Double } }
    static func reel(_ f: String) -> Reel {
        if let l = idx.loops[f], l.count == 2 { let n = Int(l[1]); return Reel(count: n, steps: (0..<n).map { .init(frame: $0, time: l[0] / Double(n)) }, start: n / 4) }
        let k = slow.contains(f) ? 1.7 : 1.0
        return Reel(steps: (0..<23).map { .init(frame: $0, time: 0.042 * k) } + [.init(frame: 23, time: 0.26 * k)] + (1..<23).reversed().map { .init(frame: $0, time: 0.062 * k) } + [.init(frame: 0, time: 0.24)])
    }
    private static let dir = Bundle.main.resourceURL!.appendingPathComponent("figures")
    private static let sheets: NSCache<NSString, CGBox> = { let c = NSCache<NSString, CGBox>(); c.totalCostLimit = 110 << 20; return c }(), stills = NSCache<NSString, UIImage>()
    final class CGBox { let i: CGImage; init(_ i: CGImage) { self.i = i } }
    static func cached(_ f: String) -> CGImage? { sheets.object(forKey: f as NSString)?.i }
    static func sheet(_ f: String) async -> CGImage? {
        if let c = cached(f) { return c }
        let i = await Task.detached(priority: .userInitiated) { () -> CGImage? in guard let s = CGImageSourceCreateWithURL(dir.appendingPathComponent(f + ".webp") as CFURL, nil) else { return nil }; return CGImageSourceCreateImageAtIndex(s, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) }.value
        if let i { sheets.setObject(CGBox(i), forKey: f as NSString, cost: i.bytesPerRow * i.height) }; return i
    }
    static func still(_ f: String) -> UIImage? { if let i = stills.object(forKey: f as NSString) { return i }; guard let i = UIImage(contentsOfFile: dir.appendingPathComponent(f + "s.webp").path) else { return nil }; stills.setObject(i, forKey: f as NSString); return i }
    static func body(_ n: String) -> UIImage? { still("map/" + n) ?? UIImage(contentsOfFile: dir.appendingPathComponent("map/\(n).webp").path).map { stills.setObject($0, forKey: ("map/" + n) as NSString); return $0 } }
}

/// Plays a sheet on the graphics chip: the layer keeps the whole grid and only the visible cell moves.
private struct SheetPlayer: UIViewRepresentable {
    var image: CGImage?; var reel: Figures.Reel; var playing: Bool
    final class V: UIView { let l = CALayer(); var key = ""; override init(frame: CGRect) { super.init(frame: frame); l.contentsGravity = .resizeAspect; l.magnificationFilter = .trilinear; l.minificationFilter = .trilinear; layer.addSublayer(l); isUserInteractionEnabled = false; NotificationCenter.default.addObserver(self, selector: #selector(again), name: UIApplication.willEnterForegroundNotification, object: nil) }; required init?(coder: NSCoder) { nil }
        override func layoutSubviews() { CATransaction.begin(); CATransaction.setDisableActions(true); let s = min(bounds.width, bounds.height); l.frame = CGRect(x: (bounds.width - s) / 2, y: (bounds.height - s) / 2, width: s, height: s); CATransaction.commit() }
        var play: (() -> Void)?; @objc func again() { play?() }; override func didMoveToWindow() { if window != nil { play?() } } }
    func makeUIView(context: Context) -> V { V() }
    static func rect(_ i: Int, _ n: Int) -> CGRect { let c = Figures.cols, r = (n + c - 1) / c; return CGRect(x: Double(i % c) / Double(c), y: Double(i / c) / Double(r), width: 1 / Double(c), height: 1 / Double(r)) }
    func updateUIView(_ v: V, context: Context) {
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        if let image, v.l.contents == nil || (v.l.contents as! CGImage) !== image { v.l.contents = image; v.l.contentsRect = Self.rect(reel.start, reel.count) }
        let l = v.l, reel = reel, playing = playing && image != nil
        v.play = { l.removeAnimation(forKey: "f"); guard playing, !reel.steps.isEmpty else { return }
            let total = reel.steps.reduce(0) { $0 + $1.time }, a = CAKeyframeAnimation(keyPath: "contentsRect"); var t = 0.0, times = [NSNumber(value: 0)]
            for s in reel.steps { t += s.time; times.append(NSNumber(value: min(1, t / total))) }
            a.values = reel.steps.map { NSValue(cgRect: Self.rect($0.frame, reel.count)) }; a.keyTimes = times; a.calculationMode = .discrete; a.duration = total; a.repeatCount = .infinity; a.isRemovedOnCompletion = false; l.add(a, forKey: "f") }
        let k = "\(playing)\(reel.count)\(image.map { ObjectIdentifier($0).hashValue } ?? 0)"; if v.key != k { v.key = k; v.play?() }
    }
}

/// The person performing an exercise. A still appears at once and starts moving when the sheet is ready.
struct FigureView: View {
    var ex: Exercise?; var playing = true
    @State private var img: CGImage?
    /// The movement is the content, so Reduce Motion leaves it running; Auto-Play Animated Images is the switch meant for it.
    @Environment(\.accessibilityPlayAnimatedImages) private var play
    var body: some View {
        let f = ex.flatMap { Figures.id($0.id) }
        ZStack {
            if let f { if img == nil, let s = Figures.still(f) { Image(uiImage: s).resizable().interpolation(.high).scaledToFit() }; SheetPlayer(image: img, reel: Figures.reel(f), playing: playing && play && !Demo.freeze).opacity(img == nil ? 0 : 1) }
            else if let ex { if let u = ex.image, let i = MediaStore.image(u) { Image(uiImage: i).resizable().scaledToFill() } else { BodyMap(m: ex.weights).padding(6) } }
        }
        .aspectRatio(1, contentMode: .fit).accessibilityHidden(true)
        .task(id: f) { img = f.flatMap(Figures.cached); if img == nil, let f { let i = await Figures.sheet(f); if !Task.isCancelled { img = i } } }
    }
}
extension Exercise { var weights: [String: Double] { var o = [m: 1.0]; s.forEach { o[$0] = 0.45 }; return o } }

/// Small still of the person, used in lists.
struct Thumb: View {
    var ex: Exercise?; var size: CGFloat = 54
    var body: some View {
        ZStack { RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).fill(RadialGradient(colors: [C.glow, C.raised], center: .top, startRadius: 0, endRadius: size))
            if let f = ex.flatMap({ Figures.id($0.id) }), let i = Figures.still(f) { Image(uiImage: i).resizable().interpolation(.high).scaledToFit().padding(size * 0.02) }
            else if let u = ex?.image, let i = MediaStore.image(u, 240) { Image(uiImage: i).resizable().scaledToFill() }
            else if let ex { BodyMap(m: ex.weights).padding(size * 0.1) } else { Image(systemName: "questionmark").foregroundStyle(C.dim) }
        }.frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)).accessibilityHidden(true)
    }
}

/// The signature of the app: the person in front of a weight plate, lit from above.
struct Stage: View {
    var ex: Exercise?; var height: CGFloat = 300; var playing = true
    var body: some View {
        ZStack {
            Plate().frame(width: height * 1.12, height: height * 1.12).offset(y: -height * 0.02)
            Ellipse().fill(RadialGradient(colors: [.black.opacity(0.22), .clear], center: .center, startRadius: 0, endRadius: height * 0.42)).frame(width: height * 0.95, height: height * 0.12).offset(y: height * 0.42)
            FigureView(ex: ex, playing: playing).frame(height: height)
        }.frame(maxWidth: .infinity).frame(height: height)
    }
}
struct Plate: View {
    var body: some View { GeometryReader { g in let s = min(g.size.width, g.size.height)
        ZStack { Circle().fill(RadialGradient(colors: [C.glow, C.glow.opacity(0.25)], center: .top, startRadius: 0, endRadius: s)); Circle().strokeBorder(C.ring, lineWidth: s * 0.012); Circle().inset(by: s * 0.07).stroke(C.ring, lineWidth: s * 0.03); Circle().inset(by: s * 0.33).stroke(C.ring, lineWidth: s * 0.012) }.frame(width: s, height: s).position(x: g.size.width / 2, y: g.size.height / 2) } }
}

/// Front and back of the same person; the stronger the colour, the more sets, relative to the most trained muscle.
struct BodyMap: View {
    var m: [String: Double]
    private static let parts = ["abdominals", "shoulders", "biceps", "triceps", "forearms", "quadriceps", "hamstrings", "calves", "glutes", "adductors", "abductors", "lats", "upper_back", "traps", "lower_back", "chest", "neck"]
    var body: some View {
        var v = m; if let f = m["full_body"], f > 0 { for k in ["chest", "upper_back", "quadriceps", "hamstrings", "shoulders", "abdominals", "glutes"] { v[k] = max(v[k] ?? 0, f) } }
        let top = max(Self.parts.compactMap { v[$0] }.max() ?? 0, 0.001)
        return ZStack { if let b = Figures.body("base") { Image(uiImage: b).resizable().interpolation(.high).scaledToFit() }; ForEach(Self.parts.filter { (v[$0] ?? 0) > 0 }, id: \.self) { k in if let i = Figures.body(k) { Image(uiImage: i).resizable().interpolation(.high).scaledToFit().opacity(0.25 + 0.75 * (v[k]! / top)) } } }
            .aspectRatio(660 / 640, contentMode: .fit).environment(\.layoutDirection, .leftToRight).accessibilityElement(children: .ignore).accessibilityLabel(v.filter { $0.value > 0 }.sorted { $0.value > $1.value }.prefix(4).map { muscleName($0.key) }.joined(separator: isAr ? "، " : ", "))
    }
}
