import SwiftUI

@main
struct DeskLightApp: App { //start systemu

    @Environment(\.scenePhase) private var scenePhase //faza sceny

    @StateObject private var app = AppState() //trwala instancja
    

    var body: some Scene {
        WindowGroup { //glowne okno

            NavigationStack {
                StartView()
            }
            .environmentObject(app) //wstrzykiwanie appstate

            .tint(.dlGreen)
        }

        .onChange(of: scenePhase) { phase in //reakcja gdy aplikacja zmieni faze

            switch phase {
            case .active:
                if let client = DeskLightClient(ip: app.ipAddress){
                    Task {
                        try? await client.setTime(epoch: Int(Date().timeIntervalSince1970))
                        try? await client.pushTimeRules(ConfigStore.shared.timeRules)
                    }
                }
                
                DeskTimer.shared.start(ipProvider: { app.ipAddress })
                
                NotificationManager.requestAuthorizationIfNeeded()
                NotificationManager.scheduleWeeklyAverage(ipProvider: { app.ipAddress })

            default:
                // wylaczanie timera 
                DeskTimer.shared.stop()
            }
            
            
        }
    }
}
