import SwiftUI
import OSLog //bardziej przejrzyste logi niz print()

//unikalne i mozliwe porownywanie
struct PaletteColor: Identifiable, Hashable {
    let id = UUID() //unikalny identyfikator
    let name: String //np warm
    let rgb: (Int,Int,Int)
    var swiftUIColor: Color { //pomocnicza konwersja
        Color(red: Double(rgb.0)/255, green: Double(rgb.1)/255, blue: Double(rgb.2)/255)
    }
    static func == (lhs: PaletteColor, rhs: PaletteColor) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
//proponowane kolory
let aestheticPalette: [PaletteColor] = [
    .init(name: "Rose",     rgb: (231,  60, 128)),
    .init(name: "Sand",     rgb: (238, 220, 160)),
    .init(name: "Olive",    rgb: (156, 171,  56)),
    .init(name: "Leaf",     rgb: ( 46, 160,  64)),
    .init(name: "Warm",     rgb: (255, 214, 170)),
    .init(name: "Neutral",  rgb: (244, 243, 239)),
    .init(name: "Sky",      rgb: ( 80, 170, 255)),
    .init(name: "Lavender", rgb: (170, 140, 255)),
    .init(name: "Coral",    rgb: (255, 127, 102)),
    .init(name: "Blush",    rgb: (244, 143, 177)),
    .init(name: "Apricot",  rgb: (255, 190, 140)),
    .init(name: "Honey",    rgb: (245, 200, 100)),
    .init(name: "Moss",     rgb: (115, 140,  70)),
    .init(name: "Sage",     rgb: (170, 190, 150)),
    .init(name: "Mint",     rgb: (160, 230, 200)),
    .init(name: "Teal",     rgb: ( 60, 170, 170)),
]

private let log = Logger(subsystem: "DeskLight", category: "ChooseLight")//czytelne logi

struct ChooseLightView: View {
    @EnvironmentObject var app: AppState //globalny stan aplikacji
    @State private var netTask: Task<Void,Never>? //anulowanie poprzedniego zapytania HTTP
    @State private var showCustom = false //arkusz custom
    @State private var customColor: Color = .white //aktualny custom

    let columns = [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)] //2 kolumny

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea() //globalne tło

            ScrollView {
                VStack(spacing: 16) {
                    Button { showCustom = true } label: { //kafelek custom color
                        GlassCard {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(customColor)
                                    .frame(width: 28, height: 28)
                                    .overlay(Circle().stroke(.white.opacity(0.35), lineWidth: 1).blendMode(.overlay))
                                Text("Custom color").font(.headline)
                                Spacer()
                                Image(systemName: "eyedropper.halffull").opacity(0.8)
                            }
                        }
                        .frame(height: 64)
                    }
                    .buttonStyle(.plain)

                    LazyVGrid(columns: columns, spacing: 16) { //gotowe kolory
                        ForEach(aestheticPalette) { swatch in 
                            Button { select(rgb: swatch.rgb, name: swatch.name) } label: {
                                GlassCard {
                                    HStack(spacing: 12) {
                                        Circle()
                                            .fill(swatch.swiftUIColor)
                                            .frame(width: 28, height: 28)
                                            .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1).blendMode(.overlay))
                                        Text(swatch.name).font(.headline)
                                        Spacer()
                                        if app.selectedColorName == swatch.name {
                                            Image(systemName: "checkmark.circle.fill").opacity(0.8)
                                        }
                                    }
                                }
                                .frame(height: 64)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }
        }
        .navigationTitle("Choose Light")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            //inicjowanie z appstate
            customColor = Color(
                red: Double(app.selectedRGB.0)/255.0,
                green: Double(app.selectedRGB.1)/255.0,
                blue: Double(app.selectedRGB.2)/255.0
            )
        }//arkusz wyboru koloru wlasnego
        .sheet(isPresented: $showCustom) {
            CustomColorSheet(color: $customColor) {
                // konwersja Color -> (r,g,b)
                if let rgb = colorToRGB(customColor) {
                    select(rgb: rgb, name: "Custom")
                }
                showCustom = false//zamykanie arkusza
            }
        }
    }

    //zapisanie do appstate wyboru
    private func select(rgb: (Int,Int,Int), name: String) {
        app.selectedColorName = name
        app.selectedRGB = rgb

        guard let client = DeskLightClient(ip: app.ipAddress) else { return }//budowanie klienta http dla aktualnego ip
        netTask?.cancel() //anulowanie starych zadan
        netTask = Task { //start nowego zadania
            do {
                try await client.rgb(r: rgb.0, g: rgb.1, b: rgb.2)
            } catch {
                log.error("RGB failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
    //pomocnicza konwersja
    private func colorToRGB(_ color: Color) -> (Int,Int,Int)? {
        #if canImport(UIKit)
        let ui = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
        return (Int(round(r*255)), Int(round(g*255)), Int(round(b*255)))
        #else
        return nil
        #endif
    }
}

//arkusz custom color
private struct CustomColorSheet: View {
    @Binding var color: Color
    var onUse: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                GlassCard {
                    HStack(spacing: 12) {
                        Circle().fill(color).frame(width: 36, height: 36)
                        Text("# \(hex(color) ?? "--")").font(.headline)
                        Spacer()
                    }
                }
                .frame(height: 64)
                .padding(.horizontal, 16)

                // systemowy wybór koloru
                ColorPicker("Pick a color", selection: $color, supportsOpacity: false)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                Spacer()
            }
            .background(DS.backgroundGradient.ignoresSafeArea())
            .navigationTitle("Custom color")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use color", action: onUse)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
                }
            }
        }
    }
    //zmiana color - hex do wyswietlania w ui
    private func hex(_ color: Color) -> String? {
        #if canImport(UIKit)
        let ui = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
        return String(format: "%02X%02X%02X", Int(r*255), Int(g*255), Int(b*255))
        #else
        return nil
        #endif
    }
}
