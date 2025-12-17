import Foundation

struct CachedWeek: Codable {
    let weekId: Int
    let stats: DLWeekStats
    let savedAt: Date
}

enum StatsCache {
    private static let key = "statsCache.weeks"

    private static var cache: [Int: CachedWeek] {
        get {
            guard let data = UserDefaults.standard.data(forKey: key),
                  let dict = try? JSONDecoder().decode([Int: CachedWeek].self, from: data)
            else { return [:] }
            return dict
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: key)
            }
        }
    }

    static func save(weekId: Int, stats: DLWeekStats) {
        var dict = cache
        dict[weekId] = CachedWeek(weekId: weekId, stats: stats, savedAt: Date())
        cache = dict
    }

    static func load(weekId: Int) -> DLWeekStats? {
        cache[weekId]?.stats
    }
}
