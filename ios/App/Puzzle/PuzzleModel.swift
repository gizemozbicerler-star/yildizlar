import SwiftUI

/// Yapboz durumu. Konumlar oyun alanına göre 0…1 arası tutulur; ekran dönünce parçalar yerinde kalır.
@MainActor
final class PuzzleModel: ObservableObject {
    struct Piece: Identifiable {
        let id: Int
        let row: Int, col: Int
        let top: Int, right: Int, bottom: Int, left: Int
        var pos: CGPoint            // merkez, oyun alanına oranla
        var placed = false
        var z: Double = 0
    }

    struct Layout: Equatable {
        var area: CGSize = .zero
        var board: CGRect = .zero
        var tray: CGRect = .zero
        var cell: CGSize = .zero
        var margin: CGFloat = 0
        var pieceSize: CGSize { CGSize(width: cell.width + 2 * margin, height: cell.height + 2 * margin) }
    }

    static let levels: [(cols: Int, rows: Int)] = [(3, 2), (4, 3), (6, 4)]

    @Published var pieces: [Piece] = []
    @Published var images: [Int: UIImage] = [:]
    @Published var layout = Layout()
    @Published var level = 0
    @Published var finished = false

    private(set) var image: UIImage?
    private var zTop: Double = 1
    private var needsScatter = false

    var cols: Int { Self.levels[level].cols }
    var rows: Int { Self.levels[level].rows }
    var left: Int { pieces.filter { !$0.placed }.count }

    func start(_ img: UIImage, level: Int, area: CGSize) {
        image = img
        self.level = level
        finished = false
        let C = Self.levels[level].cols, R = Self.levels[level].rows
        let h = (0..<R).map { _ in (0..<C).map { _ in Bool.random() ? 1 : -1 } }
        let v = (0..<R).map { _ in (0..<C).map { _ in Bool.random() ? 1 : -1 } }
        var list: [Piece] = []
        for r in 0..<R {
            for c in 0..<C {
                list.append(Piece(id: r * C + c, row: r, col: c,
                                  top: r > 0 ? h[r][c] : 0,
                                  right: c < C - 1 ? -v[r][c + 1] : 0,
                                  bottom: r < R - 1 ? -h[r + 1][c] : 0,
                                  left: c > 0 ? v[r][c] : 0,
                                  pos: .zero))
            }
        }
        pieces = list
        layout = Layout()
        needsScatter = true
        resize(area)
    }

    /// Alan değişince yerleşimi ve parça resimlerini yeniden hesaplar.
    func resize(_ area: CGSize, scatter: Bool = false) {
        guard let img = image, area.width > 50, area.height > 50 else { return }
        if !scatter, !needsScatter, layout.area == area { return }
        var L = Layout()
        L.area = area
        let landscape = area.width > area.height * 1.05
        let region: CGRect
        if landscape {
            region = CGRect(x: 0, y: 0, width: area.width * 0.62, height: area.height).insetBy(dx: 18, dy: 14)
            L.tray = CGRect(x: area.width * 0.62, y: 0, width: area.width * 0.38, height: area.height).insetBy(dx: 8, dy: 8)
        } else {
            region = CGRect(x: 0, y: 0, width: area.width, height: area.height * 0.58).insetBy(dx: 18, dy: 10)
            L.tray = CGRect(x: 0, y: area.height * 0.58, width: area.width, height: area.height * 0.42).insetBy(dx: 8, dy: 6)
        }
        let aspect = max(0.4, min(2.5, img.size.width / max(img.size.height, 1)))
        var bw = region.width, bh = bw / aspect
        if bh > region.height { bh = region.height; bw = bh * aspect }
        L.board = CGRect(x: region.midX - bw / 2, y: region.midY - bh / 2, width: bw, height: bh)
        L.cell = CGSize(width: bw / CGFloat(cols), height: bh / CGFloat(rows))
        L.margin = (0.32 * min(L.cell.width, L.cell.height)).rounded(.up)
        layout = L
        render()
        if scatter || needsScatter { needsScatter = false; shuffle() }
    }

    func shuffle() {
        let L = layout, ps = L.pieceSize
        let t = L.tray
        let minX = t.minX + min(ps.width / 2, t.width / 2) - 8
        let maxX = max(minX, t.maxX - ps.width / 2 + 8)
        let minY = t.minY + min(ps.height / 2, t.height / 2) - 8
        let maxY = max(minY, t.maxY - ps.height / 2 + 8)
        for i in pieces.indices {
            pieces[i].placed = false
            let p = CGPoint(x: .random(in: minX...maxX), y: .random(in: minY...maxY))
            pieces[i].pos = CGPoint(x: p.x / L.area.width, y: p.y / L.area.height)
            pieces[i].z = Double(i)
        }
        pieces.shuffle()
        zTop = Double(pieces.count)
        finished = false
    }

    func target(_ p: Piece) -> CGPoint {
        CGPoint(x: layout.board.minX + (CGFloat(p.col) + 0.5) * layout.cell.width,
                y: layout.board.minY + (CGFloat(p.row) + 0.5) * layout.cell.height)
    }

    func center(_ p: Piece) -> CGPoint {
        p.placed ? target(p) : CGPoint(x: p.pos.x * layout.area.width, y: p.pos.y * layout.area.height)
    }

    func raise(_ id: Int) {
        guard let i = pieces.firstIndex(where: { $0.id == id }) else { return }
        zTop += 1
        pieces[i].z = zTop
    }

    func move(_ id: Int, to point: CGPoint) {
        guard let i = pieces.firstIndex(where: { $0.id == id }) else { return }
        let a = layout.area
        let x = min(max(point.x, 10), a.width - 10), y = min(max(point.y, 10), a.height - 10)
        pieces[i].pos = CGPoint(x: x / a.width, y: y / a.height)
    }

    /// Bırakınca doğru yere yakınsa oturt. Oturduysa true.
    func drop(_ id: Int) -> Bool {
        guard let i = pieces.firstIndex(where: { $0.id == id }) else { return false }
        let c = center(pieces[i]), t = target(pieces[i])
        let tol = 0.32 * min(layout.cell.width, layout.cell.height)
        guard hypot(c.x - t.x, c.y - t.y) < tol else { return false }
        pieces[i].placed = true
        pieces[i].z = 0
        if left == 0 { finished = true }
        return true
    }

    private func render() {
        guard let img = image else { return }
        let L = layout
        let ps = L.pieceSize
        let f = UIGraphicsImageRendererFormat()
        f.scale = UIScreen.main.scale
        f.opaque = false
        var out: [Int: UIImage] = [:]
        for p in pieces {
            let shape = PieceShape(top: p.top, right: p.right, bottom: p.bottom, left: p.left, cell: L.cell, margin: L.margin)
            let path = shape.path(in: CGRect(origin: .zero, size: ps)).cgPath
            out[p.id] = UIGraphicsImageRenderer(size: ps, format: f).image { ctx in
                let g = ctx.cgContext
                g.saveGState()
                g.addPath(path)
                g.clip()
                UIColor.white.setFill()
                g.fill(CGRect(origin: .zero, size: ps))
                img.draw(in: CGRect(x: L.margin - CGFloat(p.col) * L.cell.width,
                                    y: L.margin - CGFloat(p.row) * L.cell.height,
                                    width: L.board.width, height: L.board.height))
                g.restoreGState()
                g.addPath(path)
                g.setStrokeColor(UIColor.white.withAlphaComponent(0.9).cgColor)
                g.setLineWidth(2.5)
                g.strokePath()
                g.addPath(path)
                g.setStrokeColor(UIColor.black.withAlphaComponent(0.18).cgColor)
                g.setLineWidth(0.8)
                g.strokePath()
            }
        }
        images = out
    }
}
