import Foundation

final class DeskTimer {

    static let shared = DeskTimer()

    private var timer: Timer?
    func start(ipProvider: @escaping () -> String) {
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }


    private init() {
    }
}
