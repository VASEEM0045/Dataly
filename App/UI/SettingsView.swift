import SwiftUI

struct SettingsView: View {
    @ObservedObject var engine: UsageTrackerEngine
    @Environment(\.presentationMode) private var presentationMode

    @State private var carrierName: String = ""
    @State private var planLimitText: String = ""
    @State private var resetDay: Int = 1
    @State private var cycleUsedText: String = ""
    @State private var initialCycleUsedText: String = ""
    @State private var showResetConfirmation = false

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Mobile Plan")) {
                    HStack {
                        Text("Carrier / Label")
                        Spacer()
                        TextField("Mobile Plan", text: $carrierName)
                            .multilineTextAlignment(.trailing)
                    }

                    HStack {
                        Text("Monthly Cap (GB)")
                        Spacer()
                        TextField("20", text: $planLimitText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                    }

                    Picker("Billing Reset Day", selection: $resetDay) {
                        ForEach(1...31, id: \.self) { day in
                            Text("Day \(day)").tag(day)
                        }
                    }
                }

                Section(
                    header: Text("Cycle Starting Balance"),
                    footer: Text("iOS does not share cellular usage recorded before Dataly was installed. Enter your current cycle cellular total (from iOS Settings > Cellular) to align Remaining Data.")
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
                    if let firstDate = engine.state.firstRecordedDate {
                        HStack {
                            Text("Tracking Since")
                            Spacer()
                            Text(dateFormatter.string(from: firstDate))
                                .foregroundColor(.secondary)
                        }
                    }
                    HStack {
                        Text("Last Sampled")
                        Spacer()
                        Text(dateFormatter.string(from: engine.lastUpdated))
                            .foregroundColor(.secondary)
                    }
                }

                Section(
                    header: Text("Privacy & Data"),
                    footer: Text("All measurements stay strictly on your iPhone. No servers, accounts, or analytics. Pace projections are explicitly labelled as estimated forecasts.")
                ) {
                    Button {
                        showResetConfirmation = true
                    } label: {
                        Text("Reset Recorded History")
                            .foregroundColor(DatalyTheme.dangerRed)
                    }
                }
            }
            .navigationTitle("Plan & Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveAndDismiss()
                    }
                }
            }
            .alert(isPresented: $showResetConfirmation) {
                Alert(
                    title: Text("Reset Recorded History?"),
                    message: Text("This clears all hourly and daily usage history stored on this device and starts a fresh baseline from right now."),
                    primaryButton: .destructive(Text("Reset")) {
                        engine.resetRecordedData()
                        loadCurrentValues()
                    },
                    secondaryButton: .cancel()
                )
            }
            .onAppear(perform: loadCurrentValues)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func loadCurrentValues() {
        let s = engine.state.settings
        carrierName = s.carrierName
        planLimitText = s.planLimitGB > 0 ? cleanDecimal(s.planLimitGB) : "0"
        resetDay = s.resetDay

        let currentTotalGB = Double(engine.planSummary.totalCellularBytes) / DataUnits.bytesPerGB
        let formatted = currentTotalGB > 0 ? String(format: "%.2f", currentTotalGB) : "0"
        cycleUsedText = formatted
        initialCycleUsedText = formatted
    }

    private func saveAndDismiss() {
        let parsedLimit = Double(planLimitText.replacingOccurrences(of: ",", with: ".")) ?? engine.state.settings.planLimitGB
        let manualCycleGB: Double?
        if cycleUsedText != initialCycleUsedText {
            manualCycleGB = Double(cycleUsedText.replacingOccurrences(of: ",", with: ".")) ?? 0
        } else {
            manualCycleGB = nil
        }

        engine.saveSettings(
            carrierName: carrierName,
            planLimitGB: max(0, parsedLimit),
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

    private var dateFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }
}
