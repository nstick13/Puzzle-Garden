import SwiftUI

// MARK: - The paper kit (v3)
//
// Every screen is a sheet of cut card pinned to one sunlit wall. Use these pieces rather than
// plain fills, system buttons or emoji:
//   PaperWall()                      the background of every screen
//   .paperCard(.cream)               a card with cut edges, fibre and a real shadow
//   Button {} .buttonStyle(.paper()) a card you can press down
//   PaperTitle("…")                  big cut-out lettering
//   PaperFace(.marigold, .content)   a character's head
// Light always comes from the upper left, so shadows always fall down and to the right.

enum Paper {
    /// Reading text grows as far as the iOS setting goes. Titles, buttons and tags are big to begin
    /// with, so they stop here: beyond it words split in half and there's no room for what they name.
    static let largestLettering = DynamicTypeSize.accessibility2

    // Card colours
    static let cream      = Color(red: 0.992, green: 0.955, blue: 0.880)
    static let creamDeep  = Color(red: 0.953, green: 0.886, blue: 0.773)
    static let leaf       = Color(red: 0.404, green: 0.506, blue: 0.220)
    static let leafDeep   = Color(red: 0.271, green: 0.357, blue: 0.153)
    static let coral      = Color(red: 0.851, green: 0.376, blue: 0.278)
    static let marigold   = Color(red: 0.949, green: 0.651, blue: 0.196)
    static let sky        = Color(red: 0.443, green: 0.627, blue: 0.722)
    static let gold       = Color(red: 0.957, green: 0.761, blue: 0.259)
    static let wall       = Color(red: 0.965, green: 0.790, blue: 0.655)
    static let wallDeep   = Color(red: 0.945, green: 0.730, blue: 0.585)

    // Ink on cream. Both pass 4.5:1 on cream, creamDeep and the wall.
    static let ink        = Color(red: 0.235, green: 0.157, blue: 0.094)
    static let inkSoft    = Color(red: 0.400, green: 0.275, blue: 0.180)

    /// Rounded, heavy and scalable: headings are cut from card, so they are never thin.
    static func title(_ style: Font.TextStyle = .title) -> Font { .system(style, design: .rounded).weight(.heavy) }
    static func label(_ style: Font.TextStyle = .headline) -> Font { .system(style, design: .rounded).weight(.bold) }
    static func text(_ style: Font.TextStyle = .subheadline) -> Font { .system(style, design: .rounded).weight(.medium) }

    static let shade = Color(red: 0.25, green: 0.13, blue: 0.04)
}

// MARK: - Cut card

/// A rounded rectangle cut by hand: each corner and side is very slightly off.
struct CutCard: Shape {
    var corner: CGFloat = 18
    /// Different seeds give differently cut cards. Keep it fixed for a given card.
    var seed: Int = 1

    func path(in r: CGRect) -> Path {
        let wobble = min(2.2, min(r.width, r.height) * 0.02)
        func j(_ i: Int) -> CGFloat {
            var h = UInt64(truncatingIfNeeded: seed &* 131 &+ i) &* 0x9E3779B97F4A7C15
            h ^= h >> 29; h = h &* 0xBF58476D1CE4E5B9; h ^= h >> 32
            return (CGFloat(h % 1000) / 1000 - 0.5) * 2 * wobble
        }
        let c = min(corner, min(r.width, r.height) / 2)
        let tl = CGPoint(x: r.minX + abs(j(0)), y: r.minY + abs(j(1))), tr = CGPoint(x: r.maxX - abs(j(2)), y: r.minY + abs(j(3)))
        let br = CGPoint(x: r.maxX - abs(j(4)), y: r.maxY - abs(j(5))), bl = CGPoint(x: r.minX + abs(j(6)), y: r.maxY - abs(j(7)))
        var p = Path()
        p.move(to: CGPoint(x: tl.x + c, y: tl.y))
        p.addQuadCurve(to: CGPoint(x: tr.x - c, y: tr.y), control: CGPoint(x: r.midX, y: r.minY + abs(j(8))))
        p.addQuadCurve(to: CGPoint(x: tr.x, y: tr.y + c), control: tr)
        p.addQuadCurve(to: CGPoint(x: br.x, y: br.y - c), control: CGPoint(x: r.maxX - abs(j(9)), y: r.midY))
        p.addQuadCurve(to: CGPoint(x: br.x - c, y: br.y), control: br)
        p.addQuadCurve(to: CGPoint(x: bl.x + c, y: bl.y), control: CGPoint(x: r.midX, y: r.maxY - abs(j(10))))
        p.addQuadCurve(to: CGPoint(x: bl.x, y: bl.y - c), control: bl)
        p.addQuadCurve(to: CGPoint(x: tl.x, y: tl.y + c), control: CGPoint(x: r.minX + abs(j(11)), y: r.midY))
        p.addQuadCurve(to: CGPoint(x: tl.x + c, y: tl.y), control: tl)
        p.closeSubpath()
        return p
    }
}

/// Coloured card: fibre in the surface, a lit top edge, and a shadow that shows how far it
/// stands off the wall.
struct PaperSheet: View {
    var color: Color = Paper.cream
    var corner: CGFloat = 18
    var seed: Int = 1
    /// 0 lies flat, 1 is a normal card, 2 floats.
    var lift: CGFloat = 1

    var body: some View {
        let shape = CutCard(corner: corner, seed: seed)
        shape.fill(color)
            .overlay { PaperFibre().clipShape(shape) }
            .overlay {
                shape.stroke(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.05), Paper.shade.opacity(0.18)],
                                            startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2)
            }
            .compositingGroup()
            .shadow(color: Paper.shade.opacity(0.30), radius: 0.8, x: 0.8, y: 1.2)
            .shadow(color: Paper.shade.opacity(lift == 0 ? 0 : 0.24), radius: 5 * lift, x: 3.5 * lift, y: 5 * lift)
    }
}

/// Paper grain, laid over any flat colour.
struct PaperFibre: View {
    var body: some View {
        Rectangle()
            .fill(ImagePaint(image: Image("hill_paper"), scale: 0.5))
            .blendMode(.softLight)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Sits this view on a piece of cut card. Add your own padding first.
    func paperCard(_ color: Color = Paper.cream, corner: CGFloat = 18, seed: Int = 1, lift: CGFloat = 1) -> some View {
        background(PaperSheet(color: color, corner: corner, seed: seed, lift: lift))
    }
}

// MARK: - Buttons

/// A piece of card you can press flat against the wall.
struct PaperButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, quiet }
    var kind: Kind = .primary
    var wide = true
    var tight = false
    var seed = 3
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        return configuration.label
            .font(kind == .primary ? Paper.label(.title3) : Paper.label(.headline))
            .foregroundStyle(kind == .primary ? Paper.cream : Paper.ink)
            .multilineTextAlignment(.center)
            .dynamicTypeSize(...Paper.largestLettering)
            .padding(.horizontal, tight ? 12 : 18)
            .padding(.vertical, kind == .primary ? 15 : 11)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: 44)
            .paperCard(kind == .primary ? Paper.leafDeep : kind == .secondary ? Paper.cream : Paper.creamDeep,
                       corner: 16, seed: seed, lift: down || kind == .quiet ? 0.25 : 1)
            .offset(x: down ? 1.5 : 0, y: down ? 2.5 : 0)
            .opacity(isEnabled ? 1 : 0.55)
            .contentShape(Rectangle())
            .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.6), value: down)
    }
}

extension ButtonStyle where Self == PaperButtonStyle {
    static func paper(_ kind: PaperButtonStyle.Kind = .primary, wide: Bool = true, tight: Bool = false, seed: Int = 3) -> PaperButtonStyle {
        PaperButtonStyle(kind: kind, wide: wide, tight: tight, seed: seed)
    }
}

/// A round icon button cut from card (close, restart, …). Always give it an accessibility label.
struct PaperIcon: View {
    let systemName: String
    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 17, weight: .heavy))
            .foregroundStyle(Paper.ink)
            .frame(width: 44, height: 44)
            .background(PaperSheet(corner: 22, seed: 5, lift: 0.6))
            .contentShape(Rectangle())
    }
}

// MARK: - Lettering, faces, tags

/// Big lettering cut from card and stuck on.
struct PaperTitle: View {
    let text: String
    var style: Font.TextStyle = .largeTitle
    var color: Color = Paper.leafDeep
    var alignment: TextAlignment = .center
    init(_ text: String, style: Font.TextStyle = .largeTitle, color: Color = Paper.leafDeep, alignment: TextAlignment = .center) {
        self.text = text; self.style = style; self.color = color; self.alignment = alignment
    }
    var body: some View {
        Text(text)
            .font(Paper.title(style))
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .dynamicTypeSize(...Paper.largestLettering)
            .shadow(color: .white.opacity(0.5), radius: 0, x: -0.6, y: -0.8)
            .shadow(color: Paper.shade.opacity(0.35), radius: 1.5, x: 1.8, y: 2.4)
            .accessibilityLabel(text.replacingOccurrences(of: "\n", with: " "))
            .accessibilityAddTraits(.isHeader)
    }
}

/// A character's head on its own.
struct PaperFace: View {
    let species: HillSpecies
    var mood: HillMood = .content
    init(_ species: HillSpecies, _ mood: HillMood = .content) { self.species = species; self.mood = mood }
    var body: some View {
        Image(species.face(mood)).resizable().scaledToFit()
            .shadow(color: Paper.shade.opacity(0.32), radius: 2.5, x: 2, y: 3)
            .accessibilityHidden(true)
    }
}

/// A small label on its own scrap of card.
struct PaperTag: View {
    let text: String
    var systemImage: String?
    var color: Color = Paper.creamDeep
    var body: some View {
        HStack(spacing: 6) {
            if let systemImage { Image(systemName: systemImage) }
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(Paper.label(.subheadline))
        .dynamicTypeSize(...Paper.largestLettering)
        .foregroundStyle(Paper.ink)
        .padding(.horizontal, 14).padding(.vertical, 8)
        .paperCard(color, corner: 12, seed: text.count, lift: 0.4)
    }
}

// MARK: - The wall

/// The sunlit wall behind everything.
struct PaperWall: View {
    var leafShadow = true
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Paper.wall, Paper.wallDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
                PaperFibre()
                if leafShadow {
                    Image("hill_leaf_shadow").resizable().scaledToFill()
                        .frame(width: g.size.width * 1.05, height: g.size.height * 0.8, alignment: .topLeading)
                        .offset(x: -20, y: -20)
                        .blendMode(.multiply).opacity(0.22)
                }
            }
            .frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
            .clipped()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

#Preview {
    ZStack {
        PaperWall()
        VStack(spacing: 20) {
            PaperTitle("Puzzle Garden")
            HStack { PaperFace(.marigold); PaperFace(.pear, .lookLeft); PaperFace(.iris, .delighted) }.frame(height: 90)
            VStack(spacing: 12) {
                PaperTag(text: "New best time", systemImage: "trophy.fill", color: Paper.gold)
                Button("Play today's puzzle") {}.buttonStyle(.paper())
                Button("Share") {}.buttonStyle(.paper(.quiet))
            }
            .padding(20).paperCard()
        }
        .padding(28)
    }
}
