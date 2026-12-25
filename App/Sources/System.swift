import SwiftUI
import AVFoundation
import Network
import Security
import UserNotifications
import PhotosUI

/* ---------- touch and sound ---------- */
enum Buzz { static func light() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }; static func pick() { UISelectionFeedbackGenerator().selectionChanged() }; static func ok() { UINotificationFeedbackGenerator().notificationOccurred(.success) }; static func bad() { UINotificationFeedbackGenerator().notificationOccurred(.error) } }
enum Sound {
    private static var players: [String: AVAudioPlayer] = [:]
    static func play(_ n: String, _ v: Vol) {
        guard v != .off else { return }; let level: Float = v == .low ? 0.3 : v == .normal ? 0.65 : 1
        if players.isEmpty { try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers]) }
        if players[n] == nil, let u = Bundle.main.url(forResource: n, withExtension: "wav", subdirectory: "sounds") { players[n] = try? AVAudioPlayer(contentsOf: u) }
        guard let p = players[n] else { return }; p.volume = level; p.currentTime = 0; p.play()
    }
}

/* ---------- the rest timer: counts in the app, notifies outside it ---------- */
@MainActor enum RestTimer {
    private static var timer: Timer?
    private static var store: Store { .shared }
    static func start(_ sec: Int, _ exId: String? = nil) { set(Rest(end: nowMs() + Double(sec) * 1000, total: Double(sec), exId: exId)) }
    static func add(_ d: Int) { guard var r = store.rest else { return }; r.end += Double(d) * 1000; r.total = max(1, r.total + Double(d)); if r.end <= nowMs() { stop() } else { set(r) } }
    static func stop() { timer?.invalidate(); withAnimation(.pop) { store.rest = nil }; UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["rest"]) }
    /// After the app was closed: keep counting, or drop a rest that ended meanwhile.
    static func resume() { guard let r = store.rest else { return }; if r.end <= nowMs() { store.rest = nil } else { set(r) } }
    private static func set(_ r: Rest) {
        withAnimation(.pop) { store.rest = r }; timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: max(0.05, (r.end - nowMs()) / 1000), repeats: false) { _ in Task { @MainActor in guard let q = store.rest, q.end <= nowMs() + 60 else { return }; if UIApplication.shared.applicationState == .active { Sound.play(store.settings.timerSound, store.settings.timerVol); Buzz.ok() }; withAnimation(.pop) { store.rest = nil } } }
        notify(r)
    }
    private static func notify(_ r: Rest) {
        let c = UNUserNotificationCenter.current(); c.removePendingNotificationRequests(withIdentifiers: ["rest"]); guard store.settings.notifyRest, r.end - nowMs() > 1500, !Demo.on else { return }
        let n = UNMutableNotificationContent(); n.title = t("انتهت الراحة", "Rest is over"); n.body = r.exId.flatMap { store.ex($0) }.map { t("المجموعة الجاية: ", "Next set: ") + exName($0) } ?? t("يلا المجموعة الجاية", "Time for the next set"); if store.settings.timerVol != .off { n.sound = .default }; let end = r.end
        Task { guard (try? await c.requestAuthorization(options: [.alert, .sound])) == true else { return }; let left = (end - nowMs()) / 1000; if left > 1, Store.shared.rest?.end == end { try? await c.add(UNNotificationRequest(identifier: "rest", content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: left, repeats: false))) } }
    }
}

/* ---------- internet and the server key ---------- */
enum Keychain {
    private static let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "app.hadeed.key"]
    static func get() -> String? { var o: AnyObject?; let s = SecItemCopyMatching(q.merging([kSecReturnData as String: true]) { $1 } as CFDictionary, &o); return s == errSecSuccess ? (o as? Data).flatMap { String(data: $0, encoding: .utf8) } : nil }
    static func set(_ v: String?) { SecItemDelete(q as CFDictionary); if let v { SecItemAdd(q.merging([kSecValueData as String: Data(v.utf8), kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]) { $1 } as CFDictionary, nil) } }
}
extension Syncer {
    static let shared: Syncer = { let y = Syncer(store: .shared, key: Keychain.get(), saveKey: Keychain.set); if !Demo.on { y.watch() }; return y }()
    private func watch() {
        let m = NWPathMonitor(); m.pathUpdateHandler = { p in let ok = p.status == .satisfied; Task { @MainActor in if Syncer.shared.online != ok { withAnimation(.pop) { Syncer.shared.online = ok } } } }; m.start(queue: .global(qos: .utility)); monitor = m
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in Task { @MainActor in if Syncer.shared.url != nil { await Syncer.shared.sync() } } }
        if url != nil { Task { await sync() } }
    }
}
private var monitor: NWPathMonitor?

/* ---------- questions ---------- */
@MainActor enum Ask {
    static var scene: UIWindowScene? { UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first }
    static var top: UIViewController? { var v = scene?.windows.first { $0.isKeyWindow }?.rootViewController; while let p = v?.presentedViewController, !p.isBeingDismissed { v = p }; return v }
    private static func show(_ a: UIAlertController) { a.view.tintColor = UIColor(C.accentText); a.view.semanticContentAttribute = isAr ? .forceRightToLeft : .forceLeftToRight; top?.present(a, animated: true) }
    static func confirm(_ title: String, _ msg: String = "", _ ok: String, danger: Bool = false, cancel: String? = nil) async -> Bool {
        guard top != nil else { return false }
        return await withCheckedContinuation { c in let a = UIAlertController(title: title, message: msg.isEmpty ? nil : msg, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: cancel ?? t("إلغاء", "Cancel"), style: .cancel) { _ in c.resume(returning: false) }); a.addAction(UIAlertAction(title: ok, style: danger ? .destructive : .default) { _ in c.resume(returning: true) }); show(a) }
    }
    static func text(_ title: String, _ value: String = "", msg: String? = nil, placeholder: String = "", keys: UIKeyboardType = .default, ok: String? = nil) async -> String? {
        guard top != nil else { return nil }
        return await withCheckedContinuation { c in let a = UIAlertController(title: title, message: msg, preferredStyle: .alert); a.addTextField { $0.text = value; $0.placeholder = placeholder; $0.keyboardType = keys; $0.textAlignment = .natural; $0.clearButtonMode = .whileEditing }
            a.addAction(UIAlertAction(title: t("إلغاء", "Cancel"), style: .cancel) { _ in c.resume(returning: nil) }); a.addAction(UIAlertAction(title: ok ?? t("حفظ", "Save"), style: .default) { [weak a] _ in c.resume(returning: a?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") }); show(a) }
    }
    static func number(_ title: String, _ value: Double? = nil) async -> Double? { num(await text(title, value.map(trim) ?? "", keys: .decimalPad)) }
    static func share(_ items: [Any]) { let v = UIActivityViewController(activityItems: items, applicationActivities: nil); top?.present(v, animated: true) }
    static func shareFile(_ name: String, _ text: String) { let u = FileManager.default.temporaryDirectory.appendingPathComponent(name); do { try text.data(using: .utf8)?.write(to: u); share([u]) } catch { Toast.show(t("ما قدرنا نجهز الملف", "Could not create the file"), .bad) } }
}

/* ---------- short messages above everything, sheets included ---------- */
@MainActor @Observable final class Toast {
    enum Kind { case ok, bad, pr }
    static let shared = Toast(); private(set) var text = ""; private(set) var kind = Kind.ok; private(set) var on = false; @ObservationIgnored private var n = 0; @ObservationIgnored private var window: UIWindow?
    static func show(_ s: String, _ k: Kind = .ok) { shared.go(s, k) }
    private func go(_ s: String, _ k: Kind) {
        if window == nil, let sc = Ask.scene { let w = Through(windowScene: sc), h = UIHostingController(rootView: ToastView()); h.view.backgroundColor = .clear; w.rootViewController = h; w.windowLevel = .alert + 1; w.backgroundColor = .clear; w.isHidden = false; window = w }
        window?.overrideUserInterfaceStyle = Ask.scene?.windows.first { $0.isKeyWindow }?.overrideUserInterfaceStyle ?? .unspecified
        n += 1; let me = n; withAnimation(.pop) { text = s; kind = k; on = true }; UIAccessibility.post(notification: .announcement, argument: s); Task { try? await Task.sleep(for: .seconds(k == .pr ? 3.2 : 2.4)); if me == n { withAnimation(.soft) { on = false } } }
    }
    private final class Through: UIWindow { override func hitTest(_ p: CGPoint, with e: UIEvent?) -> UIView? { nil } }
}
private struct ToastView: View {
    var o = Toast.shared
    var body: some View { VStack { if o.on { HStack(spacing: 10) { Image(systemName: o.kind == .ok ? "checkmark.circle.fill" : o.kind == .pr ? "medal.fill" : "exclamationmark.circle.fill").font(.system(size: 19, weight: .semibold)).foregroundStyle(o.kind == .ok ? C.mint : o.kind == .pr ? C.accent : C.red).symbolEffect(.bounce, value: o.text); Text(o.text).ui(15, .m) }.padding(.horizontal, 18).padding(.vertical, 13).background(C.raised, in: Capsule()).overlay(Capsule().stroke(C.line)).shadow(color: .black.opacity(0.25), radius: 16, y: 6).padding(.top, 6).transition(.move(edge: .top).combined(with: .opacity)) }; Spacer() }.frame(maxWidth: .infinity).padding(.horizontal, 16).environment(\.layoutDirection, isAr ? .rightToLeft : .leftToRight) }
}

/* ---------- photos and videos, copied into the app's own folder ---------- */
enum MediaStore {
    static func save(_ img: UIImage) -> Media? { let s = min(1, 1600 / max(img.size.width, img.size.height)), z = CGSize(width: img.size.width * s, height: img.size.height * s), f = UIGraphicsImageRendererFormat(); f.scale = 1; let r = UIGraphicsImageRenderer(size: z, format: f).image { _ in img.draw(in: CGRect(origin: .zero, size: z)) }; let u = "media/\(uid()).jpg"; guard let d = r.jpegData(compressionQuality: 0.82), (try? d.write(to: Store.shared.mediaURL(u), options: .atomic)) != nil else { return nil }; return Media(uri: u, type: .image) }
    static func load(_ items: [PhotosPickerItem]) async -> [Media] {
        var o: [Media] = []
        for i in items { if i.supportedContentTypes.contains(where: { $0.conforms(to: .movie) }) { if let m = try? await i.loadTransferable(type: Movie.self) { o.append(Media(uri: m.uri, type: .video)) } } else if let d = try? await i.loadTransferable(type: Data.self), let img = UIImage(data: d), let m = save(img) { o.append(m) } }
        return o
    }
    struct Movie: Transferable { let uri: String; static var transferRepresentation: some TransferRepresentation { FileRepresentation(importedContentType: .movie) { f in let u = "media/\(uid()).\(f.file.pathExtension.isEmpty ? "mov" : f.file.pathExtension)"; try FileManager.default.copyItem(at: f.file, to: Store.shared.mediaURL(u)); return Movie(uri: u) } } }
    private static let cache = NSCache<NSString, UIImage>()
    static func image(_ uri: String, _ px: CGFloat = 900) -> UIImage? {
        let k = "\(uri)@\(px)" as NSString; if let i = cache.object(forKey: k) { return i }; let u = Store.shared.mediaURL(uri); var out: UIImage?
        if uri.hasSuffix("jpg") { let o = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: px, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary; if let s = CGImageSourceCreateWithURL(u as CFURL, nil), let c = CGImageSourceCreateThumbnailAtIndex(s, 0, o) { out = UIImage(cgImage: c) } }
        else { let g = AVAssetImageGenerator(asset: AVURLAsset(url: u)); g.appliesPreferredTrackTransform = true; g.maximumSize = CGSize(width: px, height: px); if let c = try? g.copyCGImage(at: .zero, actualTime: nil) { out = UIImage(cgImage: c) } }
        if let out { cache.setObject(out, forKey: k) }; return out
    }
}
struct Camera: UIViewControllerRepresentable {
    var done: (UIImage?) -> Void
    func makeUIViewController(context: Context) -> UIImagePickerController { let v = UIImagePickerController(); v.sourceType = .camera; v.delegate = context.coordinator; return v }
    func updateUIViewController(_ v: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Co { Co(done) }
    final class Co: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate { let done: (UIImage?) -> Void; init(_ d: @escaping (UIImage?) -> Void) { done = d }; func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo i: [UIImagePickerController.InfoKey: Any]) { done(i[.originalImage] as? UIImage) }; func imagePickerControllerDidCancel(_ p: UIImagePickerController) { done(nil) } }
}
