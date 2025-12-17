import Foundation
import Combine

final class ConfigStore: ObservableObject {
    static let shared = ConfigStore() //globalna instancja

    @Published var timeRules: [ScheduleRule] //lista regul

    private let ud = UserDefaults.standard //skrot do miejsca zapisu
    private let kTimeRules = "cfg.timeRules" //klucz do zapisu json z regulami
    private var bag = Set<AnyCancellable>() //worek na subskrypcje

    private init() {
        if let data = ud.data(forKey: kTimeRules), //proba odczytu json
           let decoded = try? JSONDecoder().decode([ScheduleRule].self, from: data) {
            self.timeRules = decoded
        } else {
            self.timeRules = [] //brak danych 
        }
        $timeRules //gdy timerules sie zmieni to koduje
            .sink { [weak self] v in
                guard let self else { return }
                if let data = try? JSONEncoder().encode(v) {
                    self.ud.set(data, forKey: self.kTimeRules)
                }
            }
            .store(in: &bag)
    }

    //zwraca aktywny kolor dla danej daty
    func activeColor(at date: Date = Date()) -> RGBColor? {
        let cal = Calendar.current
        let mins = cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date)
        return timeRules.first(where: { $0.range.contains(mins) })?.color
    }
}
