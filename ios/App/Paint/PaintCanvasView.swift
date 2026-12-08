import PencilKit
import UIKit

/// Boyama tuvali: alt katta dokun-boya dolgular, ortada PencilKit fırça çizgileri,
/// en üstte çizgi resmi (çizgiler hep üstte kalır, boya taşsa da çizgi bozulmaz).
/// Tüm katmanlar resmin piksel boyutundaki `art` görünümünde durur; ekrana sığdırmak için ölçeklenir.
final class PaintCanvasView: UIView, PKCanvasViewDelegate {
    enum Mode: String, CaseIterable { case fill, crayon, marker, pencil, eraser }

    private enum Action {
        case fill([UInt8])
        case stroke(PKDrawing)
    }

    var mode: Mode = .fill { didSet { applyTool() } }
    var color: UIColor = .systemPink { didSet { applyTool() } }
    var glitter = false
    var sizeFactor: CGFloat = 1 { didSet { applyTool() } }
    var onChange: (() -> Void)?

    private let art = UIView()
    private let fillView = UIImageView()
    private let canvas = PKCanvasView()
    private let lineView = UIImageView()

    private var w = 0, h = 0
    private var blocked: [UInt8] = []   // 1 = çizgi (dolgu sınırı)
    private var pixels: [UInt8] = []    // dolgu katmanı, RGBA
    private var history: [Action] = []
    private var lastDrawing = PKDrawing()
    private var ignoreChange = false
    private(set) var loadedID: UUID?

    var canUndo: Bool { !history.isEmpty }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        addSubview(art)
        art.backgroundColor = .white
        art.layer.cornerRadius = 0
        art.layer.shadowColor = UIColor.black.cgColor
        art.layer.shadowOpacity = 0.12
        art.layer.shadowRadius = 12
        art.layer.shadowOffset = CGSize(width: 0, height: 4)
        [fillView, canvas, lineView].forEach(art.addSubview)
        fillView.contentMode = .scaleToFill
        lineView.contentMode = .scaleToFill
        fillView.layer.magnificationFilter = .linear
        lineView.isUserInteractionEnabled = false

        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.drawingPolicy = .anyInput           // parmak da, Apple Pencil da çizer
        canvas.isScrollEnabled = false
        canvas.overrideUserInterfaceStyle = .light
        canvas.delegate = self

        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        tap.cancelsTouchesInView = false
        addGestureRecognizer(tap)
        applyTool()
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: Yerleşim

    override func layoutSubviews() {
        super.layoutSubviews()
        guard w > 0, h > 0, bounds.width > 0, bounds.height > 0 else { return }
        let k = min(bounds.width / CGFloat(w), bounds.height / CGFloat(h))
        art.transform = .identity
        art.bounds = CGRect(x: 0, y: 0, width: w, height: h)
        art.center = CGPoint(x: bounds.midX, y: bounds.midY)
        art.transform = CGAffineTransform(scaleX: k, y: k)
    }

    // MARK: Resmi yükle

    func load(_ page: Page) {
        guard loadedID != page.id, let cg = page.image.normalizedCG(maxSide: 1200) else { return }
        loadedID = page.id
        w = cg.width
        h = cg.height
        let n = w * h

        var gray = [UInt8](repeating: 255, count: n)
        gray.withUnsafeMutableBytes { buf in
            if let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                   bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                                   bitmapInfo: CGImageAlphaInfo.none.rawValue) {
                ctx.interpolationQuality = .high
                ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            }
        }

        // Çizgi maskesi ve 1 piksel genişletilmiş sınır (ince boşluklardan taşmasın).
        var line = [UInt8](repeating: 0, count: n)
        for i in 0..<n where gray[i] < 150 { line[i] = 1 }
        var b = line
        for y in 0..<h {
            for x in 0..<w where line[y * w + x] == 1 {
                if x > 0 { b[y * w + x - 1] = 1 }
                if x < w - 1 { b[y * w + x + 1] = 1 }
                if y > 0 { b[(y - 1) * w + x] = 1 }
                if y < h - 1 { b[(y + 1) * w + x] = 1 }
            }
        }
        blocked = b

        // Çizgi katmanı: koyu mor-siyah, beyazlar saydam.
        var ov = [UInt8](repeating: 0, count: n * 4)
        for i in 0..<n {
            let a = 255 - Int(gray[i])
            guard a > 8 else { continue }
            ov[i * 4] = UInt8(42 * a / 255)
            ov[i * 4 + 1] = UInt8(35 * a / 255)
            ov[i * 4 + 2] = UInt8(51 * a / 255)
            ov[i * 4 + 3] = UInt8(a)
        }
        lineView.image = image(from: ov)

        pixels = [UInt8](repeating: 255, count: n * 4)
        fillView.image = image(from: pixels)

        ignoreChange = true
        canvas.drawing = PKDrawing()
        ignoreChange = false
        lastDrawing = PKDrawing()
        history = []

        for v in [fillView, canvas, lineView] as [UIView] {
            v.frame = CGRect(x: 0, y: 0, width: w, height: h)
        }
        setNeedsLayout()
        onChange?()
    }

    private func image(from bytes: [UInt8]) -> UIImage? {
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let cg = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32,
                               bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                               provider: provider, decode: nil, shouldInterpolate: true,
                               intent: .defaultIntent) else { return nil }
        return UIImage(cgImage: cg)
    }

    // MARK: Araç

    private func applyTool() {
        canvas.isUserInteractionEnabled = mode != .fill
        let f = sizeFactor
        switch mode {
        case .fill: break
        case .crayon: canvas.tool = PKInkingTool(.crayon, color: color, width: 26 * f)
        case .marker: canvas.tool = PKInkingTool(.marker, color: color, width: 30 * f)
        case .pencil: canvas.tool = PKInkingTool(.pen, color: color, width: 9 * f)
        case .eraser: canvas.tool = PKEraserTool(.bitmap, width: 44 * f)
        }
    }

    // MARK: Dokun-boya

    @objc private func tapped(_ g: UITapGestureRecognizer) {
        guard mode == .fill, w > 0 else { return }
        let p = g.location(in: art)
        let x = Int(p.x), y = Int(p.y)
        guard x >= 0, y >= 0, x < w, y < h else { return }
        if floodFill(x, y) {
            fillView.image = image(from: pixels)
            Feedback.shared.pop()
            sparkle(at: p, count: glitter ? 70 : 14)
            onChange?()
        }
    }

    private func floodFill(_ x0: Int, _ y0: Int) -> Bool {
        // Çizginin üstüne dokunulduysa en yakın boş noktayı bul.
        var start = -1
        search: for r in 0...10 {
            for dy in -r...r {
                for dx in -r...r where abs(dx) == r || abs(dy) == r {
                    let x = x0 + dx, y = y0 + dy
                    if x >= 0, y >= 0, x < w, y < h, blocked[y * w + x] == 0 { start = y * w + x; break search }
                }
            }
        }
        guard start >= 0 else { return false }

        var cr: CGFloat = 0, cg: CGFloat = 0, cb: CGFloat = 0, ca: CGFloat = 0
        color.getRed(&cr, green: &cg, blue: &cb, alpha: &ca)
        let R = Int(cr * 255), G = Int(cg * 255), B = Int(cb * 255)
        if !glitter, Int(pixels[start * 4]) == R, Int(pixels[start * 4 + 1]) == G, Int(pixels[start * 4 + 2]) == B {
            return false
        }

        let before = pixels
        let n = w * h, W = w, H = h
        var seen = [UInt8](repeating: 0, count: n)
        var region: [Int] = []
        region.reserveCapacity(n / 4)

        blocked.withUnsafeBufferPointer { bl in
            seen.withUnsafeMutableBufferPointer { sn in
                var stack = [start]
                sn[start] = 1
                while let p = stack.popLast() {
                    region.append(p)
                    let x = p % W, y = p / W
                    if x > 0, sn[p - 1] == 0, bl[p - 1] == 0 { sn[p - 1] = 1; stack.append(p - 1) }
                    if x < W - 1, sn[p + 1] == 0, bl[p + 1] == 0 { sn[p + 1] = 1; stack.append(p + 1) }
                    if y > 0, sn[p - W] == 0, bl[p - W] == 0 { sn[p - W] = 1; stack.append(p - W) }
                    if y < H - 1, sn[p + W] == 0, bl[p + W] == 0 { sn[p + W] = 1; stack.append(p + W) }
                }
                // Çizginin altına 2 piksel taşır: kenarlarda beyaz halka kalmasın.
                var edge = region
                for _ in 0..<2 {
                    var next: [Int] = []
                    for p in edge {
                        let x = p % W, y = p / W
                        for q in [x > 0 ? p - 1 : -1, x < W - 1 ? p + 1 : -1, y > 0 ? p - W : -1, y < H - 1 ? p + W : -1]
                        where q >= 0 && sn[q] == 0 && bl[q] == 1 {
                            sn[q] = 2
                            next.append(q)
                        }
                    }
                    region.append(contentsOf: next)
                    edge = next
                }
            }
        }

        pixels.withUnsafeMutableBufferPointer { px in
            for p in region {
                var r = R, g = G, b = B
                if glitter {
                    // Simli doku: parlaklığı dalgalandır, arada beyaz pırıltılar.
                    let v = Int.random(in: -34...34)
                    r += v; g += v; b += v
                    if Int.random(in: 0..<45) == 0 { r = 255; g = 255; b = 255 }
                }
                px[p * 4] = UInt8(clamping: r)
                px[p * 4 + 1] = UInt8(clamping: g)
                px[p * 4 + 2] = UInt8(clamping: b)
                px[p * 4 + 3] = 255
            }
        }
        push(.fill(before))
        return true
    }

    // MARK: Fırça değişiklikleri

    func canvasViewDrawingDidChange(_ cv: PKCanvasView) {
        guard !ignoreChange else { return }
        push(.stroke(lastDrawing))
        lastDrawing = cv.drawing
        if glitter, mode != .eraser, let s = cv.drawing.strokes.last {
            let path = s.path
            if path.count > 0 {
                let pt = path[path.count - 1].location.applying(s.transform)
                sparkle(at: pt, count: 40)
            }
        }
        onChange?()
    }

    private func push(_ a: Action) {
        history.append(a)
        if history.count > 15 { history.removeFirst() }
    }

    func undo() {
        guard let a = history.popLast() else { return }
        switch a {
        case .fill(let p):
            pixels = p
            fillView.image = image(from: pixels)
        case .stroke(let d):
            ignoreChange = true
            canvas.drawing = d
            ignoreChange = false
            lastDrawing = d
        }
        Feedback.shared.tap()
        onChange?()
    }

    func clear() {
        guard w > 0 else { return }
        pixels = [UInt8](repeating: 255, count: w * h * 4)
        fillView.image = image(from: pixels)
        ignoreChange = true
        canvas.drawing = PKDrawing()
        ignoreChange = false
        lastDrawing = PKDrawing()
        history = []
        onChange?()
    }

    /// Boyanmış resmin tamamı (Fotoğraflar'a kaydetmek için).
    func snapshot() -> UIImage? {
        guard w > 0 else { return nil }
        let rect = CGRect(x: 0, y: 0, width: w, height: h)
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        let strokes = canvas.drawing.image(from: rect, scale: 1)
        return UIGraphicsImageRenderer(size: rect.size, format: f).image { _ in
            UIColor.white.setFill()
            UIRectFill(rect)
            fillView.image?.draw(in: rect)
            strokes.draw(in: rect)
            lineView.image?.draw(in: rect)
        }
    }

    // MARK: Pırıltı

    private static let sparkleImage: CGImage? = {
        let cfg = UIImage.SymbolConfiguration(pointSize: 26, weight: .bold)
        guard let s = UIImage(systemName: "sparkle", withConfiguration: cfg)?
            .withTintColor(.white, renderingMode: .alwaysOriginal) else { return nil }
        return UIGraphicsImageRenderer(size: s.size).image { _ in s.draw(at: .zero) }.cgImage
    }()

    private func sparkle(at pointInArt: CGPoint, count: Int) {
        let p = art.convert(pointInArt, to: self)
        let e = CAEmitterLayer()
        e.emitterPosition = p
        e.emitterShape = .point
        let c = CAEmitterCell()
        c.contents = Self.sparkleImage
        c.birthRate = Float(count) * 6
        c.lifetime = 1.1
        c.velocity = 150
        c.velocityRange = 90
        c.emissionRange = .pi * 2
        c.yAcceleration = 160
        c.scale = 0.55
        c.scaleRange = 0.35
        c.alphaSpeed = -0.9
        c.spin = 2
        c.spinRange = 5
        let tint = glitter ? color : color.withAlphaComponent(1)
        c.color = tint.cgColor
        e.emitterCells = [c]
        layer.addSublayer(e)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { e.birthRate = 0 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { e.removeFromSuperlayer() }
    }
}
