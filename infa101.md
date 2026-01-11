# infa101

**Project Role:** Senior iOS & WatchOS Engineer.**Goal:** Create a "Smart Alarm" app with a Watch-First architecture.**Stack:** Swift, SwiftUI, Combine, HealthKit, UserNotifications, WatchConnectivity, ActivityKit (Live Activities).
**Core Architecture:**
1. **Watch App (Master):** Runs an active HKWorkoutSession to stay alive all night. Monitors sensors. Wakes the user up via haptics/sound.
2. **iOS App (Backup):** Schedules "Safety Net" local notifications in case the Watch dies. Shows Live Activities.

**1\. Project Setup & Permissions (Info.plist & Capabilities)**

**Instructions**:
* Enable HealthKit capability (Background delivery enabled).
* Enable Background Modes for Watch: **Workout Processing**.
* Add NSHealthShareUsageDescription and NSHealthUpdateUsageDescription (Reason: "To monitor sleep phases and wake you up optimally").
* Add WCSession logic to AppDelegate (iOS) and ExtensionDelegate (Watch) to handle connectivity.

⠀**2. WatchOS Implementation (The "Brain")
Class:** WatchAlarmManager**Logic:**
1. **Session Management:**
   * Use HKWorkoutSession with HKWorkoutConfiguration set to .mindAndBody or .other to keep the app running in the background all night.
   * **Battery Optimization:** Implement a polling mechanism.
     * *Deep Night:* Check time/status every 10 minutes.
     * *Smart Window (30 mins before alarm):* Increase sensor polling rate to detect light sleep.
2. **Sleep View (UI):**
   * Create a SleepModeView that is pure black (Color.black) to save OLED battery.
   * Show only the current time in dimmed gray.
   * **Interaction:** Disable simple tap gestures.
3. **Alarm Trigger:**
   * When the alarm fires:
     * Play Sound: Use WKInterfaceDevice.current().play(.success) repeatedly or an AVAudioPlayer loop.
     * **Haptics:** Use WKHapticType.retry (strong vibration) in a loop.
4. **Stop Mechanism (UX):**
   * Implement **two** stop methods (configurable):
     * *Method A:* Long Press (3 seconds) on a "STOP" button with a circular progress animation.
     * *Method B:* Require Digital Crown rotation to unlock the button.
   * On "Stop": End HKWorkoutSession, invalidate timers, send "ALARM_STOPPED" message to iPhone via WCSession.

⠀**3. iOS Implementation (The "Backup")
Class:** PhoneAlarmManager**Logic:**
1. **Optimistic Backup Scheduling:**
   * When the user taps "Start Sleep" (on Watch or Phone), immediately schedule a **Cascade of Local Notifications** at the exact alarm time (e.g., 07:00 AM).
   * **The Cascade:** Schedule 5 separate notifications at: 07:00:00, 07:00:30, 07:01:00, 07:01:30, 07:02:00.
   * **Sound:** Use a custom sound file (e.g., alarm_melody.caf, duration ~29s).
   * **Category:** Use interruptionLevel = .timeSensitive.
2. **Live Activity:**
   * Start a Live Activity showing "Sleep Mode Active" -> Change to "ALARM RINGING" at 07:00.
3. **Auto-Cleanup:**
   * If the app is opened OR the Watch sends the "ALARM_STOPPED" signal:
   * Call UNUserNotificationCenter.current().removeAllPendingNotificationRequests() immediately to cancel the rest of the cascade.
   * Call removeAllDeliveredNotifications() to clear the lock screen.
4. **Onboarding & Settings:**
   * Add a warning view: "Please disable Silent Mode/Mute. Ensure Focus Mode allows notifications from this app." (Note: Do not mention a physical switch, use generic "Silent Mode" wording).

⠀**4. Synchronization (WatchConnectivity)
Logic:**
* Phone sends "START_SLEEP" -> Watch starts HKWorkoutSession.
* Watch detects wake-up -> Watch sends "STOP_BACKUP" -> Phone cancels pending notifications.
* **Fail-Safe:** If Phone does NOT receive "STOP_BACKUP" (e.g., Watch died), the scheduled notifications will fire automatically at 07:00.

⠀
**Task for AI:** Generate the Swift code structure for this architecture.
1. Create the WatchAlarmManager (Singleton) with HKWorkoutSession logic.
2. Create the PhoneAlarmManager with the "Cascade Notification" logic.
3. Create the SwiftUI View for Watch (SleepView) with the Long-Press to stop gesture.

#### 5. Technical Constraints & Specifics (CRITICAL)

**A. Audio Configuration (WatchOS & iOS):**
* **Format:** Use `.caf` (Core Audio Format) or `.wav` with Linear PCM encoding for zero-latency looping. Do not use `.mp3` for looping alarms to avoid gaps.
* **WatchOS Session:** Before playing sound on Watch, configure `AVAudioSession`:
  * Category: `.playback`
  * Mode: `.default`
  * Policy: `.longFormAudio` (to ensure it plays through the speaker and continues in background).
  * Activate the session immediately when the alarm triggers.

**B. Interactive Notifications (iOS):**
* Define a `UNNotificationCategory` with identifier `"ALARM_CATEGORY"`.
* Add a custom Action: "STOP_ACTION" (Title: "Stop Alarm", Options: `.foreground`).
* Register this category in `AppDelegate`/`AppAdapter`.
* Handle the action in `userNotificationCenter(_:didReceive:withCompletionHandler:)`: if user taps "Stop", invalidate timers and clear pending notifications.

**C. App Lifecycle (Cleanup):**
* Use SwiftUI `Environment(\.scenePhase)` in the main `App` struct.
* **Logic:** `.onChange(of: scenePhase)` -> if `newPhase == .active`, immediately call `PhoneAlarmManager.shared.stopAlarm()` (this clears the cascade of notifications).
* *Reasoning:* If the user unlocks the phone and opens the app manually, the alarm must stop immediately without extra taps.

**D. WCSession Reliability:**
* Use `WCSession.default.sendMessage` (not `transferUserInfo`) for the "STOP" signal for immediate delivery.
* Wrap it in a `isReachable` check. If not reachable, rely on the user handling the backup alarm on the phone manually.
