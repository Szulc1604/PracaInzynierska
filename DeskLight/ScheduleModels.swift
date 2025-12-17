import Foundation
import SwiftUI

struct RGBColor: Codable, Equatable {
    var r: Int; var g: Int; var b: Int
    var swiftUIColor: Color {
        Color(red: Double(r)/255.0, green: Double(g)/255.0, blue: Double(b)/255.0)
    }
    var hex: String { String(format: "#%02X%02X%02X", r, g, b) }
}

struct MinuteRange: Codable, Equatable {
    var startMinutes: Int
    var endMinutes: Int
    func contains(_ m: Int) -> Bool {
        let s = startMinutes % 1440
        let e = endMinutes % 1440 == 0 ? 1440 : endMinutes % 1440
        if s < e { return m >= s && m < e }
        else      { return m >= s || m < e }
    }
    var label: String {
        func fmt(_ t:Int)->String { String(format: "%02d:%02d", t/60, t%60) }
        let e = (endMinutes % 1440 == 0) ? 1440 : (endMinutes % 1440)
        return "\(fmt(startMinutes))–\(fmt(e))"
    }
}

struct ScheduleRule: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var range: MinuteRange
    var color: RGBColor
}
