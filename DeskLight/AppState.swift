import Foundation
import SwiftUI
import Combine

final class AppState: ObservableObject {
    @AppStorage("ip") var ipAddress: String = "192.168.4.1"
    @Published var userName: String = "Mikołaj"
    @Published var isOn: Bool = true
    @Published var brightness: Double = 120
    @Published var selectedColorName: String = "Default"
    @Published var selectedRGB: (Int,Int,Int) = (255, 200, 100)
    @AppStorage("autoOffSec") var autoOffSec: Double = 60
}
