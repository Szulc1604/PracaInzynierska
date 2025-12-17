import SwiftUI
import Combine

struct MainView: View {
    @EnvironmentObject var app: AppState
    @State private var brightnessTask: Task<Void, Never>? = nil

    // UI 0–100%  <->  AppState 0–255 (ESP)
    private var brightnessPercent: Binding<Double> {
        Binding<Double>(
            get: { app.brightness / 2.55 },                 // 255 -> 100%
            set: { pct in
                let clamped = min(100, max(0, pct))
                let v255 = Int((clamped * 2.55).rounded())  // 0–100 -> 0–255
                app.brightness = Double(v255)
                sendBrightness(v255)
            }
        )
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12:  return "Good morning"
        case 12..<15: return "Have a nice day"
        case 15..<18: return "Good afternoon"
        case 18..<22: return "Good evening"
        default:      return "Good night"
        }
    }

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea()

            VStack(spacing: 0) {
                Text("\(greeting), \(app.userName)")
                    .font(.title2).bold()
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 24)

                Spacer()

                NavigationLink {
                    ConfigurationView()
                } label: {
                    GlassCard {
                        HStack(spacing: 12) {
                            Image(systemName: "slider.horizontal.3")
                            Text("Configuration").font(.headline)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").opacity(0.6)
                        }
                    }
                    .frame(width: 320, height: 88)
                }
                .buttonStyle(.plain)
                .contentShape(RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous))

                NavigationLink {
                    StatsView()
                } label: {
                    GlassCard {
                        HStack(spacing: 12) {
                            Image(systemName: "chart.bar.fill")
                            Text("Statistics").font(.headline)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").opacity(0.6)
                        }
                    }
                    .frame(width: 260, height: 72)
                }
                .buttonStyle(.plain)
                .padding(.top, DS.Spacing.m)

                GlassCard {
                    VStack(alignment: .leading, spacing: DS.Spacing.s) {
                        Text("Brightness: \(Int(brightnessPercent.wrappedValue))%")
                            .font(.headline)

                        Slider(value: brightnessPercent, in: 0...100, step: 1)
                            .tint(.dlGreen)
                    }
                    .padding(.vertical, 6)
                }
                .frame(width: 260)
                .padding(.top, DS.Spacing.s)

                Spacer(minLength: DS.Spacing.l)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 12) {
            HStack(spacing: DS.Spacing.m) {
                Spacer()

                NavigationLink {
                    ChooseLightView()
                } label: {
                    GlassCard {
                        HStack(spacing: 10) {
                            Image(systemName: "lightbulb.fill")
                            Text("Choose Light").font(.headline)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").opacity(0.6)
                        }
                    }
                    .frame(width: 160, height: 64)
                }
                .buttonStyle(.plain)

                NavigationLink {
                    SettingsView()
                } label: {
                    GlassCard {
                        HStack(spacing: 10) {
                            Image(systemName: "gearshape.fill")
                            Text("Settings").font(.headline)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").opacity(0.6)
                        }
                    }
                    .frame(width: 160, height: 64)
                }
                .buttonStyle(.plain)

                Spacer()
            }
            .padding(.bottom, 6)
        }
    }

    private func sendBrightness(_ value: Int) {
        brightnessTask?.cancel()
        guard let client = DeskLightClient(ip: app.ipAddress) else { return }
        brightnessTask = Task {
            try? await Task.sleep(nanoseconds: 120_000_000) // 120 ms debounce
            do { try await client.brightness(value) }
            catch { print("brightness failed: \(error.localizedDescription)") }
        }
    }
}

#Preview("Main") {
    NavigationStack {
        MainView()
    }
    .environmentObject({
        let previewApp = AppState()
        previewApp.userName = "Mikołaj"
        previewApp.isOn = true
        previewApp.brightness = 120
        return previewApp
    }())
}
