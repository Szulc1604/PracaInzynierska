import SwiftUI

private struct LocalCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                            .blendMode(.overlay)
                    )
                    .shadow(color: .black.opacity(0.15), radius: 10, x: 0, y: 6)
            )
    }
}

struct ConfigurationView: View {
    @EnvironmentObject var app: AppState
    @StateObject private var cfg = ConfigStore.shared

    @State private var showAddEdit = false
    @State private var editRule: ScheduleRule? = nil

    @State private var remEnabled = false
    @State private var remAfterMin = 60
    @State private var remSaving = false
    @State private var remError: String?

    @State private var pendingPushTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            DS.backgroundGradient.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {

                    LocalCard {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 12) {
                                Image(systemName: "clock.fill")
                                Text("Time-based schedule").font(.headline)
                                Spacer()
                                Button {
                                    editRule = nil
                                    showAddEdit = true
                                } label: {
                                    Label("Add", systemImage: "plus.circle.fill")
                                }
                                .buttonStyle(.plain)
                            }

                            if cfg.timeRules.isEmpty {
                                Text("No rules yet. Add your first time range (e.g. 20:00–24:00 with Rose).")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            } else {
                                VStack(spacing: 0) {
                                    ForEach(cfg.timeRules) { rule in
                                        RuleRow(
                                            rule: rule,
                                            onEdit: { editRule = rule; showAddEdit = true },
                                            onDelete: {
                                                withAnimation {
                                                    cfg.timeRules.removeAll { $0.id == rule.id }
                                                }
                                                applyIfNeeded()
                                            }
                                        )
                                        if rule.id != cfg.timeRules.last?.id {
                                            Divider().opacity(0.08)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)

                    LocalCard {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Image(systemName: "figure.seated.side.right")
                                Text("Break reminder").font(.headline)
                                Spacer()
                                if remSaving { ProgressView().controlSize(.small) }
                            }

                            Toggle("Enable reminder", isOn: $remEnabled)
                                .onChange(of: remEnabled) { _ in
                                    Task { await pushReminder() }
                                }

                            HStack {
                                Text("Remind after")
                                Spacer()
                                Stepper("\(remAfterMin) min",
                                        value: $remAfterMin,
                                        in: 5...240,
                                        step: 5)
                                .onChange(of: remAfterMin) { _ in
                                    // debounce 0.4 s
                                    pendingPushTask?.cancel()
                                    pendingPushTask = Task { [remAfterMin] in
                                        try? await Task.sleep(nanoseconds: 400_000_000)
                                        await pushReminder()
                                    }
                                }
                                .labelsHidden()
                                Text("\(remAfterMin) min").monospacedDigit()
                            }
                            .font(.subheadline)

                            Text("When the light has been on continuously for the set time, the strip blinks 3 times. If no break is taken within 10 minutes, it blinks 5 times.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)

                            if let remError {
                                Text(remError)
                                    .font(.footnote)
                                    .foregroundStyle(.red)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .task { await pullReminder() } // pobierz konfigurację z ESP przy wejściu

                    LocalCard {
                        HStack(spacing: 12) {
                            Text("Current selection").font(.headline)
                            Spacer()
                            if let c = cfg.activeColor() {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(c.swiftUIColor)
                                        .frame(width: 22, height: 22)
                                        .overlay(Circle().stroke(.white.opacity(0.2), lineWidth: 1))
                                    Text(c.hex)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            } else {
                                Text("None")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 16)

                    Spacer(minLength: 28)
                }
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("Configuration")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAddEdit) {
            AddEditRuleSheet(ruleToEdit: $editRule) { newOrEdited in
                if let edited = newOrEdited {
                    if let idx = cfg.timeRules.firstIndex(where: { $0.id == edited.id }) {
                        cfg.timeRules[idx] = edited
                    } else {
                        cfg.timeRules.append(edited)
                    }
                    cfg.timeRules.sort { $0.range.startMinutes < $1.range.startMinutes }
                    applyIfNeeded()
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .onAppear { applyIfNeeded() }
    }

    private func pullReminder() async {
        remSaving = true; remError = nil
        defer { remSaving = false }
        guard let client = DeskLightClient(ip: app.ipAddress) else {
            remError = "Invalid IP"; return
        }
        do {
            // oczekujemy, że /reminder zwraca {enabled, first_min, repeat_min}
            let r = try await client.reminder()
            remEnabled  = r.enabled
            remAfterMin = max(5, min(240, r.first_min))
        } catch {
            remError = "Failed to load reminder."
        }
    }

    private func pushReminder() async {
        remSaving = true; remError = nil
        defer { remSaving = false }
        guard let client = DeskLightClient(ip: app.ipAddress) else {
            remError = "Invalid IP"; return
        }
        do {
            // API z Twojego klienta: setReminder(enabled:afterMin:gapMin:breakResetSec:)
            try await client.setReminder(
                enabled: remEnabled,
                afterMin: remAfterMin,
                gapMin: 10,
                breakResetSec: 60
            )
        } catch {
            remError = "Failed to save reminder."
        }
    }

    private func applyIfNeeded() {
        guard let c = cfg.activeColor(),
              let client = DeskLightClient(ip: app.ipAddress) else { return }
        Task { try? await client.rgb(r: c.r, g: c.g, b: c.b) }
    }
}

private struct RuleRow: View {
    let rule: ScheduleRule
    var onEdit: () -> Void
    var onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(rule.color.swiftUIColor)
                .frame(width: 22, height: 22)
                .overlay(Circle().stroke(.white.opacity(0.25), lineWidth: 1))

            VStack(alignment: .leading, spacing: 2) {
                Text(rule.name).font(.subheadline).bold().lineLimit(1)
                Text(rule.range.label).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }

            Spacer()

            HStack(spacing: 14) {
                Button(action: onEdit) { Image(systemName: "pencil") }
                    .buttonStyle(.plain)
                Button(role: .destructive, action: onDelete) { Image(systemName: "trash") }
                    .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

private struct AddEditRuleSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var ruleToEdit: ScheduleRule?
    var onDone: (ScheduleRule?) -> Void

    @State private var name: String = ""
    @State private var start: Date = Date()
    @State private var end: Date = Date()
    @State private var color: RGBColor = .init(r: 231, g: 60, b: 128) // Rose

    private var editing: Bool { ruleToEdit != nil }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. Evening Rose", text: $name)
                }
                Section("Time range") {
                    DatePicker("Start", selection: $start, displayedComponents: .hourAndMinute)
                    DatePicker("End", selection: $end, displayedComponents: .hourAndMinute)
                    Text("Ranges may cross midnight (e.g., 22:00–06:00).")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Color") {
                    PaletteGrid2Col(selected: $color).listRowInsets(EdgeInsets())
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(editing ? "Edit Rule" : "New Rule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onDone(nil); dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editing ? "Save" : "Add") {
                        onDone(buildRule()); dismiss()
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                if let r = ruleToEdit {
                    name = r.name
                    start = dateFromMinutes(r.range.startMinutes)
                    end   = dateFromMinutes(r.range.endMinutes)
                    color = r.color
                } else {
                    start = dateFromMinutes(20*60)
                    end   = dateFromMinutes(24*60)
                }
            }
        }
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        minutes(from: start) != minutes(from: end)
    }

    private func buildRule() -> ScheduleRule {
        let s = minutes(from: start)
        let e0 = minutes(from: end)
        let e = (e0 == 0 ? 1440 : e0)
        return ScheduleRule(
            id: ruleToEdit?.id ?? UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            range: .init(startMinutes: s, endMinutes: e),
            color: color
        )
    }

    private func minutes(from date: Date) -> Int {
        let cal = Calendar.current
        return cal.component(.hour, from: date) * 60 + cal.component(.minute, from: date)
    }
    private func dateFromMinutes(_ m: Int) -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year,.month,.day], from: Date())
        comps.hour = (m % 1440) / 60
        comps.minute = m % 60
        return cal.date(from: comps) ?? Date()
    }
}

private struct PaletteGrid2Col: View {
    @Binding var selected: RGBColor

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
            ForEach(aestheticPalette, id: \.id) { swatch in
                let rgb = RGBColor(r: swatch.rgb.0, g: swatch.rgb.1, b: swatch.rgb.2)

                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { selected = rgb }
                } label: {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(swatch.swiftUIColor)
                            .frame(width: 22, height: 22)
                            .overlay(Circle().stroke(.white.opacity(0.25), lineWidth: 1))
                        Text(swatch.name)
                            .font(.subheadline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.9)
                        Spacer(minLength: 0)
                        if selected == rgb {
                            Image(systemName: "checkmark.circle.fill").opacity(0.9)
                        }
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
