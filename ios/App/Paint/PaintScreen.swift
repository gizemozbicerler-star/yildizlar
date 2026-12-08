import Photos
import SwiftUI

/// SwiftUI ile UIKit tuvali arasında komut taşıyan küçük denetleyici.
@MainActor
final class PaintController: ObservableObject {
    weak var view: PaintCanvasView?
    @Published var canUndo = false

    func undo() { view?.undo() }
    func clear() { view?.clear() }
    func snapshot() -> UIImage? { view?.snapshot() }
}

struct PaintCanvas: UIViewRepresentable {
    let page: Page
    let mode: PaintCanvasView.Mode
    let color: UIColor
    let glitter: Bool
    let size: CGFloat
    let controller: PaintController

    func makeUIView(context: Context) -> PaintCanvasView {
        let v = PaintCanvasView()
        controller.view = v
        v.onChange = { [weak v, controller] in
            DispatchQueue.main.async { controller.canUndo = v?.canUndo ?? false }
        }
        return v
    }

    func updateUIView(_ v: PaintCanvasView, context: Context) {
        v.load(page)
        v.glitter = glitter
        if v.color != color { v.color = color }
        if v.mode != mode { v.mode = mode }
        if v.sizeFactor != size { v.sizeFactor = size }
    }
}

struct PaintScreen: View {
    let pages: [Page]
    let theme: KidTheme
    let close: (Bool) -> Void

    struct Swatch: Identifiable {
        let id: String
        let color: UIColor
        let glitter: Bool
        let name: String
        init(_ hex: UInt32, _ name: String, glitter: Bool = false) {
            id = String(hex, radix: 16) + (glitter ? "g" : "")
            color = UIColor(red: CGFloat((hex >> 16) & 255) / 255,
                            green: CGFloat((hex >> 8) & 255) / 255,
                            blue: CGFloat(hex & 255) / 255, alpha: 1)
            self.glitter = glitter
            self.name = name
        }
    }

    static let swatches: [Swatch] = [
        Swatch(0xFF5FA2, "Pembe"), Swatch(0xFF9CC5, "Açık pembe"), Swatch(0xFF6B6B, "Kırmızı"),
        Swatch(0xFF8A3D, "Turuncu"), Swatch(0xFFD23F, "Sarı"), Swatch(0x3FD18B, "Yeşil"),
        Swatch(0x9BE564, "Açık yeşil"), Swatch(0x3FA9FF, "Mavi"), Swatch(0x8FDCFF, "Açık mavi"),
        Swatch(0xC9A7FF, "Lila"), Swatch(0x5B4BB7, "Mor"), Swatch(0xFFC98F, "Ten rengi"),
        Swatch(0x8B5A2B, "Kahverengi"), Swatch(0x9AA0A6, "Gri"), Swatch(0x2A2333, "Siyah"),
        Swatch(0xFFFFFF, "Beyaz"),
        Swatch(0xE8B22E, "Altın sim", glitter: true), Swatch(0xB9C2CC, "Gümüş sim", glitter: true),
        Swatch(0xFF6FAE, "Pembe sim", glitter: true), Swatch(0x79D2F2, "Buz mavisi sim", glitter: true),
    ]

    @StateObject private var controller = PaintController()
    @State private var index = 0
    @State private var swatch = PaintScreen.swatches[0]
    @State private var mode: PaintCanvasView.Mode = .fill
    @State private var size: CGFloat = 1
    @State private var celebrate = false
    @State private var savedNote: String?
    @Environment(\.horizontalSizeClass) private var hsize

    var body: some View {
        ZStack {
            theme.back.ignoresSafeArea()
            VStack(spacing: 10) {
                header
                if pages.count > 1 { PagePicker(pages: pages, index: $index, theme: theme) }
                PaintCanvas(page: pages[min(index, pages.count - 1)], mode: mode, color: swatch.color,
                            glitter: swatch.glitter, size: size, controller: controller)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                tools
                palette
            }
            .padding(.bottom, 8)

            if let n = savedNote {
                Text(n)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(.white, in: Capsule())
                    .shadow(radius: 6)
                    .transition(.scale.combined(with: .opacity))
            }
            if celebrate {
                StarRain().ignoresSafeArea()
                CelebrateCard(title: "Çok güzel boyadın!", subtitle: "+1 yıldız", theme: theme)
            }
        }
        .onAppear { Feedback.shared.say("Bir resim seç ve boyamaya başla!") }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button { close(false) } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 22, weight: .bold))
                    .frame(width: 52, height: 52)
                    .background(.white, in: Circle())
                    .foregroundStyle(theme.main)
            }
            .accessibilityLabel("Geri")
            if hsize != .compact {
                Text("Boyama")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.main)
            }
            Spacer()
            iconButton("arrow.uturn.backward", "Geri al", enabled: controller.canUndo) { controller.undo() }
            iconButton("trash", "Baştan") { controller.clear() }
            iconButton("square.and.arrow.down", "Fotoğraflara kaydet") { save() }
            BigButton(title: "⭐ Bitti!", theme: theme) { done() }
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
    }

    private func iconButton(_ sym: String, _ label: String, enabled: Bool = true, _ act: @escaping () -> Void) -> some View {
        Button { Feedback.shared.tap(); act() } label: {
            Image(systemName: sym)
                .font(.system(size: 20, weight: .bold))
                .frame(width: 50, height: 50)
                .background(.white, in: Circle())
                .foregroundStyle(theme.main.opacity(enabled ? 1 : 0.3))
        }
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private var tools: some View {
        ScrollView(.horizontal, showsIndicators: false) { toolRow }
    }

    private var toolRow: some View {
        HStack(spacing: 8) {
            toolButton(.fill, "🪣", "Doldur")
            toolButton(.crayon, "🖍️", "Pastel")
            toolButton(.marker, "🖊️", "Keçeli")
            toolButton(.pencil, "✏️", "Kalem")
            toolButton(.eraser, "🧽", "Silgi")
            if mode != .fill {
                Divider().frame(height: 36)
                ForEach([CGFloat(0.6), 1.0, 1.7], id: \.self) { s in
                    Button { Feedback.shared.tap(); size = s } label: {
                        Circle().fill(mode == .eraser ? Color.gray : Color(swatch.color))
                            .frame(width: 10 + 14 * s, height: 10 + 14 * s)
                            .frame(width: 46, height: 46)
                            .background(size == s ? theme.soft : .white, in: Circle())
                    }
                    .accessibilityLabel(s < 1 ? "İnce" : s > 1 ? "Kalın" : "Orta")
                }
            }
        }
        .padding(.horizontal, 12)
    }

    private func toolButton(_ m: PaintCanvasView.Mode, _ emoji: String, _ name: String) -> some View {
        Button {
            Feedback.shared.tap()
            mode = m
            Feedback.shared.say(name)
        } label: {
            VStack(spacing: 0) {
                Text(emoji).font(.system(size: 28))
                Text(name).font(.system(size: 12, weight: .bold, design: .rounded))
            }
            .frame(width: 66, height: 60)
            .background(mode == m ? theme.soft : .white, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(mode == m ? theme.main : .clear, lineWidth: 3))
            .foregroundStyle(theme.main)
        }
        .buttonStyle(.plain)
    }

    private var palette: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Self.swatches) { s in
                    Button {
                        Feedback.shared.pop(Double.random(in: 600...900))
                        swatch = s
                        if mode == .eraser { mode = .crayon }
                        if s.glitter { Feedback.shared.say(s.name) }
                    } label: {
                        ZStack {
                            Circle().fill(Color(s.color))
                            if s.glitter {
                                Circle().fill(LinearGradient(colors: [.white.opacity(0.85), .clear, .white.opacity(0.6)],
                                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                                Text("✨").font(.system(size: 20))
                            }
                        }
                        .frame(width: 50, height: 50)
                        .overlay(Circle().stroke(Color.black.opacity(0.12), lineWidth: 1))
                        .overlay(Circle().stroke(theme.main, lineWidth: swatch.id == s.id ? 5 : 0).padding(-6))
                        .scaleEffect(swatch.id == s.id ? 1.12 : 1)
                        .padding(6)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(s.name)
                }
            }
            .padding(.horizontal, 14)
        }
        .background(.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 26))
        .padding(.horizontal, 10)
    }

    private func save() {
        guard let img = controller.snapshot() else { return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else { return }
            UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
            DispatchQueue.main.async {
                withAnimation { savedNote = "📸 Fotoğraflar'a kaydedildi" }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { withAnimation { savedNote = nil } }
            }
        }
    }

    private func done() {
        Feedback.shared.fanfare()
        Feedback.shared.say("Harika! Ne güzel renkler!")
        celebrate = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { close(true) }
    }
}
