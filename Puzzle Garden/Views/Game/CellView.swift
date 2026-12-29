import SwiftUI

/// Paper card colours, one per region ID. Ten distinct hues so no plot ever reuses a
/// colour up through 10×10 (largest planned grid); only wraps beyond that. Mid-toned on
/// purpose: every character has to stand out on every one of them.
let regionColors: [Color] = [
    Color(red: 0.690, green: 0.800, blue: 0.545),  // leaf
    Color(red: 0.965, green: 0.820, blue: 0.500),  // wheat
    Color(red: 0.780, green: 0.660, blue: 0.870),  // lavender
    Color(red: 0.945, green: 0.640, blue: 0.550),  // coral
    Color(red: 0.590, green: 0.785, blue: 0.870),  // sky
    Color(red: 0.860, green: 0.870, blue: 0.440),  // lime
    Color(red: 0.745, green: 0.600, blue: 0.500),  // bark
    Color(red: 0.470, green: 0.700, blue: 0.640),  // pond
    Color(red: 0.570, green: 0.620, blue: 0.880),  // periwinkle
    Color(red: 0.965, green: 0.730, blue: 0.800),  // blush
]

let regionColorNames = ["leaf green", "wheat", "lavender", "coral", "sky", "lime", "bark", "pond green", "periwinkle", "blush"]

/// The player's "winning plant" — what gets placed on solution cells. Defaults to
/// the classic leaf; any Herbarium-discovered species can be chosen instead.
/// Stored in `@AppStorage("winningMarker")` as "emoji:🌿" or "asset:<speciesBase>".
enum PuzzleMarker: Equatable {
    case emoji(String)
    case art(String)   // painted species base; renders "<base>_complete"

    static let defaultRaw = "emoji:🌿"

    static func parse(_ raw: String) -> PuzzleMarker {
        if raw.hasPrefix("asset:") { return .art(String(raw.dropFirst(6))) }
        if raw.hasPrefix("emoji:") { return .emoji(String(raw.dropFirst(6))) }
        return .emoji("🌿")
    }

    var rawValue: String {
        switch self {
        case .emoji(let e): return "emoji:\(e)"
        case .art(let a):   return "asset:\(a)"
        }
    }
}

struct CellView: View {
    let state: CellState
    let regionID: Int
    let isConflict: Bool
    let isCorrect: Bool?   // nil = not a flower; true/false = matches solution or not
    let size: CGFloat
    var popAnimation: Bool = false
    /// The one flower this puzzle is played for.
    var species: HillSpecies = .marigold
    /// Everyone on the board laughs once it's solved. Until then they give nothing away.
    var smiling = false

    @State private var scale: CGFloat = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // A small gap lets the cream board show between tiles. Proportional, so it stays
    // even across grid sizes.
    private var inset: CGFloat { size * 0.035 }

    var body: some View {
        ZStack {
            tile
            switch state {
            case .empty:
                EmptyView()
            case .marked:
                cross.foregroundStyle(Paper.ink.opacity(0.62))
            case .flower:
                if isCorrect == false {
                    cross.foregroundStyle(Color(red: 0.80, green: 0.10, blue: 0.08))
                } else {
                    PaperFace(species, smiling ? .delighted : .content)
                        .padding(size * 0.08)
                        .scaleEffect(scale, anchor: .bottom)
                        .animation(reduceMotion || !smiling ? nil
                                   : .easeInOut(duration: 0.18).repeatCount(6, autoreverses: true), value: smiling)
                        .rotationEffect(.degrees(smiling && !reduceMotion ? 4 : 0))
                }
            }
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())   // keep the full cell tappable despite the gap
        .onChange(of: popAnimation) { _, shouldPop in
            guard shouldPop, !reduceMotion else { return }
            scale = 1.35
            withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) {
                scale = 1.0
            }
        }
    }

    private var tile: some View {
        let shape = CutCard(corner: size * 0.14, seed: regionID * 7 + 1)
        return shape
            .fill(regionColors[regionID % regionColors.count])
            .overlay { PaperFibre().clipShape(shape) }
            .overlay { if isConflict { shape.fill(Color.red.opacity(0.30)) } }
            .overlay { shape.stroke(LinearGradient(colors: [.white.opacity(0.5), .clear, Paper.shade.opacity(0.2)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1) }
            .compositingGroup()
            .shadow(color: Paper.shade.opacity(0.28), radius: 1, x: 0.8, y: 1.4)
            .padding(inset)
    }

    private var cross: some View {
        Image(systemName: "xmark").font(.system(size: size * 0.36, weight: .bold))
    }
}

#Preview {
    HStack(spacing: 0) {
        CellView(state: .empty,  regionID: 0, isConflict: false, isCorrect: nil,   size: 60)
        CellView(state: .marked, regionID: 1, isConflict: false, isCorrect: nil,   size: 60)
        CellView(state: .flower, regionID: 2, isConflict: false, isCorrect: true,  size: 60)
        CellView(state: .flower, regionID: 3, isConflict: false, isCorrect: false, size: 60)
    }
}
