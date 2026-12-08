import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

struct SettingsView: View {
    @ObservedObject var engine: UsageTrackerEngine
    @Environment(\.presentationMode) private var presentationMode
    @Environment(\.datalyPalette) private var palette

    @State private var showJSONExporter = false
    @State private var showCSVExporter = false
    @State private var showBackupImporter = false
    @State private var jsonDocument: DatalyBackupDocument?
    @State private var csvDocument: DatalyCSVDocument?
    @State private var alertMessage: String?

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Plan & Usage")) {
                    NavigationLink(destination: PlanSetupView(engine: engine)) {
                        HStack {
                            iconBadge("simcard.fill", color: palette.cellularAccent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Add / Edit Data Plan")
                                    .font(.system(size: 15, weight: .semibold))
                                Text(planSubtitle)
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    NavigationLink(destination: UsedHistoryView(engine: engine)) {
                        HStack {
                            iconBadge("clock.arrow.circlepath", color: palette.wifiAccent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Used Data History")
                                    .font(.system(size: 15, weight: .semibold))
                                Text("\(engine.advancedAnalytics.dailyHistory.count) recorded day(s)")
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    NavigationLink(destination: NotificationSettingsView(engine: engine)) {
                        HStack {
                            iconBadge("bell.badge.fill", color: palette.warningAccent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Notifications")
                                    .font(.system(size: 15, weight: .semibold))
                                Text(engine.state.settings.notifications.enabled ? "Threshold & pace alerts on" : "Alerts off")
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                Section(header: Text("Appearance & Themes")) {
                    Picker("Color Mode", selection: Binding(
                        get: { engine.state.settings.appearanceMode },
                        set: { engine.updateAppearance($0) }
                    )) {
                        ForEach(AppearanceMode.allCases, id: \.self) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())

                    ForEach(AppThemeStyle.allCases, id: \.self) { theme in
                        let themePalette = DatalyPalette.forStyle(theme)
                        Button {
                            engine.updateTheme(theme)
                        } label: {
                            HStack(spacing: 12) {
                                HStack(spacing: 3) {
                                    Circle().fill(themePalette.cellularAccent).frame(width: 12, height: 12)
                                    Circle().fill(themePalette.wifiAccent).frame(width: 12, height: 12)
                                    Circle().fill(themePalette.projectionAccent).frame(width: 12, height: 12)
                                }
                                Text(theme.title)
                                    .foregroundColor(.primary)
                                Spacer()
                                if engine.state.settings.themeStyle == theme {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(themePalette.cellularAccent)
                                }
                            }
                        }
                    }
                }

                Section(
                    header: Text("Backup & Restore"),
                    footer: Text("Export a full JSON backup before reinstalling or uninstalling Dataly so you can restore all recorded history and plan settings.")
                ) {
                    Button {
                        do {
                            let data = try engine.exportBackupJSON()
                            jsonDocument = DatalyBackupDocument(data: data)
                            showJSONExporter = true
                        } catch {
                            alertMessage = "Failed to prepare backup: \(error.localizedDescription)"
                        }
                    } label: {
                        HStack {
                            iconBadge("square.and.arrow.up.fill", color: palette.projectionAccent)
                            Text("Export Backup (.json)")
                                .foregroundColor(.primary)
                        }
                    }

                    Button {
                        csvDocument = DatalyCSVDocument(text: engine.exportUsageCSV())
                        showCSVExporter = true
                    } label: {
                        HStack {
                            iconBadge("tablecells.fill", color: palette.wifiAccent)
                            Text("Export Usage Summary (.csv)")
                                .foregroundColor(.primary)
                        }
                    }

                    Button {
                        showBackupImporter = true
                    } label: {
                        HStack {
                            iconBadge("square.and.arrow.down.fill", color: palette.cellularAccent)
                            Text("Restore from Backup (.json)")
                                .foregroundColor(.primary)
                        }
                    }
                }

                Section(
                    header: Text("Privacy"),
                    footer: Text("All measurements stay strictly on your iPhone. No servers, accounts, or analytics. Projections are explicitly labelled as estimated.")
                ) {
                    HStack {
                        Text("Last Sampled")
                        Spacer()
                        Text(dateFormatter.string(from: engine.lastUpdated))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
            }
            .background(
                Group {
                    Color.clear
                        .fileExporter(
                            isPresented: $showJSONExporter,
                            document: jsonDocument,
                            contentType: .json,
                            defaultFilename: "Dataly-Backup"
                        ) { result in
                            switch result {
                            case .success:
                                alertMessage = "Backup exported successfully."
                            case .failure(let error):
                                alertMessage = "Export failed: \(error.localizedDescription)"
                            }
                        }

                    Color.clear
                        .fileExporter(
                            isPresented: $showCSVExporter,
                            document: csvDocument,
                            contentType: .commaSeparatedText,
                            defaultFilename: "Dataly-Usage-History"
                        ) { result in
                            switch result {
                            case .success:
                                alertMessage = "CSV summary exported successfully."
                            case .failure(let error):
                                alertMessage = "CSV export failed: \(error.localizedDescription)"
                            }
                        }

                    Color.clear
                        .fileImporter(
                            isPresented: $showBackupImporter,
                            allowedContentTypes: [.json],
                            allowsMultipleSelection: false
                        ) { result in
                            switch result {
                            case .success(let urls):
                                guard let url = urls.first else { return }
                                let needsSecurityScope = url.startAccessingSecurityScopedResource()
                                defer {
                                    if needsSecurityScope { url.stopAccessingSecurityScopedResource() }
                                }
                                do {
                                    let data = try Data(contentsOf: url)
                                    try engine.restoreBackup(from: data)
                                    alertMessage = "Backup restored successfully."
                                } catch {
                                    alertMessage = "Could not restore backup: \(error.localizedDescription)"
                                }
                            case .failure(let error):
                                alertMessage = "Import failed: \(error.localizedDescription)"
                            }
                        }
                }
            )
            .alert(isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Alert(
                    title: Text("Backup & Restore"),
                    message: Text(alertMessage ?? ""),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private var planSubtitle: String {
        let s = engine.state.settings
        if s.planLimitGB > 0 {
            return "\(s.carrierName) · \(DataUnits.formatGB(s.planLimitGB).combined) · Day \(s.resetDay)"
        }
        return "\(s.carrierName) · Unlimited · Day \(s.resetDay)"
    }

    private func iconBadge(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: 28, height: 28)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(color))
    }

    private var dateFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }
}

// MARK: - 1. Add / Edit Data Plan

struct PlanSetupView: View {
    @ObservedObject var engine: UsageTrackerEngine
    @Environment(\.presentationMode) private var presentationMode

    @State private var carrierName: String = ""
    @State private var isUnlimited: Bool = false
    @State private var planLimitText: String = ""
    @State private var resetDay: Int = 1
    @State private var cycleUsedText: String = ""
    @State private var initialCycleUsedText: String = ""

    var body: some View {
        Form {
            Section(header: Text("Plan Details")) {
                HStack {
                    Text("Carrier / Label")
                    Spacer()
                    TextField("Mobile Plan", text: $carrierName)
                        .multilineTextAlignment(.trailing)
                }

                Toggle("Unlimited Data (No Cap)", isOn: $isUnlimited)

                if !isUnlimited {
                    HStack {
                        Text("Monthly Cap (GB)")
                        Spacer()
                        TextField("20", text: $planLimitText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                    }
                }

                Picker("Billing Reset Day", selection: $resetDay) {
                    ForEach(1...31, id: \.self) { day in
                        Text("Day \(day)").tag(day)
                    }
                }
            }

            Section(
                header: Text("Cycle Starting Balance"),
                footer: Text("Optional: enter your current cycle cellular total (from iOS Settings > Cellular) if you installed Dataly mid-cycle.")
            ) {
                HStack {
                    Text("Cycle Used So Far (GB)")
                    Spacer()
                    TextField("0.0", text: $cycleUsedText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                }
            }

            Section {
                Button("Save Plan") {
                    saveAndClose()
                }
                .font(.system(size: 16, weight: .semibold))
            }
        }
        .navigationTitle("Add / Edit Plan")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
    }

    private func load() {
        let s = engine.state.settings
        carrierName = s.carrierName
        isUnlimited = s.planLimitGB <= 0
        planLimitText = s.planLimitGB > 0 ? cleanDecimal(s.planLimitGB) : "20"
        resetDay = s.resetDay

        let currentTotalGB = Double(engine.planSummary.totalCellularBytes) / DataUnits.bytesPerGB
        let formatted = currentTotalGB > 0 ? String(format: "%.2f", currentTotalGB) : "0"
        cycleUsedText = formatted
        initialCycleUsedText = formatted
    }

    private func saveAndClose() {
        let limitGB: Double
        if isUnlimited {
            limitGB = 0
        } else {
            limitGB = max(0.1, Double(planLimitText.replacingOccurrences(of: ",", with: ".")) ?? 20.0)
        }

        let manualCycleGB: Double?
        if cycleUsedText != initialCycleUsedText {
            manualCycleGB = Double(cycleUsedText.replacingOccurrences(of: ",", with: ".")) ?? 0
        } else {
            manualCycleGB = nil
        }

        engine.saveSettings(
            carrierName: carrierName,
            planLimitGB: limitGB,
            resetDay: resetDay,
            manualCycleUsedGB: manualCycleGB
        )
        presentationMode.wrappedValue.dismiss()
    }

    private func cleanDecimal(_ value: Double) -> String {
        if value.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", value)
        }
        return String(format: "%.1f", value)
    }
}

// MARK: - 2. Used Data History

struct UsedHistoryView: View {
    @ObservedObject var engine: UsageTrackerEngine
    @Environment(\.datalyPalette) private var palette
    @State private var filter: UsageFilter = .all
    @State private var showResetConfirmation = false

    private var dateFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }

    var body: some View {
        List {
            Section(header: Text("Filter")) {
                Picker("Filter", selection: $filter) {
                    ForEach(UsageFilter.allCases, id: \.self) { opt in
                        Text(opt.title).tag(opt)
                    }
                }
                .pickerStyle(SegmentedPickerStyle())
            }

            Section(header: Text("Daily Usage Log")) {
                let entries = engine.advancedAnalytics.dailyHistory
                if entries.isEmpty {
                    Text("No daily usage recorded yet.")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(entries) { entry in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(dateFormatter.string(from: entry.date))
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                HStack(spacing: 8) {
                                    Text("Mobile \(DataUnits.format(entry.cellularBytes).combined)")
                                        .foregroundColor(palette.cellularAccent)
                                    Text("Wi-Fi \(DataUnits.format(entry.wifiBytes).combined)")
                                        .foregroundColor(palette.wifiAccent)
                                }
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text(DataUnits.format(entry.bytes(for: filter)).combined)
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                if entry.hasCatchUpGap {
                                    Text("Catch-up")
                                        .font(.system(size: 10, weight: .medium, design: .rounded))
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            Section(header: Text("Live OS Counters (Since Last Reboot)")) {
                HStack {
                    Text("Mobile (pdp_ip)")
                    Spacer()
                    Text(DataUnits.format(engine.state.latestSinceBootCellularBytes).combined)
                        .foregroundColor(.secondary)
                }
                HStack {
                    Text("Wi-Fi (en0)")
                    Spacer()
                    Text(DataUnits.format(engine.state.latestSinceBootWifiBytes).combined)
                        .foregroundColor(.secondary)
                }
            }

            Section {
                Button {
                    showResetConfirmation = true
                } label: {
                    Text("Clear Recorded History")
                        .foregroundColor(palette.dangerAccent)
                }
            }
        }
        .navigationTitle("Used Data History")
        .navigationBarTitleDisplayMode(.inline)
        .alert(isPresented: $showResetConfirmation) {
            Alert(
                title: Text("Clear Recorded History?"),
                message: Text("This deletes all recorded hourly and daily logs on this device and starts fresh from now."),
                primaryButton: .destructive(Text("Clear")) {
                    engine.resetRecordedData()
                },
                secondaryButton: .cancel()
            )
        }
    }
}

// MARK: - 3. Notifications

struct NotificationSettingsView: View {
    @ObservedObject var engine: UsageTrackerEngine
    @State private var prefs: NotificationPreferences = .default
    @State private var dailyLimitText: String = "0"
    @State private var permissionText: String = "Checking..."

    var body: some View {
        Form {
            Section(
                header: Text("Local Usage Alerts"),
                footer: Text("Notifications are evaluated and delivered locally on your iPhone without any server.")
            ) {
                Toggle("Enable Alerts", isOn: Binding(
                    get: { prefs.enabled },
                    set: { newValue in
                        if newValue {
                            LocalNotificationManager.requestAuthorization { granted in
                                prefs.enabled = granted
                                permissionText = granted ? "Authorized" : "Denied in iOS Settings"
                                engine.updateNotifications(prefs)
                            }
                        } else {
                            prefs.enabled = false
                            engine.updateNotifications(prefs)
                        }
                    }
                ))

                HStack {
                    Text("iOS Permission")
                    Spacer()
                    Text(permissionText)
                        .foregroundColor(.secondary)
                }
            }

            if prefs.enabled {
                Section(header: Text("Monthly Plan Thresholds")) {
                    Toggle("80% of Monthly Plan", isOn: $prefs.threshold80Enabled)
                    Toggle("90% of Monthly Plan", isOn: $prefs.threshold90Enabled)
                    Toggle("100% Limit Reached", isOn: $prefs.threshold100Enabled)
                    Toggle("Above Pace Projection Warning", isOn: $prefs.paceAlertEnabled)
                }

                Section(
                    header: Text("Daily Mobile Limit"),
                    footer: Text("Set to 0 to disable daily mobile data alerts.")
                ) {
                    HStack {
                        Text("Daily Alert (GB)")
                        Spacer()
                        TextField("0", text: $dailyLimitText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }
                }

                Section {
                    Button("Save Notification Rules") {
                        prefs.dailyCellularLimitGB = max(0, Double(dailyLimitText.replacingOccurrences(of: ",", with: ".")) ?? 0)
                        engine.updateNotifications(prefs)
                    }
                    .font(.system(size: 16, weight: .semibold))
                }
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
        .onChange(of: prefs.threshold80Enabled) { _ in engine.updateNotifications(prefs) }
        .onChange(of: prefs.threshold90Enabled) { _ in engine.updateNotifications(prefs) }
        .onChange(of: prefs.threshold100Enabled) { _ in engine.updateNotifications(prefs) }
        .onChange(of: prefs.paceAlertEnabled) { _ in engine.updateNotifications(prefs) }
    }

    private func load() {
        prefs = engine.state.settings.notifications
        dailyLimitText = prefs.dailyCellularLimitGB > 0 ? String(format: "%.1f", prefs.dailyCellularLimitGB) : "0"
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                switch settings.authorizationStatus {
                case .authorized, .provisional, .ephemeral:
                    permissionText = "Authorized"
                case .denied:
                    permissionText = "Denied in iOS Settings"
                case .notDetermined:
                    permissionText = "Not requested"
                @unknown default:
                    permissionText = "Unknown"
                }
            }
        }
    }
}
