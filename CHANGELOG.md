# Phase - Changelog

## [Unreleased]

### Iteration 4: HealthKit Integration (Completed)
- **HealthKitManager** — полный менеджер для работы с HealthKit (чтение фаз сна, пульса, HRV)
- **SleepSession** — модель для хранения сессий сна в SwiftData
- **SleepSessionManager** — CRUD операции для сессий сна
- **HealthKitOnboardingView** — онбординг с запросом разрешений HealthKit
- **HealthKitFallbackCard** — карточка мотивации для включения HealthKit в Dashboard
- **Dashboard интеграция** — проверка статуса HealthKit и отображение FallbackCard

### Iteration 2: iPhone Integration + Fail-Safe (Completed)
- **WatchConnectivityManager** — синхронизация будильников между iPhone и Watch
- **FailSafeManager** — резервное срабатывание при низком заряде Watch
- **Cascade notifications** — 5 уведомлений с интервалом 30 сек для надёжности
- **Smart Alarm Session** — WKExtendedRuntimeSession для вибрации на Watch

### Iteration 1: MVP (Completed)
- **Alarm model** — модель будильника с Smart Wake, повторами, snooze
- **DashboardView** — главный экран с карточками будильников
- **AlarmDetailView** — настройка будильника
- **AlarmScheduler** — планирование уведомлений
- **Watch App** — приложение для Apple Watch с AlarmRingingView

### Design Improvements (Completed)
- Swipe-to-delete для будильников
- Haptic feedback на всех интерактивных элементах
- Button/Card анимации (scale, spring)
- Premium typography

### Notifications & Focus Mode (Completed)
- **NotificationsSettingsView** — статус разрешений в настройках
- Time Sensitive notifications
- Инструкции по настройке режима "Сон"

---

### Iteration 5: Smart Wake-Up (Completed)
- **SleepPhaseDetector** — детекция фаз сна по пульсу и HRV в реальном времени
- **SmartWakeUpEngine** — двухэтапная система пробуждения (Stage 1: мягкая вибрация, Stage 2: громкий будильник)
- Baseline calculation за 7 дней
- Проверка батареи (отключение при < 15%)
- Confidence level для детекции фаз

### Iteration 6: Hard Check (Completed)
- **MotionTracker** — CoreMotion интеграция для детекции движения и шагов
- **HardCheckManager** — управление проверкой пробуждения с таймаутом
- Перезапуск будильника если нет движения X минут
- Cascade уведомлений при неудаче
- **HardCheckSettingsRow** — настройки в iOS Settings (вкл/выкл, таймаут 1-15 мин)
- Интеграция в AlarmRingingView (iOS + watchOS)

### Iteration 7: Surveys (Completed)
- **PreSleepSurveyView** — вечерний опрос (физ. усталость, ментальная нагрузка, настроение, привычки)
- **PostSleepSurveyView** — утренний опрос (качество сна, отдохнувшесть, сны, заметки)
- **QuickPostSleepSurveyView** — быстрый 1-тап опрос с emoji рейтингом
- **SurveySettingsView** — настройки режимов опроса (immediate, smart push, convenient)
- **SurveyManager** — управление таймингом и доставкой опросов
- Интеграция в Dashboard (кнопка "Опрос")
- Интеграция в AlarmRingingView (trigger при остановке будильника)
- Watch + iPhone UI с 3-шаговым flow

### Iteration 8: Sleep Score + Insights (Completed)
- **SleepScoreCalculator** — расчёт оценки сна по взвешенной формуле (HRV 35% + Duration 25% + Deep+REM 25% + Consistency 15%)
- **HRVBaselineManager** — калибровка базового HRV (7 дней начальная, 30 дней скользящее среднее)
- **SleepConsistencyCalculator** — оценка регулярности сна по стандартному отклонению времени
- **SleepInsightsEngine** — генерация позитивных инсайтов, трендов и персонализированных советов
- **SleepScoreCardView** — карточка с круговым индикатором и раскрывающейся детализацией
- **InsightsView** — экран инсайтов с ConsistencyScoreCard, HRVBaselineCard, советами
- **SleepHistoryView** — история сна с фильтром по периоду, статистикой и мини-гипнограммой
- Интеграция в StatisticsView с навигацией

### Iteration 9: Visualization (Completed)
- **SleepDetailProvider** — сервис для получения детальных данных из HealthKit (фазы, пульс, HRV)
- **HypnogramView** — гипнограмма с Swift Charts (RectangleMark, цветовое кодирование фаз)
- **HeartRateChartView** — график пульса с LineMark и AreaMark, интерактивный выбор
- **HRVChartView** — график HRV с baseline линией и трендовым индикатором
- **SleepSessionDetailView** — детальный экран сессии с гипнограммой, графиками, статистикой
- Интерактивный выбор точек на графиках (DragGesture)
- Навигация из истории сна к деталям сессии
- Навигация из статистики к детальному просмотру

---

## Plans

### Iteration 11.5: Live Activity + Dynamic Island
- PhaseActivityAttributes — модель для Live Activity
- PhaseLiveActivityView — UI для Lock Screen и Dynamic Island
- LiveActivityManager — управление жизненным циклом Activity
