import Foundation
import UserNotifications

enum NotificationManager {
    private static let center = UNUserNotificationCenter.current()
    private static let weeklyId = "weekly_avg_light"

    static func requestAuthorizationIfNeeded() {
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in
            }
        }
    }

    static func scheduleWeeklyAverage(ipProvider: @escaping () -> String) {
        Task {
            let ip = ipProvider()
            let result = await fetchLastWeekAverage(ip: ip)

            let fireDate = nextMondayNine()

            await center.removePendingNotificationRequests(withIdentifiers: [weeklyId])

            let content = UNMutableNotificationContent()
            if let (avgMin, weekTitle) = result {
                content.title = "Średni czas świecenia"
                content.body  = "\(weekTitle): \(String(format: "%.1f", avgMin)) min/dzień"
            } else {
                content.title = "Statystyki światła"
                content.body  = "Sprawdź średni czas świecenia za ubiegły tydzień."
            }
            content.sound = .default

            let cal = Calendar.current
            let comps = cal.dateComponents([.weekday, .hour, .minute], from: fireDate)
            var dateComps = DateComponents()
            dateComps.weekday = comps.weekday
            dateComps.hour    = comps.hour
            dateComps.minute  = comps.minute
            dateComps.second  = 0

            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComps, repeats: true)
            let req = UNNotificationRequest(identifier: weeklyId, content: content, trigger: trigger)
            do {
                try await center.add(req)
            } catch {
            }
        }
    }

    private static func fetchLastWeekAverage(ip: String) async -> (Double, String)? {
        // Kalendarz ISO – tydzień zaczyna się w poniedziałek
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current

        let now = Date()
        // Początek bieżącego tygodnia i poprzedni tydzień
        guard let startThisWeek = cal.dateInterval(of: .weekOfYear, for: now)?.start,
              let lastWeekStart  = cal.date(byAdding: .weekOfYear, value: -1, to: startThisWeek)
        else { return nil }

        // Id tygodnia ISO: YYYYWW
        let y = cal.component(.yearForWeekOfYear, from: lastWeekStart)
        let w = cal.component(.weekOfYear,       from: lastWeekStart)
        let weekId = y*100 + w
        let weekTitle = "Tydzień \(y)-W\(String(format: "%02d", w))"

        // 1) Najpierw próbujemy dociągnąć dane z ESP
        if let url = URL(string: "http://\(ip)/stats?week=\(weekId)") {
            do {
                let (data, resp) = try await URLSession.shared.data(from: url)
                if let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                    let stats = try JSONDecoder().decode(DLWeekStats.self, from: data)

                    // zapisujemy do lokalnego cache
                    StatsCache.save(weekId: weekId, stats: stats)

                    let avgMin = Double(stats.totalSec) / 60.0 / 7.0
                    return (avgMin, weekTitle)
                }
            } catch {
                // błąd sieci – przechodzimy do cache
            }
        }

        // 2) Fallback: jeśli nie ma sieci, spróbuj użyć ostatnio zapisanych danych
        if let cached = StatsCache.load(weekId: weekId) {
            let avgMin = Double(cached.totalSec) / 60.0 / 7.0
            return (avgMin, weekTitle)
        }

        // 3) Brak danych – ani z sieci, ani z cache
        return nil
    }

    private static func nextMondayNine(from date: Date = Date()) -> Date {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current

        let nowComps = cal.dateComponents([.weekday, .hour, .minute], from: date)
        let isMonday = (nowComps.weekday == 2)
        let before9  = ((nowComps.hour ?? 0) < 9) ||
                       ((nowComps.hour ?? 0) == 9 && (nowComps.minute ?? 0) == 0)

        if isMonday && before9 {
            return cal.date(bySettingHour: 9, minute: 0, second: 0, of: date) ?? date
        }
        let startThisWeek = cal.dateInterval(of: .weekOfYear, for: date)?.start ?? date
        let nextWeekStart = cal.date(byAdding: .weekOfYear, value: 1, to: startThisWeek) ?? date
        return cal.date(bySettingHour: 9, minute: 0, second: 0, of: nextWeekStart) ?? nextWeekStart
    }
}
