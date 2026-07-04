import Foundation
import Observation

/// Cross-tab navigation requests — lets a reward moment deep-link into another
/// tab (e.g. the win overlay's "See it in your garden"). In-memory only.
@Observable
final class AppNavigation {
    static let shared = AppNavigation()

    enum Tab: Int { case home = 0, garden, stats, settings }

    var selectedTab: Int = Tab.home.rawValue

    /// Area index the garden camera should fly to on its next appearance.
    private(set) var pendingGardenFocus: Int?

    /// Jump to the Garden tab, optionally flying to a specific area.
    func openGarden(focusingArea k: Int?) {
        pendingGardenFocus = k
        selectedTab = Tab.garden.rawValue
    }

    /// One-shot read: the garden consumes the focus request when it acts on it.
    func consumeGardenFocus() -> Int? {
        defer { pendingGardenFocus = nil }
        return pendingGardenFocus
    }
}
