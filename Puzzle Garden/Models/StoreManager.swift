import Foundation
import Observation
import StoreKit

/// The free Free Play allowance: finish `limit` puzzles of any size, then the paywall.
/// Only finished puzzles count, so abandoning a board never costs the player one.
enum FreePlayTrial {
    static let limit = 5

    static func remaining(afterSolves solves: Int) -> Int {
        max(0, limit - solves)
    }
}

@Observable
final class StoreManager {
    static let shared = StoreManager()

    private(set) var hasFullAccess = false
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    /// Good news or neutral news, such as a purchase waiting for a parent.
    private(set) var notice: String?

    private let productID = "com.puzzlegarden.fullaccess"
    private(set) var product: Product?
    /// Free Play puzzles finished on this device (drives the free trial).
    private(set) var freePlaySolves = UserDefaults.standard.integer(forKey: freePlaySolvesKey)
    private static let freePlaySolvesKey = "freePlaySolves"
    private var transactionListener: Task<Void, Error>?

    private init() {
        transactionListener = listenForTransactions()
        Task {
            await checkOwnership()
            await loadProduct()
        }
    }

    deinit {
        transactionListener?.cancel()
    }

    var priceString: String {
        product?.displayPrice ?? "$4.99"
    }

    // MARK: - Free Play trial

    var freePlaysRemaining: Int { FreePlayTrial.remaining(afterSolves: freePlaySolves) }

    var canStartFreePlay: Bool { hasFullAccess || freePlaysRemaining > 0 }

    func recordFreePlaySolve() {
        freePlaySolves += 1
        UserDefaults.standard.set(freePlaySolves, forKey: Self.freePlaySolvesKey)
    }

    // MARK: - Purchase

    func purchase() async {
        // Self-heal: the product may not have loaded at launch (cold-start race, or it
        // wasn't fetchable yet). Try once more before giving up so the button isn't a no-op.
        if product == nil { await loadProduct() }
        guard let product else {
            errorMessage = "The store isn't ready yet. Please try again in a moment."
            return
        }
        isLoading = true
        errorMessage = nil
        notice = nil
        defer { isLoading = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                hasFullAccess = true
            case .pending:
                notice = "Waiting for approval. Full Access unlocks by itself once it's approved."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Restore

    enum RestoreResult: Equatable {
        case restored, nothingFound, cancelled, failed(String)
        /// Nil when there's nothing worth saying.
        var message: String? {
            switch self {
            case .restored:        return "Full Access is unlocked. Enjoy."
            case .nothingFound:    return "There's no Full Access purchase on this Apple Account. If you bought it with another one, sign in to that in Settings and try again."
            case .cancelled:       return nil
            case .failed(let why): return why
            }
        }
    }

    @discardableResult
    func restore() async -> RestoreResult {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            try await AppStore.sync()
        } catch StoreKitError.userCancelled {
            return .cancelled
        } catch {
            return .failed(error.localizedDescription)
        }
        await checkOwnership()
        return hasFullAccess ? .restored : .nothingFound
    }

    // MARK: - Internal

    /// Fetch the IAP product. Public so the paywall can retry on appear / on tap.
    /// Surfaces a real reason on failure instead of silently leaving `product` nil.
    func loadProduct() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let products = try await Product.products(for: [productID])
            if let first = products.first {
                product = first
            } else {
                errorMessage = "The store is unavailable right now. Please check your connection and try again."
                NSLog("[Store] No products returned for id \(productID). " +
                      "Simulator: confirm the StoreKit configuration is selected in the run scheme. " +
                      "Device/TestFlight: confirm the IAP exists in App Store Connect in a fetchable state " +
                      "(at least 'Ready to Submit'), the Paid Apps agreement is active, and the id matches exactly.")
            }
        } catch {
            errorMessage = error.localizedDescription
            NSLog("[Store] Product.products(for:) threw: \(error)")
        }
    }

    /// Public so redemption UI can re-check after the offer-code sheet closes.
    /// (The Transaction.updates listener usually catches it first; this is a belt-and-braces sync.)
    func refreshEntitlements() async {
        if await owned() { hasFullAccess = true }
    }

    /// The full check: also locks again after a refund. Only for moments when nothing is being
    /// bought, since a purchase takes a moment to appear here.
    private func checkOwnership() async { hasFullAccess = await owned() }

    private func owned() async -> Bool {
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == productID, t.revocationDate == nil { return true }
        }
        return false
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error): throw error
        case .verified(let safe): return safe
        }
    }

    private func listenForTransactions() -> Task<Void, Error> {
        Task.detached { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = result,
                   transaction.productID == self.productID {
                    await transaction.finish()
                    // A refund arrives here too, and locks it again.
                    if transaction.revocationDate == nil { await MainActor.run { self.hasFullAccess = true } }
                    else { await self.checkOwnership() }
                }
            }
        }
    }
}
