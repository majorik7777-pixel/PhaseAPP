# Phase - Roadmap (План разработки)

## ✅ Completed (Завершено)

### Iteration 1: MVP - Базовый будильник
**Статус:** ✅ Complete
**Функционал:**
- Базовый будильник на Apple Watch
- CRUD операции с будильниками
- SwiftData для persistence
- UNNotification для срабатывания
- Snooze/Stop функции
- Компактный UI (день недели grid, snooze buttons)

### Iteration 2: iPhone Integration + Fail-Safe
**Статус:** ✅ Complete
**Функционал:**
- 3-Tab Navigation (Главная, Статистика, Настройки)
- Adaptive Dashboard
- WatchConnectivity - real-time синхронизация
- Fail-Safe система (автопереключение при <15% заряда)
- Battery monitoring

---

### Iteration 3: HealthKit Integration - Базовый сбор данных
**Статус:** ✅ Complete
**Функционал:**
- HealthKitManager для чтения фаз сна, пульса, HRV
- Модель SleepSession (SwiftData)
- Onboarding экран для permissions
- Graceful degradation (fallback UI без HealthKit)
- StatisticsView с реальными данными и Sleep Score
- SettingsView с управлением HealthKit

---

## 🚧 In Progress / Next (Текущее / Следующее)

### Iteration 4: Smart Wake-Up - Умное пробуждение
**Приоритет:** HIGH
**Длительность:** 2 недели
**Функционал:**
- SleepPhaseDetector - анализ фаз сна в реальном времени
- SmartWakeUpEngine:
  - Stage 1: мягкая вибрация при легком сне (в окне 10-60 мин)
  - Stage 2: громкий будильник на Hard Deadline
- Настройка Smart Wake Window в UI
- Отключение при низком заряде (<15%)

**Обновления моделей:**
- Alarm: добавить `smartWakeEnabled`, `smartWakeWindow`

---

### Iteration 5: Hard Check - Подтверждение бодрствования
**Приоритет:** MEDIUM
**Длительность:** 1 неделя
**Функционал:**
- MotionTracker (CoreMotion)
- HardCheckManager:
  - Мониторинг движения после Stop
  - Если нет движения X минут → перезапуск будильника
- Настройки Hard Check в UI

**Permissions:**
- CoreMotion: Motion & Fitness

---

### Iteration 6: Surveys - Адаптивная система опросов
**Приоритет:** MEDIUM
**Длительность:** 1-2 недели
**Функционал:**
- Модели: SleepSurvey, HabitTag
- Pre-Sleep Survey (вечер):
  - Физическая усталость, ментальная нагрузка
  - Настроение, привычки (тэги: спорт, кофе, алкоголь, экраны)
- Post-Sleep Survey (утро):
  - Качество сна, сны, отдохнувшесть
- Адаптивные режимы:
  - Immediate (сразу при Stop)
  - Smart Push (15-30 мин с детекцией движения)
  - Convenient (до обеда)
  - Optional (всегда можно пропустить)
- Quick Survey (3 тапа) для Immediate режима

**UI:**
- PreSleepSurveyView
- PostSleepSurveyView
- QuickPostSleepSurveyView
- SurveySettingsView

---

### Iteration 7: Sleep Score + Insights Engine + Consistency Score
**Приоритет:** HIGH
**Длительность:** 2 недели
**Функционал:**
- **SleepScoreCalculator:**
  - Формула: (HRV_norm × 0.4) + (Duration_norm × 0.3) + (DeepRem_ratio × 0.2) + (Consistency × 0.1)
  - HRV Baseline Manager (калибровка 7 дней, rolling 30 дней)
- **SleepInsightsEngine:**
  - Паттерны (лучшие дни недели для сна)
  - Влияние привычек (спорт, кофе → качество сна)
  - Рекомендации по расписанию
  - Только позитивные инсайты!
- **SleepConsistencyCalculator:**
  - Отдельная метрика регулярности
  - Регулярность времени отхода ко сну
  - Постоянство длительности
  - Достаточность сна (7-9ч)
- **HabitCorrelationEngine:**
  - Корреляция тэгов с качеством сна
  - Insights ("Кофе после 16:00 снижает глубокий сон на 20%")

**UI (iPhone):**
- SleepScoreCardView
- InsightsView (новое!)
- ConsistencyScoreCard (новое!)
- SleepHistoryView

---

### Iteration 8: Advanced Visualization - Гипнограмма
**Приоритет:** MEDIUM
**Длительность:** 1-2 недели
**Функционал:**
- HypnogramView - график фаз сна (Swift Charts)
- HeartRateChartView - пульс во время сна
- HRVChartView - HRV график
- SleepSessionDetailView - детальный экран сессии
- Zoom/Pan для графиков

**Технологии:**
- Swift Charts (iOS 16+)

---

### Iteration 9: Power Nap - Дневной сон
**Приоритет:** MEDIUM
**Длительность:** 1 неделя
**Функционал:**
- PowerNapManager:
  - Smart Nap с детекцией фаз
  - Anti-Inertia (будит до глубокого сна)
- Модель PowerNapSession
- PowerNapQuickStartView - preset таймеры (20, 30, 45, 60 мин)

---

### Iteration 10: Виджеты и Расширенные Complications
**Приоритет:** HIGH ⭐
**Длительность:** 1 неделя
**Функционал:**
- **iOS Widgets:**
  - SleepScoreWidget (Smart Stack)
  - QuickPowerNapWidget
- **watchOS Complications (расширенные):**
  - Circular: Time Until Alarm (прогресс-кольцо + оставшееся время)
  - Rectangular: Детальная информация (время будильника + Sleep Score)
  - Inline: Минималистичный ("\u23F0 через 5ч")
  - Corner: Bed Time Countdown ("~8ч до \u23F0")
- Обновление каждую минуту для близких будильников
- Цветовая индикация (зеленый/оранжевый/красный для времени)

---

### Iteration 11: iCloud Sync & Data Export
**Приоритет:** HIGH ⭐
**Длительность:** 1-2 недели
**Функционал:**
- CloudKitSyncManager:
  - Синхронизация SwiftData через CloudKit
  - Conflict resolution (Last Write Wins)
  - Offline mode handling
- DataExporter:
  - Экспорт в CSV/JSON
  - Фильтры по дате, типу данных
- UI: DataSyncView, DataExportView

**Permissions:**
- iCloud: CloudKit

---

### Iteration 12: Morning Routine + Shortcuts + App Intents + Localization
**Приоритет:** HIGH ⭐
**Длительность:** 1-2 недели
**Функционал:**
- **Morning Routine Integration:**
  - Sleep Summary после будильника
  - Daily Tip (случайный совет)
  - Motivational Quote
  - Calendar (первое событие дня) - опционально
  - Кнопка "Начать день" → триггерит Shortcut
- **Siri Shortcuts:**
  - "Поставь будильник на [время]"
  - "Запусти дневной сон на [X] минут"
  - "Как я спал?"
  - "Утренняя рутина"
- **App Intents (iOS 16+):**
  - Spotlight integration
  - Быстрое создание будильника
- **Локализация RU/EN:**
  - String Catalogs
  - Localizable.strings
  - Локализованные цитаты и советы
  - Форматирование дат/времени

**Permissions (опционально):**
- Calendar (для первого события дня)

---

### Iteration 13: Advanced Features - Haptic Time & Notifications
**Приоритет:** LOW
**Длительность:** 1 неделя
**Функционал:**
- HapticTimeManager - вибрация времени при тапе
- SmartNotificationManager:
  - "Пора спать" напоминания
  - "Зарядите устройство" при <30%
- BatteryMonitor - автоотключение Smart Wake при низком заряде

---

### Iteration 14: Polish & Optimization
**Приоритет:** HIGH ⭐
**Длительность:** 1-2 недели
**Функционал:**
- Performance Optimization (Instruments)
- UI/UX Polish (анимации, transitions, haptic feedback)
- Accessibility (VoiceOver, Dynamic Type)
- Error Handling (graceful degradation, retry логика)
- Testing (Unit tests, UI tests, TestFlight beta)

---

## 🔮 Optional / Future (Опционально / Будущее)

### Iteration 15: Social Accountability с Supabase
**Приоритет:** OPTIONAL
**Длительность:** 2-3 недели
**Функционал:**
- Supabase backend (таблицы: users, sleep_streaks, friends, challenges)
- Sleep Streaks (мотивация через стрики)
- Friends Leaderboard
- Challenges (streak, consistency, avg score)
- Privacy controls (пользователь контролирует что шарится)

**⚠️ Требует:**
- Supabase project
- Backend maintenance
- Может быть дорого при масштабировании

**Статус:** Deferred (может не быть реализовано)

---

## 📊 Summary

| Iteration | Приоритет | Статус | Длительность |
|-----------|-----------|--------|--------------|
| 1: MVP | HIGH | ✅ Done | 1-2 недели |
| 2: iPhone + Fail-Safe | HIGH | ✅ Done | 1 неделя |
| 3: HealthKit | HIGH | ✅ Done | 1-2 недели |
| 4: Smart Wake-Up | HIGH | 🔄 Next | 2 недели |
| 5: Hard Check | MEDIUM | 📋 Planned | 1 неделя |
| 6: Surveys | MEDIUM | 📋 Planned | 1-2 недели |
| 7: Sleep Score + Insights | HIGH | 📋 Planned | 2 недели |
| 8: Visualization | MEDIUM | 📋 Planned | 1-2 недели |
| 9: Power Nap | MEDIUM | 📋 Planned | 1 неделя |
| 10: Widgets + Complications ⭐ | HIGH | 📋 Planned | 1 неделя |
| 11: iCloud Sync ⭐ | HIGH | 📋 Planned | 1-2 недели |
| 12: Morning Routine + Shortcuts ⭐ | HIGH | 📋 Planned | 1-2 недели |
| 13: Advanced Features | LOW | 📋 Planned | 1 неделя |
| 14: Polish ⭐ | HIGH | 📋 Planned | 1-2 недели |
| 15: Social (Optional) | OPTIONAL | 🔮 Future | 2-3 недели |

**Total estimated time (без Social):** ~17-23 недели

---

## Примечания

- ⭐ - Приоритетные итерации для полноценного релиза
- Этот документ будет обновляться по мере прогресса
- Можно менять порядок итераций в зависимости от приоритетов

Последнее обновление: 2025-12-24
