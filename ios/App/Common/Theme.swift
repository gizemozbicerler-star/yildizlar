import SwiftUI

/// Çocuğa göre renkler: Aria toz pembe, Atlas sarı-lacivert.
struct KidTheme {
    let main: Color
    let soft: Color
    let back: Color

    static func forKid(_ kid: String?) -> KidTheme {
        if kid == "atlas" {
            return KidTheme(main: Color(red: 0.09, green: 0.23, blue: 0.56),
                            soft: Color(red: 1.0, green: 0.85, blue: 0.2),
                            back: Color(red: 0.95, green: 0.96, blue: 1.0))
        }
        return KidTheme(main: Color(red: 0.93, green: 0.36, blue: 0.62),
                        soft: Color(red: 1.0, green: 0.84, blue: 0.91),
                        back: Color(red: 1.0, green: 0.96, blue: 0.97))
    }
}

/// Web tarafından gelen bir resim (ad + görsel).
struct Page: Identifiable {
    let id = UUID()
    let name: String
    let image: UIImage
}

extension UIImage {
    /// "data:image/png;base64,...." biçimindeki adresi resme çevirir.
    static func fromDataURL(_ s: String) -> UIImage? {
        guard let comma = s.firstIndex(of: ",") else { return nil }
        let head = s[..<comma]
        let body = String(s[s.index(after: comma)...])
        if head.contains(";base64") {
            guard let d = Data(base64Encoded: body, options: .ignoreUnknownCharacters) else { return nil }
            return UIImage(data: d)
        }
        return nil
    }

    /// Yönü düzeltilmiş, ölçeği 1 olan CGImage.
    func normalizedCG(maxSide: CGFloat? = nil) -> CGImage? {
        var size = CGSize(width: self.size.width * scale, height: self.size.height * scale)
        if let m = maxSide, max(size.width, size.height) > m {
            let k = m / max(size.width, size.height)
            size = CGSize(width: (size.width * k).rounded(), height: (size.height * k).rounded())
        }
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        let r = UIGraphicsImageRenderer(size: size, format: f)
        let img = r.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            self.draw(in: CGRect(origin: .zero, size: size))
        }
        return img.cgImage
    }
}
