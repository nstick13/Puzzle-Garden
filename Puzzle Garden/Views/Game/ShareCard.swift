import SwiftUI

// MARK: - Share links

enum AppLinks {
    /// App Store download link, appended to every share.
    /// Numeric Apple ID from App Store Connect (App Information → "Apple ID").
    static let appStore = URL(string: "https://apps.apple.com/app/id6782384068")!
    static let privacy = URL(string: "https://nstick13.github.io/Puzzle-Garden/privacy.html")!
}

// MARK: - Share card view

/// A 4:5 picture for sharing. Everything here is still, and sized in fixed points, because it
/// is drawn once by `ImageRenderer` rather than shown on screen.
struct ShareCardView: View {
    let puzzle: Puzzle
    let elapsedSeconds: Int
    /// Only the daily shows its board, because that's the one everyone shares.
    /// Free Play cards keep just the time.
    var isDaily: Bool = false
    /// The flower the puzzle was played for.
    var species: HillSpecies = .marigold

    var body: some View {
        Group { if isDaily { daily } else { freePlay } }
            .foregroundStyle(Paper.ink)
            .padding(20)
            .frame(width: 360, height: 450)
            .background(PaperWall())
            .clipped()
            .environment(\.dynamicTypeSize, .large)
    }

    private var daily: some View {
        VStack(spacing: -6) {
            HStack(alignment: .bottom, spacing: 10) {
                character(scale: 0.4)
                VStack(alignment: .leading, spacing: 6) {
                    PaperTitle("Puzzle Garden", style: .title2)
                    Text("Daily Puzzle, \(dateString)").font(Paper.text(.footnote))
                    PaperTag(text: "\(puzzle.difficulty.label) in \(timeString)", systemImage: "clock.fill", color: Paper.cream)
                }
                .padding(.bottom, 20)
            }
            .zIndex(1)
            board
        }
    }

    private var freePlay: some View {
        VStack(spacing: -8) {
            character(scale: 0.68).zIndex(1)
            VStack(spacing: 8) {
                PaperTitle("Puzzle Garden", style: .title)
                Text("\(species.name) is thrilled.").font(Paper.text(.body)).foregroundStyle(Paper.inkSoft)
                PaperTag(text: "\(puzzle.difficulty.label) in \(timeString)", systemImage: "clock.fill")
            }
            .padding(18)
            .frame(maxWidth: .infinity)
            .paperCard(lift: 1.4)
        }
    }

    private func character(scale full: CGFloat) -> some View {
        // The tall ones shrink a little so nobody's head leaves the picture.
        let b = species.build
        let scale = full * min(1, 350 / (b.stem - b.tuck + b.head))
        return HillCharacter(species: species, mood: .delighted, t: 0, reduceMotion: true)
            .shadow(color: Paper.shade.opacity(0.28), radius: 6, x: 8, y: 6)
            .frame(width: 270, height: 370, alignment: .bottom)
            .scaleEffect(scale, anchor: .bottom)
            .frame(width: 270 * full, height: 370 * full, alignment: .bottom)
    }

    /// The empty board: colors only, never a flower or a mark, so it can't give the daily away.
    private var board: some View {
        let cell = 256 / CGFloat(puzzle.size)
        return VStack(spacing: 0) {
            ForEach(0..<puzzle.size, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<puzzle.size, id: \.self) { col in
                        CellView(state: .empty, regionID: puzzle.regions[row][col], isConflict: false, isCorrect: nil, size: cell)
                    }
                }
            }
        }
        .padding(8)
        .paperCard(corner: 18, seed: 2, lift: 1.4)
    }

    private var dateString: String {
        let fmt = DateFormatter()
        fmt.dateStyle = .medium
        return fmt.string(from: Date())
    }

    private var timeString: String {
        String(format: "%d:%02d", elapsedSeconds / 60, elapsedSeconds % 60)
    }
}

// MARK: - Render helper

extension ShareCardView {
    @MainActor
    func rendered() -> UIImage? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 3.0
        return renderer.uiImage
    }
}

// MARK: - Preview

#Preview {
    let regions: [[Int]] = [
        [0, 0, 1, 1, 1],
        [0, 0, 1, 2, 2],
        [0, 3, 3, 2, 2],
        [4, 3, 3, 3, 2],
        [4, 4, 4, 4, 4],
    ]
    let empty = Array(repeating: Array(repeating: 0, count: 5), count: 5)
    var solution = empty
    _ = QueensSolver.solve(&solution, regions)
    let puzzle = Puzzle(grid: empty, regions: regions, solution: solution, difficulty: .five)
    return VStack(spacing: 16) {
        ShareCardView(puzzle: puzzle, elapsedSeconds: 154, isDaily: true)
        ShareCardView(puzzle: puzzle, elapsedSeconds: 154, isDaily: false, species: .pear)
    }
    .padding()
    .background(Color.gray.opacity(0.2))
}

/// The system share sheet.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
