import SwiftUI

struct PuzzleScreen: View {
    let pages: [Page]
    let theme: KidTheme
    let close: (Bool) -> Void

    @StateObject private var model = PuzzleModel()
    @State private var index = 0
    @State private var level = 0
    @State private var hint = true
    @State private var earned = false
    @State private var celebrate = false
    @State private var dragging: Int?
    @State private var grab: CGSize = .zero     // parmak ile parça merkezi arasındaki fark
    @Environment(\.horizontalSizeClass) private var hsize

    var body: some View {
        ZStack {
            theme.back.ignoresSafeArea()
            VStack(spacing: 8) {
                header
                if pages.count > 1 { PagePicker(pages: pages, index: $index, theme: theme) }
                controls
                GeometryReader { g in
                    board(g.size)
                        .onAppear { model.start(pages[index].image, level: level, area: g.size) }
                        .onChange(of: g.size) { _, s in model.resize(s) }
                        .onChange(of: index) { _, i in model.start(pages[i].image, level: level, area: g.size) }
                        .onChange(of: level) { _, l in model.start(pages[index].image, level: l, area: g.size) }
                }
            }
            if celebrate {
                StarRain().ignoresSafeArea()
                CelebrateCard(title: "Yaşasın!", subtitle: earned ? "Yapbozu tamamladın! +1 yıldız" : "Yapbozu tamamladın!", theme: theme)
                    .onTapGesture { withAnimation { celebrate = false } }
            }
        }
        .onChange(of: model.finished) { _, f in
            guard f else { return }
            earned = true
            Feedback.shared.fanfare()
            Feedback.shared.say("Yaşasın! Yapbozu tamamladın!")
            withAnimation { celebrate = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) { withAnimation { celebrate = false } }
        }
        .onAppear { Feedback.shared.say("Parçaları doğru yere sürükle!") }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button { close(earned) } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 22, weight: .bold))
                    .frame(width: 52, height: 52)
                    .background(.white, in: Circle())
                    .foregroundStyle(theme.main)
            }
            .accessibilityLabel("Geri")
            if hsize != .compact || !earned {
                Text("Yapboz")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.main)
            }
            Spacer()
            if model.pieces.count > 0 && !model.finished {
                Text("\(model.left) parça kaldı")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.main)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.white, in: Capsule())
            }
            if earned { BigButton(title: "⭐ Bitti!", theme: theme) { close(true) } }
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
    }

    private var controls: some View {
        HStack(spacing: 8) {
            ForEach(PuzzleModel.levels.indices, id: \.self) { i in
                let n = PuzzleModel.levels[i].cols * PuzzleModel.levels[i].rows
                Button {
                    Feedback.shared.tap()
                    level = i
                } label: {
                    Text("\(n) parça")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .foregroundStyle(level == i ? .white : theme.main)
                        .background(level == i ? theme.main : .white, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            Spacer()
            Button { Feedback.shared.tap(); hint.toggle() } label: {
                Image(systemName: hint ? "eye.fill" : "eye.slash")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 44, height: 44)
                    .background(.white, in: Circle())
                    .foregroundStyle(theme.main)
            }
            .accessibilityLabel("İpucu")
            Button {
                Feedback.shared.tap()
                withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) { model.shuffle() }
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 44, height: 44)
                    .background(.white, in: Circle())
                    .foregroundStyle(theme.main)
            }
            .accessibilityLabel("Karıştır")
        }
        .padding(.horizontal, 14)
    }

    private func board(_ size: CGSize) -> some View {
        let L = model.layout
        let ps = L.pieceSize
        return ZStack(alignment: .topLeading) {
            // Tahta: beyaz zemin, soluk ipucu resmi, bitince resmin tamamı.
            ZStack {
                Color.white
                if let img = model.image {
                    Image(uiImage: img).resizable()
                        .opacity(model.finished ? 1 : (hint ? 0.2 : 0))
                }
            }
            .frame(width: L.board.width, height: L.board.height)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.main.opacity(0.35), style: StrokeStyle(lineWidth: 3, dash: [8, 6])))
            .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
            .position(x: L.board.midX, y: L.board.midY)

            if !model.finished {
                ForEach(model.pieces) { p in
                    if let img = model.images[p.id] {
                        let lifted = dragging == p.id
                        Image(uiImage: img)
                            .resizable()
                            .frame(width: ps.width, height: ps.height)
                            .contentShape(PieceShape(top: p.top, right: p.right, bottom: p.bottom, left: p.left,
                                                     cell: L.cell, margin: L.margin))
                            .scaleEffect(lifted ? 1.08 : 1)
                            .shadow(color: .black.opacity(p.placed ? 0 : (lifted ? 0.35 : 0.2)),
                                    radius: lifted ? 12 : 4, y: lifted ? 8 : 2)
                            .position(model.center(p))
                            .zIndex(p.placed ? 0 : 1 + p.z)
                            .allowsHitTesting(!p.placed)
                            .gesture(drag(p))
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .coordinateSpace(name: "area")
    }

    private func drag(_ p: PuzzleModel.Piece) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("area"))
            .onChanged { v in
                if dragging != p.id {
                    dragging = p.id
                    let c = model.center(p)
                    grab = CGSize(width: c.x - v.startLocation.x, height: c.y - v.startLocation.y)
                    model.raise(p.id)
                    Feedback.shared.tap()
                }
                model.move(p.id, to: CGPoint(x: v.location.x + grab.width, y: v.location.y + grab.height))
            }
            .onEnded { _ in
                dragging = nil
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    if model.drop(p.id) { Feedback.shared.good() }
                }
            }
    }
}
