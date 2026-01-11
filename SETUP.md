# Phase - Настройка проекта (Iteration 1: MVP)

## ✅ Что уже создано

### 1. PhaseShared Swift Package
Расположение: `/Users/maksimem/Documents/xcode/Phase/PhaseShared/`

**Структура:**
```
PhaseShared/
├── Package.swift
└── Sources/
    ├── Models/
    │   ├── Alarm.swift           # Модель будильника
    │   └── UserSettings.swift    # Настройки пользователя
    └── Services/
        ├── AlarmManager.swift    # CRUD операции с будильниками
        └── AlarmScheduler.swift  # Планирование уведомлений
```

### 2. Apple Watch App
**5 экранов:**
- `AlarmListView.swift` - Список будильников
- `AlarmRowView.swift` - Строка будильника в списке
- `AlarmCreateView.swift` - Создание будильника
- `AlarmDetailView.swift` - Редактирование будильника
- `AlarmRingingView.swift` - Звонящий будильник (с Snooze и Stop)

### 3. iPhone App
- `ContentView.swift` - Placeholder UI (показывает будильники из Watch)

---

## 🔧 Как добавить PhaseShared в Xcode

### Шаг 1: Откройте проект
```bash
open Phase.xcodeproj
```

### Шаг 2: Добавьте Local Package

1. В Xcode, выберите проект **Phase** в Project Navigator
2. Выберите таргет **Phase** (iOS app)
3. Перейдите на вкладку **General**
4. Прокрутите вниз до **Frameworks, Libraries, and Embedded Content**
5. Нажмите **+** → **Add Other...** → **Add Local...**
6. Выберите папку `PhaseShared` (расположена в корне проекта)
7. Нажмите **Add Package**
8. В появившемся диалоге выберите **PhaseShared** и нажмите **Add Package**

### Шаг 3: Добавьте PhaseShared к Watch App

Повторите Шаг 2 для таргета **PhaseWatch Watch App**:

1. Выберите таргет **PhaseWatch Watch App**
2. **General** → **Frameworks, Libraries, and Embedded Content**
3. Нажмите **+** → **Add Other...** → **Add Local...**
4. Выберите `PhaseShared`
5. **Add Package** → выберите **PhaseShared** → **Add Package**

### Шаг 4: Добавьте Push Notifications Capability

**Для iOS app (Phase):**
1. Выберите таргет **Phase**
2. **Signing & Capabilities**
3. Нажмите **+ Capability**
4. Выберите **Push Notifications**

**Для Watch app (PhaseWatch Watch App):**
1. Выберите таргет **PhaseWatch Watch App**
2. **Signing & Capabilities**
3. Нажмите **+ Capability**
4. Выберите **Push Notifications**

### Шаг 5: Соберите проект

1. Выберите схему **PhaseWatch Watch App** в Xcode
2. Выберите симулятор Apple Watch (например, Apple Watch Series 9 (45mm))
3. Нажмите **Cmd+B** для сборки
4. Нажмите **Cmd+R** для запуска

---

## 🧪 Тестирование Iteration 1

После запуска на симуляторе Apple Watch, проверьте:

### ✅ Базовые функции
- [ ] Создание будильника (кнопка "+")
- [ ] Будильник появляется в списке
- [ ] Toggle включения/выключения работает
- [ ] Редактирование будильника (тап на будильник)
- [ ] Удаление будильника (swipe left)
- [ ] Будильник срабатывает в нужное время (notification)

### ✅ Snooze и Stop
- [ ] Кнопка "Отложить" откладывает будильник
- [ ] Долгое нажатие на "Выключить" (3 сек) останавливает будильник
- [ ] Прогресс-бар заполняется при удержании

### ✅ Repeat Days
- [ ] Можно выбрать дни недели
- [ ] Будильник повторяется в выбранные дни
- [ ] "Каждый день" показывается если выбраны все 7 дней
- [ ] "Будни" показывается если выбраны Пн-Пт

### ✅ iPhone App
- [ ] Открыть iPhone app
- [ ] Видны будильники с Watch (синхронизация через SwiftData)
- [ ] Placeholder UI показывает первые 3 будильника

---

## ⚠️ Известные ограничения Iteration 1

1. **Нет WatchConnectivity** - синхронизация только через SwiftData (одно устройство)
2. **Нет HealthKit** - только базовый будильник без Smart Wake-Up
3. **Нет Fail-Safe** - только Watch или только iPhone, не оба
4. **Placeholder iPhone UI** - полноценный Dashboard будет в Iteration 2
5. **Нет Anti-Spam защиты** - будет добавлено в Iteration 3

---

## 📝 Следующие шаги

После успешного тестирования Iteration 1, переходим к **Iteration 2**:
- iPhone Integration (WatchConnectivity)
- Adaptive Dashboard
- 3-Tab Navigation
- Fail-Safe система

---

## 🐛 Troubleshooting

### Проблема: "Cannot find 'PhaseShared' in scope"
**Решение:** Убедитесь что PhaseShared добавлен как Local Package для обоих таргетов (iOS и Watch)

### Проблема: "No such module 'PhaseShared'"
**Решение:**
1. Product → Clean Build Folder (Cmd+Shift+K)
2. Закройте и откройте проект
3. Пересоберите проект (Cmd+B)

### Проблема: Будильник не срабатывает
**Решение:**
1. Проверьте что уведомления разрешены в Settings → Notifications → Phase
2. В симуляторе: Features → Notifications → Allow Notifications

### Проблема: SwiftData ошибки
**Решение:** Убедитесь что `modelContainer` настроен в App файлах (PhaseApp.swift и PhaseWatchApp.swift)

---

## 📊 Iteration 1 Checklist

✅ PhaseShared Package создан
✅ Alarm и UserSettings модели
✅ AlarmManager сервис
✅ AlarmScheduler сервис
✅ 5 Watch UI экранов
✅ SwiftData настроен
⏳ PhaseShared добавлен в Xcode
⏳ Проект собирается без ошибок
⏳ Тесты пройдены

---

**Готово к тестированию!** 🚀
