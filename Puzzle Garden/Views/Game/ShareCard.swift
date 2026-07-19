import SwiftUI

// MARK: - Share links

enum AppLinks {
    /// App Store download link, appended to every share.
    /// Numeric Apple ID from App Store Connect (App Information → "Apple ID").
    static let appStore = URL(string: "https://apps.apple.com/app/id6782384068")!
}

// MARK: - Share card view

struct ShareCardView: View {
    let puzzle: Puzzle
    let elapsedSeconds: Int
    /// Only the daily board shows its colored grid — that's the shared board
    /// everyone competes on. Free Play cards keep just the time.
    var isDaily: Bool = false

    // Colored-square emojis indexed by region ID (up to 7 regions).
    private let regionEmojis = ["🟫", "🟩", "🟦", "🟧", "🟨", "🟥", "🟪"]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if isDaily { grid }
            footer
        }
        .padding(20)
        .background(Color(red: 0.97, green: 0.95, blue: 0.90))
        .cornerRadius(18)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("🌿")
                .font(.system(size: 28))
            VStack(alignment: .leading, spacing: 2) {
                Text("Puzzle Garden")
                    .font(.system(.headline, design: .rounded).bold())
                    .foregroundStyle(Color(red: 0.20, green: 0.38, blue: 0.22))
                Text("\(puzzle.difficulty.label) · \(timeString)")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
            }
            Spacer()
        }
    }

    private var grid: some View {
        let emojiSize: CGFloat = puzzle.size <= 5 ? 32 : puzzle.size == 6 ? 28 : 24
        return VStack(spacing: 2) {
            ForEach(0..<puzzle.size, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(0..<puzzle.size, id: \.self) { col in
                        // Blank grid — region colors only, never the solution.
                        let regionID = puzzle.regions[row][col]
                        Text(regionEmojis[regionID % regionEmojis.count])
                            .font(.system(size: emojiSize))
                    }
                }
            }
        }
    }

    private var footer: some View {
        Text(isDaily ? "Daily Puzzle: \(dateString)" : "Puzzle Garden")
            .font(.system(.caption, design: .rounded))
            .foregroundStyle(Color(red: 0.55, green: 0.45, blue: 0.35))
            .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var dateString: String {
        let fmt = DateFormatter()
        fmt.dateStyle = .medium
        return fmt.string(from: Date())
    }

    private var timeString: String {
        let m = elapsedSeconds / 60
        let s = elapsedSeconds % 60
        return String(format: "%d:%02d", m, s)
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
        ShareCardView(puzzle: puzzle, elapsedSeconds: 154, isDaily: false)
    }
    .padding()
    .background(Color.gray.opacity(0.2))
}
