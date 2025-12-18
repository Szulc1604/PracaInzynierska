import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var app: AppState //globalny stan aplikacji
    @Environment(\.dismiss) private var dismiss //akcja do zamkniecia widoku

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea() //globalne tlo

            VStack(spacing: DS.Spacing.m) { //spacing z DS
                GlassCard {
                    VStack(alignment: .leading, spacing: DS.Spacing.s) {
                        Text("Profile").font(.headline) //naglowek sekcji
                        TextField("Your name", text: $app.userName)
                            .textFieldStyle(.roundedBorder) //systemowy styl pola
                            .textInputAutocapitalization(.words)
                    }
                }
                GlassCard {
                    VStack(alignment: .leading, spacing: DS.Spacing.s) {
                        Text("Device").font(.headline)
                        TextField("DeskLight IP (e.g. 192.168.4.1)", text: $app.ipAddress)
                            .textFieldStyle(.roundedBorder)
                            .keyboardType(.numbersAndPunctuation)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }

                Spacer()

                GlassCard {
                    VStack(alignment: .leading, spacing: DS.Spacing.s) {
                        Text("Auto-off delay").font(.headline)

                        HStack {
                            Slider(value: $app.autoOffSec, in: 5...900, step: 5)
                                .tint(.dlGreen)
                                .onChange(of: app.autoOffSec) { _, sec in 
                                    guard let client = DeskLightClient(ip: app.ipAddress) else { return }
                                    Task { try? await client.offdelay(ms: Int(sec) * 1000) }
                                }

                            //plynne wyswietlanie cyfr
                            Text("\(Int(app.autoOffSec)) s")
                                .monospacedDigit()
                                .frame(width: 70, alignment: .trailing)
                        }
                        Text("Time after you leave the desk before lights turn off.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity) //pelna szerokosc
                .padding(.horizontal, DS.Spacing.m) //oddech
            }
            .padding()
        }
        .navigationTitle("Settings") //tytul w pasku nawigacji
        .navigationBarTitleDisplayMode(.inline)

        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done") { dismiss() } //zamyka widok
            }
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
    .environmentObject(AppState())
}
