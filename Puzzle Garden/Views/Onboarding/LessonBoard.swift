import SwiftUI

/// The one small board every lesson uses. It is a real puzzle with a single solution, and each
/// step below leaves exactly one square for the next flower. Check it by hand before changing it.
///
///     A A B B      . 1 . .
///     C A A B      . . . 2
///     C C D B      4 . . .
///     C D D D      . . 3 .
enum Lesson {
    nonisolated struct Cell: Hashable { let row: Int, col: Int }

    static let size = 4
    /// Region IDs pick the tile colors, so these are leaf, lavender, sky and wheat.
    static let regions = [
        [0, 0, 2, 2],
        [4, 0, 0, 2],
        [4, 4, 1, 2],
        [4, 1, 1, 1],
    ]
    static let cells = (0..<size).flatMap { r in (0..<size).map { Cell(row: r, col: $0) } }

    static let first = Cell(row: 0, col: 1)
    static let second = Cell(row: 1, col: 3)
    static let third = Cell(row: 3, col: 2)
    static let fourth = Cell(row: 2, col: 0)
    static let solution = [first, second, third, fourth]

    /// Row, column and neighbors of the first flower: row 2 has one square left.
    static let outAfterFirst = [(0, 0), (0, 2), (0, 3), (1, 0), (1, 1), (1, 2), (2, 1), (3, 1)].map { Cell(row: $0.0, col: $0.1) }
    /// Column and neighbors of the second: the last color has one square left.
    static let outAfterSecond = [(2, 3), (3, 3), (2, 2)].map { Cell(row: $0.0, col: $0.1) }
    /// Row of the third, which leaves one square on the board.
    static let outAfterThird = [Cell(row: 3, col: 0)]

    /// Touches the first flower and the second.
    static let tooClose = Cell(row: 1, col: 2)
}

/// Draws the lesson with the game's own tiles. `overlay` is given the size of one square.
struct LessonBoard<Overlay: View>: View {
    var rows = 0..<Lesson.size
    var flowers: Set<Lesson.Cell> = []
    var marks: Set<Lesson.Cell> = []
    var wrong: Lesson.Cell?
    var forced: Lesson.Cell?
    var planted: Lesson.Cell?
    @ViewBuilder var overlay: (CGFloat) -> Overlay

    var body: some View {
        GeometryReader { geo in
            let cell = geo.size.width / CGFloat(Lesson.size)
            VStack(spacing: 0) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<Lesson.size, id: \.self) { col in tile(Lesson.Cell(row: row, col: col), size: cell) }
                    }
                }
            }
            .overlay { overlay(cell) }
        }
        .aspectRatio(CGFloat(Lesson.size) / CGFloat(rows.count), contentMode: .fit)
        .padding(8)
        .paperCard(corner: 18, seed: 2, lift: 1.4)
    }

    private func tile(_ c: Lesson.Cell, size: CGFloat) -> some View {
        let isWrong = c == wrong
        let state: CellState = isWrong || flowers.contains(c) ? .flower : marks.contains(c) ? .marked : .empty
        return CellView(state: state, regionID: Lesson.regions[c.row][c.col], isConflict: false,
                        isCorrect: isWrong ? false : nil, size: size, popAnimation: planted == c,
                        smiling: rows.count == Lesson.size && wrong == nil && flowers.count == Lesson.size)
            .overlay {
                if c == forced {
                    CutCard(corner: size * 0.14, seed: 3).stroke(Paper.coral, lineWidth: 4).padding(size * 0.05)
                }
            }
            .scaleEffect(c == forced ? 1.06 : 1)
            .zIndex(c == forced ? 1 : 0)
    }
}

extension LessonBoard where Overlay == EmptyView {
    init(flowers: Set<Lesson.Cell> = [], marks: Set<Lesson.Cell> = [], wrong: Lesson.Cell? = nil,
         forced: Lesson.Cell? = nil, planted: Lesson.Cell? = nil) {
        self.init(rows: 0..<Lesson.size, flowers: flowers, marks: marks, wrong: wrong, forced: forced, planted: planted) { _ in EmptyView() }
    }
}
