import SwiftUI
import SwiftData
import PhaseShared

struct MainTabView: View {
    @State private var selectedTab = 0
    @State private var showQuickSurvey = false
    @AppStorage("diaryTabEnabled") private var diaryTabEnabled = true
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var notificationHandler: NotificationHandler

    var body: some View {
        TabView(selection: $selectedTab) {
            DashboardView()
                .tabItem {
                    Label("Сон", systemImage: "moon.fill")
                }
                .tag(0)

            StatisticsView()
                .tabItem {
                    Label("Статистика", systemImage: "chart.bar.fill")
                }
                .tag(1)

            if diaryTabEnabled {
                SleepDiaryView()
                    .tabItem {
                        Label("Дневник", systemImage: "book.fill")
                    }
                    .tag(2)
            }

            SettingsView()
                .tabItem {
                    Label("Настройки", systemImage: "gearshape.fill")
                }
                .tag(diaryTabEnabled ? 3 : 2)
        }
        .tint(.orange)
        .fullScreenCover(isPresented: $notificationHandler.showAlarmRinging) {
            if let alarm = notificationHandler.currentAlarm {
                AlarmRingingView(alarm: alarm)
                    .environmentObject(notificationHandler)
            }
        }
        .fullScreenCover(isPresented: $showQuickSurvey) {
            QuickPostSleepSurveyView()
        }
        .onChange(of: notificationHandler.showAlarmRinging) { oldValue, newValue in
            // When alarm screen is dismissed, check if we should show survey
            if oldValue == true && newValue == false {
                // Small delay to let the alarm screen dismiss first
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    if SurveyManager.shared.shouldShowQuickSurvey {
                        showQuickSurvey = true
                    }
                }
            }
        }
        .task {
            // Set model context for notification handler
            notificationHandler.setModelContext(modelContext)
        }
    }
}

#Preview {
    MainTabView()
        .modelContainer(for: [Alarm.self, UserSettings.self, SleepSession.self], inMemory: true)
        .environment(HealthKitManager())
}
