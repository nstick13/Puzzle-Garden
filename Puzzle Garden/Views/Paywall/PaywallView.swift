import SwiftUI
import StoreKit

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let store = StoreManager.shared
    @State private var isRestoring = false
    @State private var restoreMessage: String?
    @State private var showRedeemSheet = false
    @ScaledMetric private var scaledIcon: CGFloat = 28
    private var iconWidth: CGFloat { min(scaledIcon, 52) }
    @Environment(\.dynamicTypeSize) private var typeSize
    private var pictureScale: CGFloat { typeSize.isAccessibilitySize ? 0.4 : 0.52 }

    var body: some View {
        ZStack {
            PaperWall()
            // Scrolls when large text makes the content taller than the sheet.
            ScrollView {
                VStack(spacing: -14) {
                    portrait
                    VStack(spacing: 18) {
                        heading
                        benefits
                        dailyNote
                        purchase
                    }
                    .dynamicTypeSize(...DynamicTypeSize.accessibility3)   // or its longer words split
                    .padding(20)
                    .paperCard(lift: 1.5)
                }
                .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 24)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .task {
            // Retry the product load when the paywall opens, in case the launch fetch
            // raced or failed. Without this a cold-start miss leaves the button stuck.
            if store.product == nil { await store.loadProduct() }
        }
        .onChange(of: store.hasFullAccess) { _, hasAccess in
            if hasAccess { dismiss() }
        }
        .offerCodeRedemption(isPresented: $showRedeemSheet) { _ in
            // Success flows through the Transaction.updates listener → hasFullAccess →
            // onChange above dismisses. Sync entitlements as a fallback.
            Task { await store.refreshEntitlements() }
        }
        .restoreAlert($restoreMessage)
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: { PaperIcon(systemName: "xmark") }
                .accessibilityLabel("Close")
                .padding(16)
        }
    }

    // MARK: - Pieces

    /// Marigold with a full patch: what playing for a flower gets you.
    private var portrait: some View {
        TimelineView(HillClock.schedule(reduceMotion: reduceMotion)) { ctx in
            HillCharacter(species: .marigold, mood: .delighted, t: ctx.date.timeIntervalSinceReferenceDate, reduceMotion: reduceMotion)
        }
        .background(alignment: .bottom) { HillBlooms(species: .marigold, blooms: 8, golden: 1) }
        .frame(width: 560, height: 380, alignment: .bottom)
        .shadow(color: Paper.shade.opacity(0.28), radius: 6, x: 8, y: 6)
        .scaleEffect(pictureScale)
        .frame(width: 560 * pictureScale, height: 380 * pictureScale)
        .accessibilityHidden(true)
    }

    private var heading: some View {
        VStack(spacing: 6) {
            Text("Play as much as you like")
                .font(Paper.title(.title2)).foregroundStyle(Paper.leafDeep)
                .accessibilityAddTraits(.isHeader)
            Text("One-time purchase. No subscriptions, ever.")
                .font(Paper.text()).foregroundStyle(Paper.inkSoft)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var benefits: some View {
        VStack(alignment: .leading, spacing: 12) {
            benefit("infinity", "Unlimited Free Play", "As many puzzles as you want, whenever you want.")
            benefit("leaf.fill", "Any flower in your garden", "Pick who you're playing for and watch them spread.")
            benefit("square.grid.3x3.fill", "Every grid size", "From a quick \(GridSize.allCases.first!.label) up to \(GridSize.allCases.last!.label).")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func benefit(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: icon)
                .font(Paper.label(.body)).foregroundStyle(Paper.leafDeep)
                .frame(width: iconWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(Paper.label(.body)).foregroundStyle(Paper.ink)
                Text(detail).font(Paper.text(.footnote)).foregroundStyle(Paper.inkSoft)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// Nobody should buy this thinking the garden needs it.
    private var dailyNote: some View {
        Text("The daily puzzle is free forever, and it can grow your whole hill on its own.")
            .font(Paper.text(.footnote)).foregroundStyle(Paper.ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 14).padding(.vertical, 10)
            .paperCard(Paper.creamDeep, corner: 12, seed: 6, lift: 0)
    }

    private var purchase: some View {
        VStack(spacing: 12) {
            // Error / loading state
            if store.product == nil && store.errorMessage == nil {
                Text("Loading product…")
                    .font(Paper.text(.footnote)).foregroundStyle(Paper.inkSoft)
            } else if let error = store.errorMessage {
                Text(error)
                    .font(Paper.text(.footnote))
                    .foregroundStyle(Color(red: 0.66, green: 0.12, blue: 0.08))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let notice = store.notice {
                Text(notice).font(Paper.text(.footnote)).foregroundStyle(Paper.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button { Task { await store.purchase() } } label: {
                if store.isLoading { ProgressView().tint(Paper.cream) }
                else { Text("Get Full Access for \(store.priceString)") }
            }
            .buttonStyle(.paper())
            .disabled(store.isLoading)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { restoreButton; redeemButton }
                VStack(spacing: 10) { restoreButton; redeemButton }
            }
            Link("Privacy Policy", destination: AppLinks.privacy)
                .font(Paper.text(.footnote)).foregroundStyle(Paper.inkSoft).underline()
                .frame(minHeight: 44)
        }
    }

    private var restoreButton: some View {
        Button {
            isRestoring = true
            Task {
                restoreMessage = await store.restore().message
                isRestoring = false
                if store.hasFullAccess { dismiss() }
            }
        } label: {
            if isRestoring { ProgressView().tint(Paper.ink) }
            else { Text("Restore Purchase").font(Paper.label(.subheadline)).lineLimit(1).fixedSize() }
        }
        .buttonStyle(.paper(.quiet, seed: 11))
        .disabled(isRestoring)
    }

    private var redeemButton: some View {
        Button { showRedeemSheet = true } label: {
            Text("Redeem Code").font(Paper.label(.subheadline)).lineLimit(1).fixedSize()
        }
        .buttonStyle(.paper(.quiet, seed: 12))
    }
}

extension View {
    /// Says how a restore went, on whichever screen it was asked for.
    func restoreAlert(_ message: Binding<String?>) -> some View {
        alert("Restore Purchase", isPresented: Binding(get: { message.wrappedValue != nil }, set: { if !$0 { message.wrappedValue = nil } }),
              presenting: message.wrappedValue) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
    }
}

#Preview {
    PaywallView()
}
