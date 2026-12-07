import SwiftUI

/// Klasik yapboz parçası: her kenar düz (0), dışa çıkıntılı (+1) ya da içe girintili (-1).
/// Parçanın çerçevesi hücreden her yönde `margin` kadar büyüktür (çıkıntılar sığsın diye).
struct PieceShape: Shape {
    let top: Int, right: Int, bottom: Int, left: Int
    let cell: CGSize
    let margin: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let m = margin
        let tl = CGPoint(x: m, y: m)
        let tr = CGPoint(x: m + cell.width, y: m)
        let br = CGPoint(x: m + cell.width, y: m + cell.height)
        let bl = CGPoint(x: m, y: m + cell.height)
        let k = min(cell.width, cell.height)
        p.move(to: tl)
        edge(&p, tl, tr, top, k)
        edge(&p, tr, br, right, k)
        edge(&p, br, bl, bottom, k)
        edge(&p, bl, tl, left, k)
        p.closeSubpath()
        return p
    }

    /// a'dan b'ye bir kenar; saat yönünde gidildiği için dış normal (u.y, -u.x).
    private func edge(_ p: inout Path, _ a: CGPoint, _ b: CGPoint, _ s: Int, _ k: CGFloat) {
        guard s != 0 else { p.addLine(to: b); return }
        let dx = b.x - a.x, dy = b.y - a.y
        let L = hypot(dx, dy)
        let u = CGPoint(x: dx / L, y: dy / L)
        let n = CGPoint(x: u.y, y: -u.x)
        let sg = CGFloat(s)
        // t: kenar boyunca oran (0…1), h: dışa doğru, hücrenin kısa kenarına göre
        func P(_ t: CGFloat, _ h: CGFloat) -> CGPoint {
            CGPoint(x: a.x + u.x * t * L + n.x * h * k * sg,
                    y: a.y + u.y * t * L + n.y * h * k * sg)
        }
        let c: CGFloat = 0.5, w: CGFloat = 0.13 * k / L         // boyun genişliği kenar uzunluğuna göre
        p.addLine(to: P(c - w * 1.25, 0))
        p.addCurve(to: P(c - w, 0.14), control1: P(c - w * 0.6, 0.02), control2: P(c - w * 0.4, 0.08))
        p.addCurve(to: P(c, 0.29), control1: P(c - w * 2.3, 0.23), control2: P(c - w * 1.3, 0.31))
        p.addCurve(to: P(c + w, 0.14), control1: P(c + w * 1.3, 0.31), control2: P(c + w * 2.3, 0.23))
        p.addCurve(to: P(c + w * 1.25, 0), control1: P(c + w * 0.4, 0.08), control2: P(c + w * 0.6, 0.02))
        p.addLine(to: b)
    }
}
