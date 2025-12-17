import SwiftUI

// ekran ustawien, ip userName autodelayoff
struct SettingsView: View {
    @EnvironmentObject var app: AppState            // globalny stan aplikacji
    @Environment(\.dismiss) private var dismiss     // akcja do zamknięcia widoku

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea() // globalne tlo

            VStack(spacing: DS.Spacing.m) {         // spacing z DS
                //imie
                GlassCard {
                    VStack(alignment: .leading, spacing: DS.Spacing.s) {
                        Text("Profile").font(.headline)     // nagłówek sekcji
                        TextField("Your name", text: $app.userName)
                            .textFieldStyle(.roundedBorder) // systemowy styl pola
                            .textInputAutocapitalization(.words) // „Imię Nazwisko” kapitalizowane na słowach
                    }
                }
                //ip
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

                // auto off
                GlassCard {
                    VStack(alignment: .leading, spacing: DS.Spacing.s) {
                        Text("Auto-off delay").font(.headline)

                        HStack {
                            // suwek 5 - 900
                            Slider(value: $app.autoOffSec, in: 5...900, step: 5)
                                .tint(.dlGreen)
                                .onChange(of: app.autoOffSec) { _, sec in //mozna potem debounce dodac!!!
                                    guard let client = DeskLightClient(ip: app.ipAddress) else { return }
                                    Task { try? await client.offdelay(ms: Int(sec) * 1000) }
                                }

                            // plynne wyswietlanie cyfr
                            Text("\(Int(app.autoOffSec)) s")
                                .monospacedDigit()
                                .frame(width: 70, alignment: .trailing)
                        }

                        //podpowiedz zgodnie z HIG
                        Text("Time after you leave the desk before lights turn off.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)                 // pelna szerokosc
                .padding(.horizontal, DS.Spacing.m)         // oddech
            }
            .padding()
        }
        .navigationTitle("Settings")                        // tytul w pasku nawigacji
        .navigationBarTitleDisplayMode(.inline)

        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done") { dismiss() }                // zamyka widok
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
