import SwiftUI 

extension Color {
    static let dlPink  = Color(red: 0.90, green: 0.10, blue: 0.47)
    static let dlSand  = Color(red: 0.92, green: 0.86, blue: 0.63)
    static let dlOlive = Color(red: 0.63, green: 0.66, blue: 0.12)
    static let dlGreen = Color(red: 0.18, green: 0.63, blue: 0.21)
}

enum DS {
    enum Spacing {
        static let s: CGFloat = 8
        static let m: CGFloat = 16
        static let l: CGFloat = 24
        static let xl: CGFloat = 32
    }
    enum Radius {
        static let card: CGFloat = 20
        static let circle: CGFloat = 100
    }
    
    static let backgroundGradient = LinearGradient(
        gradient: Gradient(stops: [
            .init(color: .dlPink,  location: 0.00),
            .init(color: .dlSand,  location: 0.33),
            .init(color: .dlOlive, location: 0.66),
            .init(color: .dlGreen, location: 1.00)
        ]),
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
}
