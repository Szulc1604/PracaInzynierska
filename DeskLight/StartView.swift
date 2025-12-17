import SwiftUI

struct StartView: View {
    @EnvironmentObject var app: AppState
    @State private var powerTask: Task<Void, Never>?

    // status z ESP
    @State private var espStatus: DLStatus?
    @State private var infoError: String?
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var cfg = ConfigStore.shared

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea()

            VStack(spacing: 0) {
                // nagłówek
                Text("Hello, \(app.userName)")
                    .font(.title2).bold()
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 24)

                Spacer()

                // duży okrągły przycisk – WYŚRODKOWANY
                GlassCircleButton(titleOn: "Turn Off", titleOff: "Turn On", isOn: $app.isOn)

                Spacer(minLength: 12)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 12) {
            let panelWidth: CGFloat = 260
            let gap: CGFloat = 8

            HStack {
                Spacer()
                VStack(spacing: gap) {
                    GlassCard {
                        HStack(alignment: .center, spacing: 10) {
                            let (title, subtitle, swatch) = infoContent()
                            if let sw = swatch {
                                Circle()
                                    .fill(sw)
                                    .frame(width: 18, height: 18)
                                    .overlay(Circle().stroke(.white.opacity(0.25), lineWidth: 1))
                            } else {
                                Image(systemName: "lightbulb")
                                    .imageScale(.small)
                                    .opacity(0.85)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(title).font(.subheadline).fontWeight(.semibold).lineLimit(1)
                                if let sub = subtitle {
                                    Text(sub).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 6)
                    }
                    .frame(width: panelWidth, height: 56)

                    NavigationLink {
                        MainView()
                    } label: {
                        GlassCard {
                            HStack(spacing: 12) {
                                Image(systemName: "square.grid.2x2.fill")
                                Text("Open Panel").font(.headline)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").opacity(0.6)
                            }
                        }
                        .frame(width: panelWidth, height: 72)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.bottom, 6)
        }
        .onChange(of: app.isOn) { newValue in
            powerTask?.cancel()
            guard let client = DeskLightClient(ip: app.ipAddress) else { return }
            powerTask = Task {
                do {
                    try await client.power(newValue) // /power?on=1|0
                    if newValue {
                        try? await client.rgb(
                            r: app.selectedRGB.0,
                            g: app.selectedRGB.1,
                            b: app.selectedRGB.2
                        )
                        try? await client.brightness(Int(app.brightness.rounded()))
                    }
                    await refreshInfo()
                } catch {
                    print("Power failed: \(error.localizedDescription)")
                }
            }
        }
        .task { await refreshInfo() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { await refreshInfo() } }
        }
        .onChange(of: app.ipAddress) { _ in Task { await refreshInfo() } }
        .onChange(of: cfg.timeRules) { _ in Task { await refreshInfo() } }
    }

    private func infoContent() -> (title: String, subtitle: String?, swatch: Color?) {
        if let rule = activeRuleNow() {
            let hex = hexFromRGB(rule.color.r, rule.color.g, rule.color.b)
            let color = colorFromRGB(rule.color.r, rule.color.g, rule.color.b)
            let subtitle = "\(rule.name) • \(rule.range.label) • \(hex)"
            return ("Scheduled now", subtitle, color)
        }

        if let s = espStatus {
            if s.power == false || (s.color_rgb == nil) {
                return ("Lights are off", nil, nil)
            }
            if let rgb = s.color_rgb {
                let hex = hexFromRGB(rgb.r, rgb.g, rgb.b)
                let color = colorFromRGB(rgb.r, rgb.g, rgb.b)
                return ("Current color", hex, color)
            }
        }

        if let err = infoError {
            return ("No connection", err, nil)
        } else {
            return ("Loading…", nil, nil)
        }
    }

    private func activeRuleNow(date: Date = Date()) -> ScheduleRule? {
        let cal = Calendar.current
        let mins = cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date)
        return cfg.timeRules.first(where: { $0.range.contains(mins) })
    }

    private func refreshInfo() async {
        infoError = nil
        guard let client = DeskLightClient(ip: app.ipAddress) else {
            infoError = "Invalid IP"
            return
        }
        do {
            let s = try await client.status()
            await MainActor.run { self.espStatus = s }
        } catch {
            await MainActor.run {
                self.infoError = "Status error"
                self.espStatus = nil
            }
        }
    }

    private func hexFromRGB(_ r: Int, _ g: Int, _ b: Int) -> String {
        String(format: "#%02X%02X%02X", r, g, b)
    }
    private func colorFromRGB(_ r: Int, _ g: Int, _ b: Int) -> Color {
        Color(red: Double(r)/255.0, green: Double(g)/255.0, blue: Double(b)/255.0)
    }
}
