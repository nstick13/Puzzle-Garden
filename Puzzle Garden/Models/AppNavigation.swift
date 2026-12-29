import Foundation
import Observation

/// Cross-tab navigation requests — lets a reward moment deep-link into another
/// tab (e.g. the win overlay's "See it in your garden"). In-memory only.
@Observable
final class AppNavigation {
    static let shared = AppNavigation()

    enum Tab: Int { case home = 0, garden, stats, settings }

    var selectedTab: Int = Tab.home.rawValue

    /// Flower the garden should move in on at its next appearance.
    private(set) var pendingGardenFocus: HillSpecies?

    /// Jump to the Garden tab, moving in on a flower to watch it grow.
    func openGarden(focusing s: HillSpecies) {
        pendingGardenFocus = s
        selectedTab = Tab.garden.rawValue
    }

    /// One-shot read: the garden consumes the focus request when it acts on it.
    func consumeGardenFocus() -> HillSpecies? {
        defer { pendingGardenFocus = nil }
        return pendingGardenFocus
    }
}
