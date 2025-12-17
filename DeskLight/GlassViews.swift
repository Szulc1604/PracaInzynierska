import SwiftUI

// LiquidGlass zgodny z hig
struct GlassCard<Content: View>: View {              //generyczny widok
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() } //inicjalizator pozwalajacy pisac GlassCard
    //domyslny liquid glass (zgodnie z HIG i najnowszym iOS)
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                        .blendMode(.overlay)
                )
                .shadow(color: .black.opacity(0.15), radius: 10, x: 0, y: 6)
        }
        .overlay(content.padding(DS.Spacing.m))
    }
}



struct GlassCircleButton: View {
    let titleOn: String                              // tekst gdy on
    let titleOff: String                             // tekst gdy off
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) { //klikniecie = lekka animacja
                isOn.toggle()
            }
        } label: {
            ZStack {                                 // 3 warstwy

                Circle()
                    .fill(.ultraThinMaterial)        // szklane wypelnienie
                    .frame(width: 280, height: 280)  // rozmiar kola
                    .overlay(
                        Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                            .blendMode(.overlay)     // subtelny obrys
                    )
                    .shadow(color: .black.opacity(0.2), radius: 16, x: 0, y: 10) //cien wiekszy niz karta

                // kolorowy ring
                Circle()
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [.dlPink, .dlSand, .dlOlive, .dlGreen, .dlPink]),
                            center: .center           // gradient pierscienia
                        ),
                        lineWidth: isOn ? 8 : 4      // grubosc w zaleznosci od stanu
                    )
                    .frame(width: 280, height: 280)
                    .opacity(0.8)

                VStack(spacing: 6) {
                    Image(systemName: isOn ? "power.circle.fill" : "power.circle")
                        .font(.system(size: 48, weight: .bold))
                        //ikona z sf symbols

                    Text(isOn ? titleOn : titleOff)
                        .font(.system(.title3, design: .rounded)).bold() //czytelny podpis (zgodny z HIG)
                }
                .foregroundStyle(.primary)
            }
        }
        .buttonStyle(.plain)                        
        .accessibilityLabel("Power")
        .accessibilityHint("Toggles DeskLight on or off")
    }
}
