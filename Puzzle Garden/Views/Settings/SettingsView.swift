import SwiftUI
import StoreKit

/// Ordinary system rows and switches, on card.
struct SettingsView: View {
    @AppStorage("soundEnabled") private var soundEnabled = true
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("hardMode") private var hardMode = false

    private let store = StoreManager.shared
    @State private var showRedeemSheet = false
    @State private var restoreMessage: String?
    @ScaledMetric private var iconWidth: CGFloat = 26

    var body: some View {
        ZStack {
            PaperWall()

            List {
                Section {
                    Toggle(isOn: $soundEnabled) { row("Sound", "speaker.wave.2.fill") }
                    Toggle(isOn: $hapticsEnabled) { row("Haptics", "hand.tap.fill") }
                } header: {
                    VStack(alignment: .leading, spacing: 18) {
                        title
                        header("Feedback")
                    }
                }
                .listRowBackground(card)

                Section {
                    Toggle(isOn: $hardMode) { row("Thorns mode", "exclamationmark.triangle.fill") }
                } header: {
                    header("Challenge")
                } footer: {
                    footer("Wrong guesses aren't marked, and nobody's face gives it away. You'll know you got it when they all smile. Every puzzle can still be solved without guessing.")
                }
                .listRowBackground(card)

                Section {
                    if store.hasFullAccess {
                        row("Full Access unlocked", "checkmark.seal.fill")
                    } else {
                        Button { showRedeemSheet = true } label: { row("Redeem Code", "giftcard.fill") }
                        Button { Task { restoreMessage = await store.restore().message } } label: { row("Restore Purchase", "arrow.clockwise") }
                    }
                } header: {
                    header("Purchases")
                } footer: {
                    if !store.hasFullAccess {
                        footer("Have a promo code? Redeem it here to unlock unlimited Free Play.")
                    }
                }
                .listRowBackground(card)

                Section {
                    Link(destination: AppLinks.privacy) { row("Privacy Policy", "hand.raised.fill") }
                    LabeledContent {
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                            .foregroundStyle(Paper.inkSoft)
                    } label: {
                        Text("Version").foregroundStyle(Paper.ink)
                    }
                }
                .listRowBackground(card)
            }
            .scrollContentBackground(.hidden)
            .tint(Paper.leaf)
            .frame(maxWidth: 640)
            // Everything on the list stands off the wall together.
            .shadow(color: Paper.shade.opacity(0.26), radius: 4, x: 3, y: 4)
        }
        .navigationTitle("Settings")
        .toolbar(.hidden, for: .navigationBar)   // the title is cut from card instead
        .font(Paper.text(.body))
        .restoreAlert($restoreMessage)
        .offerCodeRedemption(isPresented: $showRedeemSheet) { _ in
            // The Transaction.updates listener flips hasFullAccess on success;
            // sync entitlements anyway in case the sheet finished before the update landed.
            Task { await store.refreshEntitlements() }
        }
    }

    private var title: some View {
        HStack(alignment: .bottom) {
            PaperTitle("Settings")
            Spacer(minLength: 8)
            Image("hill_cat_nap").resizable().scaledToFit().frame(width: 92)
                .accessibilityHidden(true)
        }
        .textCase(nil)
    }

    private var card: some View { Paper.cream.overlay { PaperFibre() } }

    private func row(_ text: String, _ icon: String) -> some View {
        // Not a Label: with large text a list wraps its second line under the icon.
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: icon).foregroundStyle(Paper.leafDeep).frame(width: iconWidth).accessibilityHidden(true)
            Text(text).foregroundStyle(Paper.ink)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)   // room for the switch beside it
    }

    private func header(_ text: String) -> some View {
        Text(text).font(Paper.label(.subheadline)).foregroundStyle(Paper.ink).textCase(nil)
    }

    private func footer(_ text: String) -> some View {
        Text(text).font(Paper.text(.footnote)).foregroundStyle(Paper.ink)
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
}
