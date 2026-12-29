import SwiftUI
import StoreKit

struct SettingsView: View {
    @AppStorage("soundEnabled") private var soundEnabled = true
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("hardMode") private var hardMode = false

    #if DEBUG
    @AppStorage("showHillsidePrototype") private var showHillside = true
    #endif

    private let store = StoreManager.shared
    @State private var showRedeemSheet = false

    private let warmGreen = Color(red: 0.353, green: 0.478, blue: 0.235)
    private let bg = Color(red: 0.961, green: 0.941, blue: 0.910)

    var body: some View {
        ZStack {
            bg.ignoresSafeArea()

            List {
                #if DEBUG
                Section {
                    Toggle("New hillside garden", isOn: $showHillside)
                        .tint(warmGreen)
                } header: {
                    Text("Prototype")
                        .font(.system(.footnote, design: .rounded))
                } footer: {
                    Text("Uses sample flowers. Turn off to see your real garden.")
                        .font(.system(.caption, design: .rounded))
                }
                .listRowBackground(Color(red: 0.98, green: 0.97, blue: 0.95))
                #endif

                Section {
                    Toggle(isOn: $soundEnabled) {
                        Label("Sound", systemImage: "speaker.wave.2.fill")
                            .foregroundStyle(Color(red: 0.30, green: 0.22, blue: 0.14))
                    }
                    .tint(warmGreen)

                    Toggle(isOn: $hapticsEnabled) {
                        Label("Haptics", systemImage: "hand.tap.fill")
                            .foregroundStyle(Color(red: 0.30, green: 0.22, blue: 0.14))
                    }
                    .tint(warmGreen)
                } header: {
                    Text("Feedback")
                        .font(.system(.footnote, design: .rounded))
                }
                .listRowBackground(Color(red: 0.98, green: 0.97, blue: 0.95))

                Section {
                    Toggle(isOn: $hardMode) {
                        Label("Thorns mode", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color(red: 0.30, green: 0.22, blue: 0.14))
                    }
                    .tint(warmGreen)
                } header: {
                    Text("Challenge")
                        .font(.system(.footnote, design: .rounded))
                } footer: {
                    Text("No mistake hints — wrong flowers aren't flagged. You'll find out when the garden doesn't bloom. Every puzzle is still solvable without guessing.")
                        .font(.system(.caption, design: .rounded))
                }
                .listRowBackground(Color(red: 0.98, green: 0.97, blue: 0.95))

                Section {
                    if store.hasFullAccess {
                        Label("Full Access unlocked", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(warmGreen)
                    } else {
                        Button {
                            showRedeemSheet = true
                        } label: {
                            Label("Redeem Code", systemImage: "giftcard.fill")
                                .foregroundStyle(Color(red: 0.30, green: 0.22, blue: 0.14))
                        }
                        Button {
                            Task { await store.restore() }
                        } label: {
                            Label("Restore Purchase", systemImage: "arrow.clockwise")
                                .foregroundStyle(Color(red: 0.30, green: 0.22, blue: 0.14))
                        }
                    }
                } header: {
                    Text("Purchases")
                        .font(.system(.footnote, design: .rounded))
                } footer: {
                    if !store.hasFullAccess {
                        Text("Have a promo code? Redeem it here to unlock unlimited Free Play.")
                            .font(.system(.caption, design: .rounded))
                    }
                }
                .listRowBackground(Color(red: 0.98, green: 0.97, blue: 0.95))

                Section {
                    HStack {
                        Text("Version")
                            .foregroundStyle(Color(red: 0.45, green: 0.35, blue: 0.25))
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                            .foregroundStyle(Color(red: 0.60, green: 0.50, blue: 0.40))
                    }
                }
                .listRowBackground(Color(red: 0.98, green: 0.97, blue: 0.95))
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
        .font(.system(.body, design: .rounded))
        .offerCodeRedemption(isPresented: $showRedeemSheet) { _ in
            // The Transaction.updates listener flips hasFullAccess on success;
            // sync entitlements anyway in case the sheet finished before the update landed.
            Task { await store.refreshEntitlements() }
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
}
