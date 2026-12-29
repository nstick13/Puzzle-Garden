import SwiftUI

/// A round piece of card with a scalloped edge: many small bumps make a rosette, a few big
/// ones make a flower.
struct Scallop: Shape {
    var petals: Int
    /// How far the notches cut in, as a share of the radius.
    var depth: CGFloat

    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.midY), outer = min(r.width, r.height) / 2, inner = outer * (1 - depth)
        let step = 2 * CGFloat.pi / CGFloat(petals)
        func at(_ radius: CGFloat, _ a: CGFloat) -> CGPoint { CGPoint(x: c.x + cos(a) * radius, y: c.y + sin(a) * radius) }
        // A curve only reaches three quarters of the way to its handles.
        let reach = (outer - inner / 4) / 0.75
        var p = Path()
        p.move(to: at(inner, -.pi / 2))
        for i in 0..<petals {
            let a = -CGFloat.pi / 2 + CGFloat(i) * step
            p.addCurve(to: at(inner, a + step), control1: at(reach, a + step * 0.14), control2: at(reach, a + step * 0.86))
        }
        p.closeSubpath()
        return p
    }
}

/// Any shape cut from coloured card.
struct CutPiece<S: Shape>: View {
    let shape: S
    let color: Color
    var lift: CGFloat = 1

    var body: some View {
        shape.fill(color)
            .overlay { PaperFibre().clipShape(shape) }
            .overlay {
                shape.stroke(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.05), Paper.shade.opacity(0.22)],
                                            startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            }
            .compositingGroup()
            .shadow(color: Paper.shade.opacity(0.32), radius: 1.2 * lift, x: 1 * lift, y: 1.6 * lift)
    }
}

/// The medal for a best time: a cut-paper rosette with two tails. An empty place without one.
struct PaperRosette: View {
    let medal: TimeMedal?

    var body: some View {
        ZStack {
            if let medal {
                HStack(spacing: 1) {
                    CutPiece(shape: RibbonTail(), color: Paper.coral, lift: 0.6).rotationEffect(.degrees(14), anchor: .top)
                    CutPiece(shape: RibbonTail(), color: Paper.coral, lift: 0.6).rotationEffect(.degrees(-14), anchor: .top)
                }
                .frame(width: 21, height: 25)
                .offset(y: 15)
                CutPiece(shape: Scallop(petals: 12, depth: 0.16), color: medal.card).frame(width: 36, height: 36).offset(y: -5)
                CutPiece(shape: Circle(), color: Paper.cream, lift: 0.5).frame(width: 21, height: 21).offset(y: -5)
                CutPiece(shape: Scallop(petals: 5, depth: 0.45), color: medal.card, lift: 0.4).frame(width: 13, height: 13).offset(y: -5)
            } else {
                Circle().fill(Paper.creamDeep)
                    .overlay(Circle().stroke(Paper.shade.opacity(0.14), lineWidth: 1))
                    .frame(width: 30, height: 30)
            }
        }
        .frame(width: 44, height: 52)
        .accessibilityHidden(true)
    }
}

private struct RibbonTail: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.addLines([CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY),
                        CGPoint(x: r.midX, y: r.maxY - r.width * 0.45), CGPoint(x: r.minX, y: r.maxY)])
            p.closeSubpath()
        }
    }
}

private extension TimeMedal {
    var card: Color {
        switch self {
        case .gold:   return Paper.gold
        case .silver: return Color(red: 0.745, green: 0.765, blue: 0.780)
        case .bronze: return Color(red: 0.792, green: 0.533, blue: 0.337)
        }
    }
}

/// A solve time, for reading and for hearing.
struct SolveTime {
    let seconds: Int
    init(_ time: TimeInterval) { seconds = Int(time) }
    var text: String { String(format: "%d:%02d", seconds / 60, seconds % 60) }
    var spoken: String { Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide)) }
}

#Preview {
    HStack { PaperRosette(medal: .gold); PaperRosette(medal: .silver); PaperRosette(medal: .bronze); PaperRosette(medal: nil) }
        .padding(30).paperCard()
}
