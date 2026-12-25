import SwiftUI

@main struct HadeedApp: App {
    init() {
        #if DEBUG
        Demo.seed()
        #endif
        Look.bars()
    }
    var body: some Scene { WindowGroup { Root() } }
}

/// The parts of iOS that SwiftUI does not style itself.
@MainActor enum Look {
    static func bars() {
        func f(_ w: Wt, _ s: CGFloat) -> UIFont { UIFont(name: w.rawValue, size: s) ?? .systemFont(ofSize: s, weight: .semibold) }
        let title: [NSAttributedString.Key: Any] = [.font: f(.s, 17), .foregroundColor: UIColor(C.text)], large: [NSAttributedString.Key: Any] = [.font: f(.b, 31), .foregroundColor: UIColor(C.text)]
        let clear = UINavigationBarAppearance(); clear.configureWithTransparentBackground(); clear.titleTextAttributes = title; clear.largeTitleTextAttributes = large
        let blur = UINavigationBarAppearance(); blur.configureWithDefaultBackground(); blur.backgroundEffect = UIBlurEffect(style: .systemThinMaterial); blur.backgroundColor = UIColor(C.bg).withAlphaComponent(0.55); blur.shadowColor = .clear; blur.titleTextAttributes = title; blur.largeTitleTextAttributes = large
        let n = UINavigationBar.appearance(); n.standardAppearance = blur; n.compactAppearance = blur; n.scrollEdgeAppearance = clear; n.tintColor = UIColor(C.accentText)
        side()
    }
    /// Which side pages slide in from and where the back button sits.
    static func side() { let s: UISemanticContentAttribute = isAr ? .forceRightToLeft : .forceLeftToRight; UIView.appearance().semanticContentAttribute = s; UINavigationBar.appearance().semanticContentAttribute = s; UserDefaults.standard.set([isAr ? "ar" : "en"], forKey: "AppleLanguages") }
    static func theme(_ m: ThemeMode) { for w in Ask.scene?.windows ?? [] { UIView.transition(with: w, duration: 0.35, options: .transitionCrossDissolve) { w.overrideUserInterfaceStyle = m == .dark ? .dark : m == .light ? .light : .unspecified } } }
}

/// The back button is only its arrow, without the name of the page before.
extension UINavigationController { override open func viewWillLayoutSubviews() { super.viewWillLayoutSubviews(); navigationBar.items?.forEach { if $0.backButtonDisplayMode != .minimal { $0.backButtonDisplayMode = .minimal } } } }

struct Root: View {
    @State private var store = Store.shared; @Environment(\.scenePhase) private var phase
    var body: some View {
        let s = store.settings
        Group { if s.chosen { Shell().transition(.opacity) } else { Welcome().transition(.opacity) } }
            .id(s.lang).environment(\.layoutDirection, s.lang == .ar ? .rightToLeft : .leftToRight).environment(\.locale, Locale(identifier: s.lang == .ar ? "ar@numbers=latn;calendar=gregorian" : "en_US")).environment(\.calendar, cal)
            .tint(C.accentText).dynamicTypeSize(.xSmall ... .accessibility1)
            .onAppear { Look.theme(s.theme); _ = Syncer.shared; RestTimer.resume() }.onChange(of: s.theme) { _, m in Look.theme(m) }.onChange(of: s.lang) { Look.side() }
            .onChange(of: store.storageError) { _, e in if e != nil { Toast.show(t("ما قدرنا نحفظ على الجهاز. تأكد من المساحة.", "Could not save on this device. Check free space."), .bad); store.storageError = nil } }
            .onChange(of: phase) { _, p in if p == .background { let b = UIApplication.shared.beginBackgroundTask(); store.flush(); Task { if Syncer.shared.url != nil, Syncer.shared.pending > 0 { await Syncer.shared.sync() }; UIApplication.shared.endBackgroundTask(b) } } else if p == .active { RestTimer.resume() } }
    }
}

/// First launch: pick a language. It can be changed later in Settings.
struct Welcome: View {
    @State private var on = Demo.freeze
    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 10)
            Stage(ex: Library.byName["Clean and Jerk"] ?? Library.byName["Deadlift (Barbell)"] ?? Library.all.first { $0.pop != nil }, height: 330).scaleEffect(on ? 1 : 0.8).opacity(on ? 1 : 0)
            Spacer(minLength: 10)
            VStack(spacing: 2) { Text(verbatim: "حديد").font(.ui(50, .b)).foregroundStyle(C.text); Text(verbatim: "Hadeed").ui(20, .m, C.dim) }.offset(y: on ? 0 : 24).opacity(on ? 1 : 0)
            VStack(spacing: 4) { Text(verbatim: "اختر اللغة").ui(17, .m); Text(verbatim: "Choose your language").ui(15, .r, C.dim) }.padding(.top, 26).opacity(on ? 1 : 0)
            VStack(spacing: 10) { pick("العربية", .ar, .main); pick("English", .en, .soft) }.padding(.top, 16).offset(y: on ? 0 : 40).opacity(on ? 1 : 0)
        }.padding(.horizontal, 24).padding(.bottom, 20).background { Backdrop() }.onAppear { withAnimation(.spring(response: 0.9, dampingFraction: 0.8)) { on = true } }
    }
    private func pick(_ n: String, _ l: Lang, _ k: Btn.Kind) -> some View { Btn(n, nil, k) { Buzz.ok(); withAnimation(.soft) { Store.shared.settings.lang = l; Store.shared.settings.chosen = true } } }
}
