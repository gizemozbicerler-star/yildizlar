import SwiftUI

/// Ekranın üstünden yağan yıldızlar ve konfeti.
struct StarRain: View {
    struct Drop: Identifiable {
        let id = UUID()
        let x: CGFloat
        let delay: Double
        let size: CGFloat
        let symbol: String
        let spin: Double
    }

    @State private var fall = false
    private let drops: [Drop] = (0..<38).map { i in
        Drop(x: .random(in: 0...1),
             delay: .random(in: 0...0.9),
             size: .random(in: 22...44),
             symbol: ["⭐", "✨", "🌟", "💖", "🎉"][i % 5],
             spin: .random(in: -260...260))
    }

    var body: some View {
        GeometryReader { g in
            ZStack {
                ForEach(drops) { d in
                    Text(d.symbol)
                        .font(.system(size: d.size))
                        .rotationEffect(.degrees(fall ? d.spin : 0))
                        .position(x: d.x * g.size.width,
                                  y: fall ? g.size.height + 60 : -60)
                        .animation(.easeIn(duration: 2.1).delay(d.delay), value: fall)
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear { fall = true }
    }
}

/// Ortada büyüyen kutlama kartı.
struct CelebrateCard: View {
    let title: String
    let subtitle: String
    let theme: KidTheme
    @State private var pop = false

    var body: some View {
        VStack(spacing: 10) {
            Text("⭐").font(.system(size: 90))
                .scaleEffect(pop ? 1 : 0.2)
                .rotationEffect(.degrees(pop ? 0 : -90))
            Text(title).font(.system(size: 32, weight: .heavy, design: .rounded))
                .foregroundStyle(theme.main)
            Text(subtitle).font(.system(size: 20, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .padding(34)
        .background(.white, in: RoundedRectangle(cornerRadius: 34))
        .shadow(color: .black.opacity(0.15), radius: 20, y: 8)
        .scaleEffect(pop ? 1 : 0.6)
        .opacity(pop ? 1 : 0)
        .onAppear { withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { pop = true } }
    }
}

/// Büyük, yuvarlak, çocuk dostu buton.
struct BigButton: View {
    let title: String
    let theme: KidTheme
    var filled = true
    let action: () -> Void

    var body: some View {
        Button(action: { Feedback.shared.tap(); action() }) {
            Text(title)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .padding(.horizontal, 20).padding(.vertical, 12)
                .foregroundStyle(filled ? .white : theme.main)
                .background(filled ? theme.main : .white, in: Capsule())
                .overlay(Capsule().stroke(theme.main, lineWidth: filled ? 0 : 3))
        }
        .buttonStyle(.plain)
    }
}

/// Üstteki resim seçme şeridi.
struct PagePicker: View {
    let pages: [Page]
    @Binding var index: Int
    let theme: KidTheme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Array(pages.enumerated()), id: \.element.id) { i, p in
                    Button {
                        Feedback.shared.tap()
                        index = i
                        Feedback.shared.say(p.name)
                    } label: {
                        Image(uiImage: p.image)
                            .resizable().scaledToFit()
                            .frame(width: 74, height: 74)
                            .background(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16)
                                .stroke(i == index ? theme.main : .black.opacity(0.1), lineWidth: i == index ? 4 : 1))
                            .scaleEffect(i == index ? 1.06 : 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(p.name)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 6)
        }
    }
}
