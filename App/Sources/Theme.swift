import SwiftUI

extension UIColor { convenience init(_ hex: UInt32, _ a: CGFloat = 1) { self.init(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a) } }
/// Petrol and coral. Every colour has a dark and a light value.
enum C {
    private static func c(_ dark: UInt32, _ light: UInt32) -> Color { Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light) }) }
    static let bg = c(0x07191C, 0xE9F1F0), card = c(0x0F272B, 0xFFFFFF), raised = c(0x18383D, 0xDFEAE9), line = c(0x23474D, 0xC9D9D8)
    static let text = c(0xECF5F4, 0x0C2B2F), dim = c(0x93AEB0, 0x4F6B6E)
    static let accent = c(0xFF7A4D, 0xFF7A4D), on = c(0x1F0B03, 0x1F0B03), accentText = c(0xFF8D66, 0xB83E14), soft = c(0x33251F, 0xFFE4DA)
    static let mint = c(0x46D3A4, 0x12805C), mintBg = c(0x123A34, 0xD3F1E6), red = c(0xFF6B6B, 0xC0282D), amber = c(0xE8B04A, 0x946200), blue = c(0x6DB7F2, 0x1F6FB0)
    static let glow = c(0x1C525A, 0xC3DEDB), ring = c(0x1A4047, 0xD3E3E1)
    /// Chart series, in fixed order.
    static let series = [c(0xF2673A, 0xD9501F), c(0x3FA3D8, 0x1F6FC0), c(0xBC8A2B, 0xA06E00), c(0x1FA37D, 0x0F8A62)]
    static let supersets = [c(0x6DB7F2, 0x1F6FB0), c(0xE8B04A, 0x946200), c(0xC79BF2, 0x7A43B6), c(0x46D3A4, 0x12805C), c(0xF28BB5, 0xB03468), c(0x9CC94A, 0x567A0B)]
}
enum Wt: String { case r = "ReadexPro-Regular", m = "ReadexPro-Medium", s = "ReadexPro-SemiBold", b = "ReadexPro-Bold" }
extension Font {
    static func ui(_ size: CGFloat, _ w: Wt = .r) -> Font { .custom(w.rawValue, size: size, relativeTo: size >= 28 ? .largeTitle : size >= 20 ? .title2 : size <= 12 ? .caption : .body) }
    /// Numerals: tight, heavy, every digit the same width.
    static func num(_ size: CGFloat, _ w: Font.Weight = .bold) -> Font { .system(size: size, weight: w).width(.condensed).monospacedDigit() }
}
extension View {
    func ui(_ s: CGFloat, _ w: Wt = .r, _ c: Color = C.text) -> some View { font(.ui(s, w)).foregroundStyle(c).padding(.vertical, isAr ? s * 0.05 : 0) }
    func num(_ s: CGFloat, _ c: Color = C.text, _ w: Font.Weight = .bold) -> some View { font(.num(s, w)).foregroundStyle(c) }
}
extension Animation { static let pop = Animation.spring(response: 0.38, dampingFraction: 0.78), soft = Animation.spring(response: 0.5, dampingFraction: 0.9) }
/// `num` as in numerals above hides the parser of the same name inside views.
func number(_ s: String?) -> Double? { num(s) }
