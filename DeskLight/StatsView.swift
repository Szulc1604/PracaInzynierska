import SwiftUI

private struct BarPoint: Identifiable { //model slupka
    let id = UUID()
    let label: String
    let minutes: Double
}

struct StatsView: View {
    @EnvironmentObject var app: AppState

    @State private var weekOffset: Int = 0    //sterowanie tygodniem
    @State private var week: [DLWeekStats.Day] = [] //dane na 7 dni
    @State private var totalSec: UInt32 = 0 //suma tygodnia
    @State private var loading = false
    @State private var errorText: String?

    private var barPoints: [BarPoint] { //przemapowanie sekund na minuty
        week.map { BarPoint(label: $0.label, minutes: Double($0.sec) / 60.0) }
    }

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea()
            VStack(spacing: DS.Spacing.m) {

                // Pasek wyboru tygodnia
                GlassCard {
                    HStack {
                        Button {
                            weekOffset -= 1
                            Task { await refresh() }
                        } label: { Image(systemName: "chevron.left").font(.headline) }
                        .buttonStyle(.plain)

                        Spacer()

                        Text(weekTitle(forOffset: weekOffset))
                            .font(.headline)
                            .monospacedDigit()

                        Spacer()

                        Button {
                            if weekOffset < 0 {
                                weekOffset += 1
                                Task { await refresh() }
                            }
                        } label: { Image(systemName: "chevron.right").font(.headline) }
                        .buttonStyle(.plain)
                        .opacity(weekOffset < 0 ? 1 : 0.3)
                        .disabled(weekOffset >= 0)
                    }
                }
                .padding(.horizontal, DS.Spacing.m)

                if let errorText {
                    Text(errorText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, DS.Spacing.m)
                }

                //karta z wykresem
                GlassCard {
                    if loading {
                        ProgressView().frame(height: 240)
                    } else {
                        StatsChart(barPoints: barPoints)
                            .frame(height: 240)
                    }
                }
                .padding(.horizontal, DS.Spacing.m)

                //Podsumowanie
                HStack {
                    Text(String(format: "Total: %.1f min (%.0f s)", Double(totalSec)/60.0, Double(totalSec)))
                    Spacer()
                    Text("Source: ESP32").opacity(0.7)
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, DS.Spacing.m)

                Spacer()
            }
        }
        .navigationTitle("Statistics")
        .navigationBarTitleDisplayMode(.inline)
        .task { await refresh() } // pierwszy load
    }

//pobieranie danych z esp
    private func refresh() async {
        loading = true; defer { loading = false } //spinner
        errorText = nil
        let ip = app.ipAddress //ip z appstate

        if let client = DeskLightClient(ip: ip) { //synchronizacja zegara
            try? await client.setTime(epoch: Int(Date().timeIntervalSince1970))
        }
        
        //jesli biezacy tydzien to doliczamy akumulator, jesli stary to bierzemy konkretny
        do {
            let url: URL = {
                if weekOffset == 0 {
                    return URL(string: "http://\(ip)/stats")!
                } else {
                    let reqWeekId = isoWeekId(for: weekDate(offset: weekOffset))
                    var comps = URLComponents(string: "http://\(ip)/stats")!
                    comps.queryItems = [URLQueryItem(name: "week", value: "\(reqWeekId)")]
                    return comps.url!
                }
            }()
            //wysylanie get i sprawdzanie http
            let (data, resp) = try await URLSession.shared.data(from: url)
            guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }
            //dekodowanie do dlweekstats
            let stats = try JSONDecoder().decode(DLWeekStats.self, from: data)
            self.week = stats.week
            self.totalSec = stats.totalSec
            
            let reqWeekId: Int = {
                if weekOffset == 0 {
                    return stats.weekId ?? isoWeekId(for: weekDate(offset: 0))
                } else {
                    return isoWeekId(for: weekDate(offset: weekOffset))
                }
            }()
            StatsCache.save(weekId: reqWeekId, stats: stats)
            
        } catch {
            let reqWeekId = isoWeekId(for: weekDate(offset: weekOffset))
                if let cached = StatsCache.load(weekId: reqWeekId) {
                    self.week = cached.week
                    self.totalSec = cached.totalSec
                    self.errorText = "Offline. Pokazuję ostatnio zapisane dane."
                } else {
                    self.errorText = "Failed to fetch stats. Check Wi-Fi (DeskLight) and IP."
                    self.week = []
                    self.totalSec = 0
                }
        }
    }

    //zwraca daty poczatku tygodnia
    private func weekDate(offset: Int) -> Date {
        let cal = Calendar(identifier: .iso8601)
        let now = Date()
        let start = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? now //znajdywanie poczatku biezacego tygodnia
        return cal.date(byAdding: .weekOfYear, value: offset, to: start) ?? now //dodaje/odejmuje tygodnie
    }
    //budowa podpisu paska
    private func weekTitle(forOffset offset: Int) -> String {
        let date = weekDate(offset: offset)
        let cal = Calendar(identifier: .iso8601)
        let y = cal.component(.yearForWeekOfYear, from: date)
        let w = cal.component(.weekOfYear, from: date)
        return String(format: "Week %d-W%02d", y, w)
    }
    //liczenie identyfikatora tygodnia
    private func isoWeekId(for date: Date) -> Int {
        let cal = Calendar(identifier: .iso8601)
        let y = cal.component(.yearForWeekOfYear, from: date)
        let w = cal.component(.weekOfYear, from: date)
        return y*100 + w
    }
}

//wykres slupkowy
private struct StatsChart: View {
    let barPoints: [BarPoint]

    var body: some View {
        GeometryReader { geo in
            let maxVal = max(barPoints.map { $0.minutes }.max() ?? 1, 1)
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(barPoints) { p in
                    VStack(spacing: 4) {
                        Text(String(format: "%.1f", p.minutes))
                            .font(.caption2)
                            .foregroundStyle(.secondary)

                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(Color.white.opacity(0.35), lineWidth: 1)
                                    .blendMode(.overlay)
                            )
                            .frame(
                                width: (geo.size.width - 6*12) / 7,
                                height: CGFloat(p.minutes / maxVal) * (geo.size.height - 28)
                            )

                        Text(p.label).font(.caption2)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        }
    }
}
