import Foundation


struct DLStatus: Decodable {
    let power: Bool
    let brightness: Int?
    let motion: Bool?
    let color_rgb: RGB?
    struct RGB: Decodable { let r: Int; let g: Int; let b: Int }
}

struct DLWeekStats: Codable {
    struct Day: Codable { let dow: Int; let label: String; let sec: UInt32 }
    let weekId: Int?
    let week: [Day]
    let totalSec: UInt32
}

struct ReminderState: Decodable {
    let enabled: Bool
    let first_min: Int
    let repeat_min: Int
}


final class DeskLightClient {
    let baseURL: URL

    init?(ip: String) {
        guard let url = URL(string: "http://\(ip)") else { return nil }
        self.baseURL = url
    }

    @discardableResult
    func get(_ path: String, query: [String:String]? = nil) async throws -> (Data, URLResponse) {
        var comps = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        var items = query?.map { URLQueryItem(name: $0.key, value: $0.value) } ?? []
        items.append(URLQueryItem(name: "t", value: String(Int(Date().timeIntervalSince1970))))
        comps.queryItems = items

        let (data, resp) = try await URLSession.shared.data(from: comps.url!)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return (data, resp)
    }


    func power(_ on: Bool) async throws {
        try await get("power", query: ["on": on ? "1" : "0"])
    }

    func rgb(r: Int, g: Int, b: Int) async throws {
        try await get("rgb", query: ["r":"\(r)","g":"\(g)","b":"\(b)"])
    }

    func brightness(_ b: Int) async throws {
        try await get("brightness", query: ["b":"\(b)"])
    }

    func offdelay(ms: Int) async throws {
        try await get("offdelay", query: ["ms":"\(ms)"])
    }

    func auto(enabled: Bool) async throws {
        try await get("auto", query: ["enabled": enabled ? "1":"0"])
    }


    func status() async throws -> DLStatus {
        let (data, _) = try await get("status")
        return try JSONDecoder().decode(DLStatus.self, from: data)
    }

    func setTime(epoch: Int) async throws {
        _ = try await get("settime", query: ["epoch": "\(epoch)"])
    }

    func weekStats() async throws -> DLWeekStats {
        let (data, _) = try await get("stats")
        return try JSONDecoder().decode(DLWeekStats.self, from: data)
    }


    func reminder() async throws -> ReminderState {
        let (data, _) = try await get("reminder")
        return try JSONDecoder().decode(ReminderState.self, from: data)
    }

    func setReminder(enabled: Bool, afterMin: Int, gapMin: Int, breakResetSec: Int) async throws {
        let clampedFirst  = max(5,  min(600, afterMin))
        let clampedRepeat = max(1,  min(120, gapMin))
        _ = try await get("reminder", query: [
            "enabled":    enabled ? "1" : "0",
            "first_min":  "\(clampedFirst)",
            "repeat_min": "\(clampedRepeat)"
        ])
    }
}

extension DeskLightClient {
    func pushTimeRules(_ rules: [ScheduleRule]) async throws {
        let maxRules = min(rules.count, 8)
        var q: [String:String] = ["cnt": "\(maxRules)"]
        for (i, r) in rules.prefix(8).enumerated() {
            let s = r.range.startMinutes
            var e = r.range.endMinutes
            if e == 0 { e = 1440 } // 24:00
            q["\(i)s"] = "\(max(0, min(1439, s)))"
            q["\(i)e"] = "\(max(1, min(1440, e)))"
            q["\(i)r"] = "\(r.color.r)"
            q["\(i)g"] = "\(r.color.g)"
            q["\(i)b"] = "\(r.color.b)"
        }
        _ = try await get("rules", query: q)
    }
}
