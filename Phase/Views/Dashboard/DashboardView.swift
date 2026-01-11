import SwiftUI
import SwiftData
import PhaseShared
import HealthKit

struct DashboardView: View {
    @Query(sort: \Alarm.time) private var alarms: [Alarm]
    @Query private var userSettings: [UserSettings]
    @Environment(\.modelContext) private var modelContext
    @Environment(HealthKitManager.self) private var healthKitManager
    @EnvironmentObject private var watchConnectivity: WatchConnectivityManager
    @StateObject private var failSafe = FailSafeManager.shared
    @State private var showingCreateAlarm = false
    @State private var showingPowerNap = false
    @State private var showingSurveyPicker = false
    @State private var showingPreSleepSurvey = false
    @State private var showingPostSleepSurvey = false
    @State private var addButtonPressed = false
    @State private var hasAppeared = false
    @State private var alarmToEdit: Alarm?
    @State private var showDeleteConfirmation = false
    @State private var alarmToDelete: Alarm?
    @State private var showDebugAlert = false
    @State private var debugMessage = ""
    @State private var hasHealthKitAccess = false

    private var settings: UserSettings? {
        userSettings.first
    }

    var nextAlarm: Alarm? {
        alarms.filter { $0.isEnabled }
            .sorted { ($0.nextOccurrence() ?? .distantFuture) < ($1.nextOccurrence() ?? .distantFuture) }
            .first
    }

    var otherAlarms: [Alarm] {
        alarms.filter { $0.id != nextAlarm?.id }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Header
                HStack {
                    Text("Будильники")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.white)

                    Spacer()

                    // Watch battery indicator (separate)
                    WatchBatteryIndicator(connectivity: watchConnectivity)

                    // Add button with press animation
                    Button {
                        showingCreateAlarm = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.black)
                            .frame(width: 36, height: 36)
                            .background(Color.orange)
                            .clipShape(Circle())
                            .shadow(color: .orange.opacity(0.4), radius: 8, x: 0, y: 4)
                            .scaleEffect(addButtonPressed ? 0.9 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.impact(flexibility: .soft), trigger: showingCreateAlarm)
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { _ in
                                withAnimation(.easeInOut(duration: 0.1)) {
                                    addButtonPressed = true
                                }
                            }
                            .onEnded { _ in
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    addButtonPressed = false
                                }
                            }
                    )
                }
                .padding(.top, 8)

                // Fail-Safe warning (если активен)
                if failSafe.isFailSafeActive {
                    FailSafeBanner(reason: failSafe.failSafeReason ?? "Unknown")
                        .transition(.asymmetric(
                            insertion: .move(edge: .top).combined(with: .opacity),
                            removal: .opacity
                        ))
                }

                // Main alarm card
                if let alarm = nextAlarm {
                    NextAlarmCard(
                        alarm: alarm,
                        modelContext: modelContext,
                        onTap: { alarmToEdit = alarm },
                        onDelete: {
                            alarmToDelete = alarm
                            showDeleteConfirmation = true
                        }
                    )
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.95).combined(with: .opacity),
                        removal: .opacity
                    ))
                    .opacity(hasAppeared ? 1 : 0)
                    .offset(y: hasAppeared ? 0 : 20)
                } else {
                    NoAlarmCard()
                        .opacity(hasAppeared ? 1 : 0)
                        .offset(y: hasAppeared ? 0 : 20)
                }

                // Quick actions
                QuickActionsRow(showingPowerNap: $showingPowerNap, showingSurvey: $showingSurveyPicker)
                    .opacity(hasAppeared ? 1 : 0)
                    .offset(y: hasAppeared ? 0 : 20)

                // HealthKit Fallback Card (if not authorized)
                if !hasHealthKitAccess && healthKitManager.isHealthKitAvailable {
                    HealthKitFallbackCard(onEnableAccess: requestHealthKitAccess)
                        .opacity(hasAppeared ? 1 : 0)
                        .offset(y: hasAppeared ? 0 : 20)
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.95).combined(with: .opacity),
                            removal: .opacity
                        ))
                }

                // Other alarms
                if !otherAlarms.isEmpty {
                    OtherAlarmsSection(alarms: otherAlarms, modelContext: modelContext)
                        .opacity(hasAppeared ? 1 : 0)
                        .offset(y: hasAppeared ? 0 : 20)
                }
            }
            .padding(.horizontal, 16)
            .animation(.spring(response: 0.7, dampingFraction: 0.72), value: nextAlarm?.id)
        }
        .background(Color.black)
        .sheet(isPresented: $showingCreateAlarm) {
            AlarmCreateSheet()
        }
        .sheet(isPresented: $showingPowerNap) {
            PowerNapSheet(modelContext: modelContext)
        }
        .sheet(isPresented: $showingSurveyPicker) {
            SurveyPickerSheet(
                showingPreSleep: $showingPreSleepSurvey,
                showingPostSleep: $showingPostSleepSurvey
            )
            .presentationDetents([.height(250)])
        }
        .sheet(isPresented: $showingPreSleepSurvey) {
            PreSleepSurveyView()
        }
        .sheet(isPresented: $showingPostSleepSurvey) {
            PostSleepSurveyView()
        }
        .sheet(item: $alarmToEdit) { alarm in
            AlarmEditSheet(alarm: alarm, modelContext: modelContext)
        }
        .confirmationDialog(
            "Удалить будильник?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Удалить", role: .destructive) {
                if let alarm = alarmToDelete {
                    deleteAlarm(alarm)
                }
            }
            Button("Отмена", role: .cancel) {
                alarmToDelete = nil
            }
        } message: {
            if let alarm = alarmToDelete {
                Text("Будильник на \(alarm.time, format: .dateTime.hour().minute()) будет удалён")
            }
        }
        .task {
            // Настройка контекстов
            watchConnectivity.setModelContext(modelContext)
            failSafe.setModelContext(modelContext)

            // Создаём настройки если нет
            ensureSettingsExist()

            // Проверяем доступ к HealthKit
            checkHealthKitAccess()

            // Синхронизация с часами в фоне
            Task.detached {
                await MainActor.run {
                    watchConnectivity.syncAllAlarms(alarms)
                    watchConnectivity.requestBatteryStatus()

                    if let settings = userSettings.first {
                        watchConnectivity.syncTimeFormat(use24Hour: settings.use24HourFormat)
                    }
                }
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.75).delay(0.1)) {
                hasAppeared = true
            }
        }
        .onChange(of: watchConnectivity.watchBatteryLevel) { oldValue, newValue in
            failSafe.checkFailSafeConditions(watchBattery: newValue)
        }
        .alert("Debug", isPresented: $showDebugAlert) {
            Button("OK") { }
        } message: {
            Text(debugMessage)
        }
        .preferredColorScheme(.dark)
    }

    private func deleteAlarm(_ alarm: Alarm) {
        // Сохраняем копию до удаления
        let alarmCopy = alarm

        // Удаляем из UI
        withAnimation(.spring(response: 0.5, dampingFraction: 0.72)) {
            modelContext.delete(alarm)
            try? modelContext.save()
        }
        alarmToDelete = nil

        // Отменяем уведомления
        Task {
            await AlarmScheduler.shared.cancelAlarm(alarmCopy)
        }

        // Синхронизация с часами
        WatchConnectivityManager.shared.syncAlarm(alarmCopy, action: .deleted)
    }

    private func ensureSettingsExist() {
        if userSettings.isEmpty {
            let newSettings = UserSettings(
                use24HourFormat: UserSettings.systemUses24HourFormat
            )
            modelContext.insert(newSettings)
            try? modelContext.save()
        }
    }

    private func checkHealthKitAccess() {
        healthKitManager.checkAuthorizationStatus()
        hasHealthKitAccess = healthKitManager.authorizationStatus == .sharingAuthorized
    }

    private func requestHealthKitAccess() {
        Task {
            do {
                try await healthKitManager.requestAuthorization()
                await MainActor.run {
                    checkHealthKitAccess()
                }
            } catch {
                print("❌ Failed to request HealthKit access: \(error)")
            }
        }
    }
}

// MARK: - Watch Battery Indicator

struct WatchBatteryIndicator: View {
    @ObservedObject var connectivity: WatchConnectivityManager

    var hasBatteryData: Bool {
        connectivity.watchBatteryLevel >= 0
    }

    var batteryPercent: Int {
        guard hasBatteryData else { return 0 }
        return Int(connectivity.watchBatteryLevel * 100)
    }

    var batteryIcon: String {
        guard hasBatteryData else { return "battery.100" }
        let level = connectivity.watchBatteryLevel
        if level > 0.75 { return "battery.100" }
        if level > 0.5 { return "battery.75" }
        if level > 0.25 { return "battery.50" }
        if level > 0.1 { return "battery.25" }
        return "battery.0"
    }

    var batteryColor: Color {
        guard hasBatteryData else { return .gray }
        if connectivity.watchBatteryLevel <= 0.15 { return .red }
        if connectivity.watchBatteryLevel <= 0.3 { return .orange }
        return .green
    }

    var statusText: String {
        if !connectivity.isPaired {
            return "Нет часов"
        } else if !connectivity.isReachable {
            return "Не в сети"
        } else if hasBatteryData {
            return "\(batteryPercent)%"
        } else {
            return "..."
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "applewatch")
                .font(.system(size: 14))
                .foregroundColor(connectivity.isPaired ? .white : .gray)

            if connectivity.isPaired {
                // Watch is paired - show battery if available
                if hasBatteryData {
                    Image(systemName: batteryIcon)
                        .font(.system(size: 12))
                        .foregroundColor(batteryColor)

                    Text("\(batteryPercent)%")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                } else {
                    // No battery data yet (app not opened on watch)
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.green)
                }
            } else {
                // Not paired
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.1))
        .clipShape(Capsule())
        .onTapGesture {
            // Request battery status on tap
            if connectivity.isReachable {
                connectivity.requestBatteryStatus()
            }
        }
    }
}

// MARK: - Next Alarm Card

struct NextAlarmCard: View {
    @Bindable var alarm: Alarm
    let modelContext: ModelContext
    let onTap: () -> Void
    let onDelete: () -> Void
    @State private var offset: CGFloat = 0
    @State private var isDragging = false
    private let deleteThreshold: CGFloat = -80

    var timeUntilAlarm: String {
        guard let nextTime = alarm.nextOccurrence() else { return "" }
        let interval = nextTime.timeIntervalSince(Date())
        if interval <= 0 { return "Сейчас" }

        let hours = Int(interval) / 3600
        let minutes = (Int(interval) % 3600) / 60

        if hours > 0 {
            return "Через \(hours) ч \(minutes) мин"
        } else {
            return "Через \(minutes) мин"
        }
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            // Delete background
            HStack {
                Spacer()
                Button {
                    onDelete()
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 22))
                        Text("Удалить")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(.white)
                    .frame(width: 80, height: 100)
                    .background(Color.red)
                    .cornerRadius(16)
                }
                .buttonStyle(.plain)
                .opacity(offset < -20 ? 1 : 0)
                .animation(.easeOut(duration: 0.2), value: offset)
            }
            .padding(.trailing, 8)

            // Main content
            VStack(alignment: .leading, spacing: 12) {
                // Header: Label + Toggle
                HStack {
                    Text(alarm.label.isEmpty ? "Будильник" : alarm.label)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white.opacity(0.7))
                        .tracking(0.3)

                    Spacer()

                    Toggle("", isOn: $alarm.isEnabled)
                        .labelsHidden()
                        .tint(.orange)
                        .sensoryFeedback(.selection, trigger: alarm.isEnabled)
                        .onChange(of: alarm.isEnabled) { oldValue, newValue in
                            try? modelContext.save()
                            let alarmCopy = alarm
                            Task {
                                if newValue {
                                    try? await AlarmScheduler.shared.scheduleAlarm(alarmCopy)
                                } else {
                                    await AlarmScheduler.shared.cancelAlarm(alarmCopy)
                                }
                            }
                            WatchConnectivityManager.shared.syncAlarm(alarm, action: .updated)
                        }
                }

                // Tappable content area (excludes toggle)
                VStack(alignment: .leading, spacing: 12) {
                    // Time with rounded design
                    Text(alarm.time, format: .dateTime.hour().minute())
                        .font(.system(size: 64, weight: .light, design: .rounded))
                        .foregroundColor(alarm.isEnabled ? .white : .white.opacity(0.4))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: alarm.time)

                    // Time until alarm + Smart Wake
                    HStack(spacing: 12) {
                        HStack(spacing: 6) {
                            Image(systemName: "hourglass")
                                .font(.system(size: 12))
                                .foregroundColor(.orange)
                                .symbolEffect(.pulse, options: .repeating, value: alarm.isEnabled)

                            Text(timeUntilAlarm)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.white.opacity(0.7))
                                .contentTransition(.numericText())
                        }

                        if alarm.smartWakeEnabled {
                            HStack(spacing: 4) {
                                Image(systemName: "sunrise.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(.orange)

                                Text("\(alarm.smartWakeWindow) мин")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.orange)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.orange.opacity(0.15))
                            .clipShape(Capsule())
                        }
                    }

                    // Hint for editing
                    HStack(spacing: 6) {
                        Image(systemName: "hand.tap.fill")
                            .font(.system(size: 12))
                            .foregroundColor(.orange.opacity(0.6))

                        Text("Нажмите для редактирования")
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.4))
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    if !isDragging && offset == 0 {
                        onTap()
                    } else if offset < 0 {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                            offset = 0
                        }
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.1), Color.white.opacity(0.05)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
            .offset(x: offset)
            .gesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { value in
                        isDragging = true
                        let translation = value.translation.width
                        if translation < 0 {
                            offset = max(translation, -100)
                        } else if offset < 0 {
                            offset = min(0, offset + translation)
                        }
                    }
                    .onEnded { value in
                        isDragging = false
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                            if offset < deleteThreshold {
                                offset = -90
                            } else {
                                offset = 0
                            }
                        }
                    }
            )
        }
    }
}

// MARK: - No Alarm Card

struct NoAlarmCard: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "alarm")
                .font(.system(size: 48))
                .foregroundColor(.white.opacity(0.3))

            Text("Нет активных будильников")
                .font(.system(size: 17))
                .foregroundColor(.white.opacity(0.5))

            Text("Нажмите + чтобы создать")
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.3))
        }
        .padding(40)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.08))
        )
    }
}

// MARK: - Quick Actions Row

struct QuickActionsRow: View {
    @Binding var showingPowerNap: Bool
    @Binding var showingSurvey: Bool

    var body: some View {
        HStack(spacing: 12) {
            QuickActionButton(
                icon: "moon.fill",
                title: "Дневной сон",
                action: {
                    showingPowerNap = true
                }
            )

            QuickActionButton(
                icon: "list.clipboard.fill",
                title: "Опрос",
                action: {
                    showingSurvey = true
                }
            )
        }
    }
}

struct QuickActionButton: View {
    let icon: String
    let title: String
    let action: () -> Void
    @State private var isPressed = false

    var body: some View {
        Button {
            action()
        } label: {
            VStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 24))
                    .foregroundColor(.white)
                    .symbolEffect(.bounce, value: isPressed)

                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
                    .tracking(0.2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.white.opacity(0.05), lineWidth: 1)
            )
            .scaleEffect(isPressed ? 0.95 : 1.0)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: isPressed)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !isPressed else { return }
                    withAnimation(.easeInOut(duration: 0.1)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                        isPressed = false
                    }
                }
        )
    }
}

// MARK: - Other Alarms Section

struct OtherAlarmsSection: View {
    let alarms: [Alarm]
    let modelContext: ModelContext
    @State private var alarmToEdit: Alarm?
    @State private var alarmToDelete: Alarm?
    @State private var showDeleteConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ОСТАЛЬНЫЕ")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.5))
                .tracking(0.5)
                .padding(.leading, 4)

            VStack(spacing: 8) {
                ForEach(alarms) { alarm in
                    OtherAlarmRow(
                        alarm: alarm,
                        modelContext: modelContext,
                        onTap: { alarmToEdit = alarm },
                        onDelete: {
                            alarmToDelete = alarm
                            showDeleteConfirmation = true
                        }
                    )
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.95).combined(with: .opacity),
                        removal: .scale(scale: 0.9).combined(with: .opacity)
                    ))
                }
            }
            .padding(.bottom, 20)
        }
        .sheet(item: $alarmToEdit) { alarm in
            AlarmEditSheet(alarm: alarm, modelContext: modelContext)
        }
        .confirmationDialog(
            "Удалить будильник?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Удалить", role: .destructive) {
                if let alarm = alarmToDelete {
                    deleteAlarm(alarm)
                }
            }
            Button("Отмена", role: .cancel) {
                alarmToDelete = nil
            }
        } message: {
            if let alarm = alarmToDelete {
                Text("Будильник на \(alarm.time, format: .dateTime.hour().minute()) будет удалён")
            }
        }
    }

    private func deleteAlarm(_ alarm: Alarm) {
        // Сохраняем копию до удаления
        let alarmCopy = alarm

        // Удаляем из UI
        withAnimation(.spring(response: 0.5, dampingFraction: 0.72)) {
            modelContext.delete(alarm)
            try? modelContext.save()
        }
        alarmToDelete = nil

        // Отменяем уведомления
        Task {
            await AlarmScheduler.shared.cancelAlarm(alarmCopy)
        }

        // Синхронизация с часами
        WatchConnectivityManager.shared.syncAlarm(alarmCopy, action: .deleted)
    }
}

struct OtherAlarmRow: View {
    @Bindable var alarm: Alarm
    let modelContext: ModelContext
    let onTap: () -> Void
    let onDelete: () -> Void
    @State private var offset: CGFloat = 0
    @State private var isDragging = false
    private let deleteThreshold: CGFloat = -80

    var repeatText: String {
        if alarm.repeatDays.isEmpty {
            return "Один раз"
        } else if alarm.repeatDays.count == 7 {
            return "Каждый день"
        } else if alarm.repeatDays == [0, 1, 2, 3, 4] {
            return "Будни"
        } else if alarm.repeatDays == [5, 6] {
            return "Выходные"
        } else {
            let dayNames = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
            return alarm.repeatDays.sorted().map { dayNames[$0] }.joined(separator: ", ")
        }
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            // Delete background
            HStack {
                Spacer()
                Button {
                    onDelete()
                } label: {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.white)
                        .frame(width: 60, height: 60)
                        .background(Color.red)
                        .cornerRadius(12)
                }
                .buttonStyle(.plain)
                .opacity(offset < -20 ? 1 : 0)
                .animation(.easeOut(duration: 0.2), value: offset)
            }
            .padding(.trailing, 8)

            // Main content
            HStack {
                // Tappable content area (excludes toggle)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(alarm.time, format: .dateTime.hour().minute())
                            .font(.system(size: 32, weight: .light, design: .rounded))
                            .foregroundColor(alarm.isEnabled ? .white : .white.opacity(0.4))
                            .monospacedDigit()
                            .contentTransition(.numericText())

                        if alarm.smartWakeEnabled {
                            Image(systemName: "sunrise.fill")
                                .font(.system(size: 14))
                                .foregroundColor(.orange)
                        }
                    }

                    Text(alarm.label.isEmpty ? repeatText : "\(alarm.label) • \(repeatText)")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.5))
                        .tracking(0.2)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    if !isDragging && offset == 0 {
                        onTap()
                    } else if offset < 0 {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                            offset = 0
                        }
                    }
                }

                Spacer()

                Toggle("", isOn: $alarm.isEnabled)
                    .labelsHidden()
                    .tint(.orange)
                    .sensoryFeedback(.selection, trigger: alarm.isEnabled)
                    .onChange(of: alarm.isEnabled) { oldValue, newValue in
                        try? modelContext.save()
                        let alarmCopy = alarm
                        Task {
                            if newValue {
                                try? await AlarmScheduler.shared.scheduleAlarm(alarmCopy)
                            } else {
                                await AlarmScheduler.shared.cancelAlarm(alarmCopy)
                            }
                        }
                        WatchConnectivityManager.shared.syncAlarm(alarm, action: .updated)
                    }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.white.opacity(0.05), lineWidth: 1)
            )
            .offset(x: offset)
            .gesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { value in
                        isDragging = true
                        let translation = value.translation.width
                        if translation < 0 {
                            offset = max(translation, -100)
                        } else if offset < 0 {
                            offset = min(0, offset + translation)
                        }
                    }
                    .onEnded { value in
                        isDragging = false
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                            if offset < deleteThreshold {
                                offset = -80
                            } else {
                                offset = 0
                            }
                        }
                    }
            )
        }
    }
}

// MARK: - Fail-Safe Banner

struct FailSafeBanner: View {
    let reason: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)
                .font(.system(size: 20))

            VStack(alignment: .leading, spacing: 2) {
                Text("Fail-Safe активирован")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.orange)

                Text("iPhone управляет будильниками")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.6))
            }

            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.orange.opacity(0.15))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.orange.opacity(0.3), lineWidth: 1)
                )
        )
    }
}

// MARK: - Alarm Create Sheet

struct AlarmCreateSheet: View {
    @Query(sort: \Alarm.time) private var alarms: [Alarm]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTime = Date()
    @State private var label = ""
    @State private var repeatDays: [Int] = []
    @State private var snoozeInterval: Int = 5
    @State private var showDebugAlert = false
    @State private var debugMessage = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    DatePicker("", selection: $selectedTime, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                        .labelsHidden()

                    VStack(alignment: .leading, spacing: 20) {
                        // Label
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Название")
                                .font(.headline)
                                .foregroundColor(.white)

                            TextField("Будильник", text: $label)
                                .textFieldStyle(.roundedBorder)
                        }

                        // Days selection with presets
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Повтор")
                                .font(.headline)
                                .foregroundColor(.white)

                            // Quick presets
                            HStack(spacing: 8) {
                                QuickPresetButton(
                                    title: "Каждый день",
                                    isSelected: repeatDays.count == 7,
                                    action: { repeatDays = [0, 1, 2, 3, 4, 5, 6] }
                                )
                                QuickPresetButton(
                                    title: "Будни",
                                    isSelected: repeatDays.sorted() == [0, 1, 2, 3, 4],
                                    action: { repeatDays = [0, 1, 2, 3, 4] }
                                )
                                QuickPresetButton(
                                    title: "Один раз",
                                    isSelected: repeatDays.isEmpty,
                                    action: { repeatDays = [] }
                                )
                            }

                            // Individual days
                            HStack(spacing: 8) {
                                ForEach(0..<7, id: \.self) { day in
                                    DayButton(day: day, isSelected: repeatDays.contains(day)) {
                                        if repeatDays.contains(day) {
                                            repeatDays.removeAll { $0 == day }
                                        } else {
                                            repeatDays.append(day)
                                        }
                                    }
                                }
                            }
                        }

                        // Snooze interval
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Отложить на")
                                .font(.headline)
                                .foregroundColor(.white)

                            HStack(spacing: 8) {
                                ForEach([1, 5, 10, 15], id: \.self) { minutes in
                                    SnoozeButton(
                                        minutes: minutes,
                                        isSelected: snoozeInterval == minutes,
                                        action: { snoozeInterval = minutes }
                                    )
                                }
                            }
                        }
                    }
                    .padding(.horizontal)

                    Spacer(minLength: 20)

                    CreateAlarmButton {
                        createAlarm()
                    }
                    .padding(.horizontal)
                    .padding(.bottom)
                }
                .padding(.top)
            }
            .background(Color.black)
            .navigationTitle("Новый будильник")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Отмена") {
                        dismiss()
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .alert("Debug", isPresented: $showDebugAlert) {
            Button("OK") { }
        } message: {
            Text(debugMessage)
        }
        .onAppear {
            print("📋 [iOS] AlarmCreateSheet appeared")
            print("   Initial alarms count: \(alarms.count)")
            alarms.forEach { alarm in
                print("   - \(alarm.label) at \(alarm.time.formatted(date: .omitted, time: .shortened))")
            }
        }
    }

    private func createAlarm() {
        print("🆕 [iOS] Creating new alarm...")
        print("   Time: \(selectedTime)")
        print("   Label: \(label)")
        print("   Repeat days: \(repeatDays.sorted())")
        print("   Snooze: \(snoozeInterval) min")

        let alarm = Alarm(
            time: selectedTime,
            isEnabled: true,
            label: label,
            repeatDays: repeatDays.sorted(),
            snoozeInterval: snoozeInterval
        )

        print("📝 Inserting alarm into modelContext...")
        modelContext.insert(alarm)

        var saveResult = ""
        do {
            try modelContext.save()
            print("✅ Alarm saved to SwiftData successfully!")
            print("   Alarm ID: \(alarm.id)")

            // Verify alarm was actually saved by fetching it back
            let savedAlarmId = alarm.id
            let verifyDescriptor = FetchDescriptor<Alarm>(
                predicate: #Predicate { $0.id == savedAlarmId }
            )
            let fetchedAlarms = try modelContext.fetch(verifyDescriptor)
            print("   Verification: Found \(fetchedAlarms.count) alarms with this ID")

            // Fetch ALL alarms to see what's in database
            let allAlarmsDescriptor = FetchDescriptor<Alarm>()
            let allFetchedAlarms = try modelContext.fetch(allAlarmsDescriptor)
            print("   Database contains \(allFetchedAlarms.count) total alarms")
            allFetchedAlarms.forEach { a in
                print("     - \(a.label) at \(a.time.formatted(date: .omitted, time: .shortened))")
            }

            print("   @Query alarms count: \(alarms.count)")

            // Wait a bit for @Query to update
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                print("   @Query alarms count AFTER delay: \(alarms.count)")
                saveResult = "✅ Saved!\nDB: \(allFetchedAlarms.count), Query: \(alarms.count)"
                debugMessage = saveResult
                showDebugAlert = true
            }
        } catch {
            print("❌ Failed to save alarm: \(error)")
            saveResult = "❌ Error: \(error.localizedDescription)"
            debugMessage = saveResult
            showDebugAlert = true
        }

        Task {
            do {
                try await AlarmScheduler.shared.scheduleAlarm(alarm)
                print("✅ Successfully scheduled alarm notification")
            } catch {
                print("❌ Error scheduling alarm: \(error)")
            }
        }

        print("📤 Syncing alarm to Watch...")
        WatchConnectivityManager.shared.syncAlarm(alarm, action: .created)

        print("🔚 Dismissing create alarm sheet after delay")
        // Dismiss after user sees debug alert
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            dismiss()
        }
    }
}

struct DayButton: View {
    let day: Int
    let isSelected: Bool
    let action: () -> Void

    private let dayNames = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    var body: some View {
        Button(action: action) {
            Text(dayNames[day])
                .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                .foregroundColor(isSelected ? .black : .primary)
                .frame(width: 40, height: 40)
                .background(isSelected ? Color.orange : Color.gray.opacity(0.2))
                .clipShape(Circle())
                .scaleEffect(isSelected ? 1.05 : 1.0)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
    }
}

struct CreateAlarmButton: View {
    let action: () -> Void
    @State private var isPressed = false
    @State private var didTap = false

    var body: some View {
        Button {
            didTap.toggle()
            action()
        } label: {
            Text("Создать будильник")
                .font(.headline)
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.orange)
                .cornerRadius(12)
                .shadow(color: .orange.opacity(0.3), radius: 10, x: 0, y: 5)
                .scaleEffect(isPressed ? 0.96 : 1.0)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: didTap)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !isPressed else { return }
                    withAnimation(.easeInOut(duration: 0.1)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                        isPressed = false
                    }
                }
        )
    }
}

// MARK: - Alarm Edit Sheet

struct AlarmEditSheet: View {
    @Bindable var alarm: Alarm
    let modelContext: ModelContext
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTime: Date
    @State private var label: String
    @State private var repeatDays: [Int]
    @State private var snoozeInterval: Int
    @State private var showDeleteConfirmation = false

    init(alarm: Alarm, modelContext: ModelContext) {
        self.alarm = alarm
        self.modelContext = modelContext
        _selectedTime = State(initialValue: alarm.time)
        _label = State(initialValue: alarm.label)
        _repeatDays = State(initialValue: alarm.repeatDays)
        _snoozeInterval = State(initialValue: alarm.snoozeInterval)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Time picker
                    DatePicker("", selection: $selectedTime, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                        .labelsHidden()

                    VStack(alignment: .leading, spacing: 16) {
                        // Label
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Название")
                                .font(.headline)
                                .foregroundColor(.white)

                            TextField("Будильник", text: $label)
                                .textFieldStyle(.roundedBorder)
                        }

                        // Days selection
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Повтор")
                                .font(.headline)
                                .foregroundColor(.white)

                            // Quick presets
                            HStack(spacing: 8) {
                                QuickPresetButton(
                                    title: "Каждый день",
                                    isSelected: repeatDays.count == 7,
                                    action: { repeatDays = [0, 1, 2, 3, 4, 5, 6] }
                                )
                                QuickPresetButton(
                                    title: "Будни",
                                    isSelected: repeatDays.sorted() == [0, 1, 2, 3, 4],
                                    action: { repeatDays = [0, 1, 2, 3, 4] }
                                )
                                QuickPresetButton(
                                    title: "Один раз",
                                    isSelected: repeatDays.isEmpty,
                                    action: { repeatDays = [] }
                                )
                            }

                            // Individual days
                            HStack(spacing: 8) {
                                ForEach(0..<7, id: \.self) { day in
                                    DayButton(day: day, isSelected: repeatDays.contains(day)) {
                                        if repeatDays.contains(day) {
                                            repeatDays.removeAll { $0 == day }
                                        } else {
                                            repeatDays.append(day)
                                        }
                                    }
                                }
                            }
                        }

                        // Snooze interval
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Отложить на")
                                .font(.headline)
                                .foregroundColor(.white)

                            HStack(spacing: 8) {
                                ForEach([1, 5, 10, 15], id: \.self) { minutes in
                                    SnoozeButton(
                                        minutes: minutes,
                                        isSelected: snoozeInterval == minutes,
                                        action: { snoozeInterval = minutes }
                                    )
                                }
                            }
                        }
                    }
                    .padding(.horizontal)

                    Spacer(minLength: 20)

                    // Save button
                    Button {
                        saveChanges()
                    } label: {
                        Text("Сохранить")
                            .font(.headline)
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.orange)
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal)

                    // Delete button
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Text("Удалить будильник")
                            .font(.headline)
                            .foregroundColor(.red)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.red.opacity(0.15))
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal)
                    .padding(.bottom)
                }
                .padding(.top)
            }
            .background(Color.black)
            .navigationTitle("Редактировать")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Отмена") {
                        dismiss()
                    }
                }
            }
            .confirmationDialog(
                "Удалить будильник?",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Удалить", role: .destructive) {
                    deleteAlarm()
                }
                Button("Отмена", role: .cancel) {}
            } message: {
                Text("Будильник на \(alarm.time, format: .dateTime.hour().minute()) будет удалён")
            }
        }
        .preferredColorScheme(.dark)
    }

    private func saveChanges() {
        alarm.time = selectedTime
        alarm.label = label
        alarm.repeatDays = repeatDays.sorted()
        alarm.snoozeInterval = snoozeInterval
        alarm.updatedAt = Date()

        try? modelContext.save()

        let alarmCopy = alarm
        Task {
            if alarmCopy.isEnabled {
                try? await AlarmScheduler.shared.scheduleAlarm(alarmCopy)
            }
        }

        WatchConnectivityManager.shared.syncAlarm(alarm, action: .updated)
        dismiss()
    }

    private func deleteAlarm() {
        // Сохраняем копию до удаления
        let alarmCopy = alarm

        // Удаляем из базы и закрываем sheet
        modelContext.delete(alarm)
        try? modelContext.save()
        dismiss()

        // Отменяем уведомления
        Task {
            await AlarmScheduler.shared.cancelAlarm(alarmCopy)
        }

        // Синхронизация с часами
        WatchConnectivityManager.shared.syncAlarm(alarmCopy, action: .deleted)
    }
}

struct QuickPresetButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                .foregroundColor(isSelected ? .black : .white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isSelected ? Color.orange : Color.white.opacity(0.1))
                .cornerRadius(8)
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
    }
}

struct SnoozeButton: View {
    let minutes: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("\(minutes) мин")
                .font(.system(size: 14, weight: isSelected ? .semibold : .medium))
                .foregroundColor(isSelected ? .black : .white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(isSelected ? Color.orange : Color.white.opacity(0.1))
                .cornerRadius(10)
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
    }
}

// MARK: - Power Nap Sheet

struct PowerNapSheet: View {
    let modelContext: ModelContext
    @Environment(\.dismiss) private var dismiss
    @State private var selectedDuration: Int = 20

    private let durations = [15, 20, 30, 45, 60, 90]

    var wakeUpTime: Date {
        Date().addingTimeInterval(TimeInterval(selectedDuration * 60))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // Icon
                Image(systemName: "moon.zzz.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.orange)
                    .padding(.top, 20)

                // Title
                Text("Дневной сон")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)

                Text("Выберите продолжительность")
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.6))

                // Duration buttons
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 12) {
                    ForEach(durations, id: \.self) { duration in
                        DurationButton(
                            duration: duration,
                            isSelected: selectedDuration == duration,
                            action: { selectedDuration = duration }
                        )
                    }
                }
                .padding(.horizontal)

                // Wake up time
                VStack(spacing: 8) {
                    Text("Проснётесь в")
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.5))

                    Text(wakeUpTime, format: .dateTime.hour().minute())
                        .font(.system(size: 42, weight: .light))
                        .foregroundColor(.white)
                        .monospacedDigit()
                }
                .padding(.top, 8)

                Spacer()

                // Start button with haptic
                StartNapButton {
                    startPowerNap()
                }
                .padding(.horizontal)
                .padding(.bottom)
            }
            .background(Color.black)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white.opacity(0.6))
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.1))
                            .clipShape(Circle())
                    }
                }
            }
            .toolbarBackground(Color.black, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    private func startPowerNap() {
        // Create a one-time alarm for power nap
        let alarm = Alarm(
            time: wakeUpTime,
            isEnabled: true,
            label: "Дневной сон",
            repeatDays: [],
            snoozeInterval: 5
        )
        modelContext.insert(alarm)
        try? modelContext.save()
        Task {
            try? await AlarmScheduler.shared.scheduleAlarm(alarm)
        }
        WatchConnectivityManager.shared.syncAlarm(alarm, action: .created)
        dismiss()
    }
}

struct StartNapButton: View {
    let action: () -> Void
    @State private var isPressed = false
    @State private var didTap = false

    var body: some View {
        Button {
            didTap.toggle()
            action()
        } label: {
            Text("Начать")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.orange)
                .cornerRadius(14)
                .shadow(color: .orange.opacity(0.4), radius: 12, x: 0, y: 6)
                .scaleEffect(isPressed ? 0.96 : 1.0)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: didTap)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !isPressed else { return }
                    withAnimation(.easeInOut(duration: 0.1)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                        isPressed = false
                    }
                }
        )
    }
}

struct DurationButton: View {
    let duration: Int
    let isSelected: Bool
    let action: () -> Void
    @State private var isPressed = false

    var durationText: String {
        if duration >= 60 {
            let hours = duration / 60
            let mins = duration % 60
            if mins == 0 {
                return "\(hours) ч"
            }
            return "\(hours) ч \(mins) м"
        }
        return "\(duration) мин"
    }

    var body: some View {
        Button {
            action()
        } label: {
            Text(durationText)
                .font(.system(size: 15, weight: isSelected ? .semibold : .medium))
                .foregroundColor(isSelected ? .black : .white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isSelected ? Color.orange : Color.white.opacity(0.1))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(isSelected ? Color.orange : Color.white.opacity(0.05), lineWidth: 1)
                )
                .scaleEffect(isPressed ? 0.95 : (isSelected ? 1.02 : 1.0))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !isPressed else { return }
                    withAnimation(.easeInOut(duration: 0.1)) {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                        isPressed = false
                    }
                }
        )
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
    }
}

// MARK: - HealthKit Fallback Card

struct HealthKitFallbackCard: View {
    let onEnableAccess: () -> Void
    @State private var isPressed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(Color.orange.opacity(0.15))
                        .frame(width: 36, height: 36)

                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.orange)
                }

                Text("Разблокируйте Smart Features")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
            }

            // Benefits
            VStack(alignment: .leading, spacing: 10) {
                HealthKitBenefitRow(icon: "sunrise.fill", text: "Пробуждение в лёгкой фазе сна")
                HealthKitBenefitRow(icon: "chart.line.uptrend.xyaxis", text: "Анализ качества сна")
                HealthKitBenefitRow(icon: "heart.fill", text: "Мониторинг пульса и HRV")
            }

            // Action button
            Button(action: onEnableAccess) {
                HStack {
                    Image(systemName: "heart.text.square.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Включить Smart Features")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.orange)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .scaleEffect(isPressed ? 0.97 : 1.0)
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.impact(flexibility: .soft), trigger: isPressed)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        withAnimation(.easeInOut(duration: 0.1)) {
                            isPressed = true
                        }
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                            isPressed = false
                        }
                    }
            )

            // Privacy note
            Text("Данные хранятся локально и защищены")
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.4))
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.orange.opacity(0.3), lineWidth: 1)
                )
        )
    }
}

struct HealthKitBenefitRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.orange)
                .frame(width: 20)

            Text(text)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.7))
        }
    }
}

// MARK: - Survey Picker Sheet

struct SurveyPickerSheet: View {
    @Binding var showingPreSleep: Bool
    @Binding var showingPostSleep: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("Выберите опрос")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.top, 8)

                // Evening survey button
                Button {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        showingPreSleep = true
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "moon.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.orange)
                            .frame(width: 40)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Вечерний опрос")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                            Text("Перед сном")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.5))
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white.opacity(0.4))
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(Color.white.opacity(0.08))
                    )
                }
                .buttonStyle(.plain)

                // Morning survey button
                Button {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        showingPostSleep = true
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 20))
                            .foregroundColor(.yellow)
                            .frame(width: 40)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Утренний опрос")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                            Text("После пробуждения")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.5))
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white.opacity(0.4))
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(Color.white.opacity(0.08))
                    )
                }
                .buttonStyle(.plain)

                Spacer()
            }
            .padding(.horizontal, 20)
            .background(Color.black.ignoresSafeArea())
        }
        .preferredColorScheme(.dark)
    }
}

#Preview {
    DashboardView()
        .modelContainer(for: [Alarm.self, UserSettings.self], inMemory: true)
        .environmentObject(WatchConnectivityManager.shared)
        .environment(HealthKitManager())
}
