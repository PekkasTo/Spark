import SwiftUI
import SwiftData
import UserNotifications

struct SportModeView: View {
    let presetTitle: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var ctx
    @Query(sort: \Workout.date, order: .reverse) private var history: [Workout]
    @Query(sort: \WorkoutTemplate.name) private var templates: [WorkoutTemplate]
    @AppStorage("restSeconds") private var restSeconds = 90
    @AppStorage("weightStep") private var weightStep: Double = 2.5

    struct SSet: Identifiable { let id = UUID(); var weight: Double; var reps: Int }
    struct SEx: Identifiable { let id = UUID(); var name: String; var sets: [SSet] = [] }

    @State private var title = ""
    @State private var exercises: [SEx] = []
    @State private var addingNew = true
    @State private var newName = ""
    @State private var queue: [String] = []
    @State private var weight: Double = 20
    @State private var reps = 10
    @State private var started = Date()
    @State private var now = Date()
    @State private var restEnd: Date?
    @State private var confirmExit = false
    @State private var loaded = false
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var adding: Bool { exercises.isEmpty || addingNew }
    private var totalSets: Int { exercises.reduce(0) { $0 + $1.sets.count } }
    private var restRemaining: Int? {
        guard let e = restEnd else { return nil }
        let r = Int(ceil(e.timeIntervalSince(now)))
        return r > 0 ? r : nil
    }

    private func fmt(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...2))) }

    var body: some View {
        ZStack {
            SparkBackground()
            VStack(spacing: 12) {
                topBar
                ScrollView {
                    VStack(spacing: 14) {
                        TextField("Название тренировки", text: $title).sparkField()
                        if let r = restRemaining { restBanner(r) }
                        if adding {
                            addCard
                        } else if let idx = exercises.indices.last {
                            currentCard(idx)
                        }
                        doneList
                    }
                }
                if !adding {
                    Button { addingNew = true } label: {
                        Label("Следующее упражнение", systemImage: "plus")
                            .frame(maxWidth: .infinity).padding(.vertical, 14)
                            .background(RoundedRectangle(cornerRadius: 18).fill(Color.white.opacity(0.12)))
                    }
                }
            }
            .padding(16).foregroundStyle(.white)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            guard !loaded else { return }
            loaded = true
            started = Date()
            title = presetTitle
            if let t = templates.first(where: { $0.name == presetTitle }) {
                queue = t.exercisesText.split(separator: "\n")
                    .compactMap { $0.split(separator: "|", omittingEmptySubsequences: false).first.map(String.init) }
            }
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .onReceive(ticker) { t in
            now = t
            if let e = restEnd, e <= t { restEnd = nil; haptic() }
        }
        .alert("Выйти без сохранения?", isPresented: $confirmExit) {
            Button("Выйти", role: .destructive) { cancelRest(); dismiss() }
            Button("Остаться", role: .cancel) {}
        }
    }

    // MARK: - Верх

    private var elapsed: String {
        let s = max(0, Int(now.timeIntervalSince(started)))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }

    private var topBar: some View {
        HStack {
            Button {
                if exercises.isEmpty { cancelRest(); dismiss() } else { confirmExit = true }
            } label: { IconLabel(name: "xmark") }
            Spacer()
            Text(elapsed).font(.title3.bold()).monospacedDigit()
            Spacer()
            Button("Готово") { finish() }
                .fontWeight(.bold)
                .foregroundStyle(totalSets > 0 ? Theme.accent : .gray)
                .disabled(totalSets == 0)
        }
    }

    private func restBanner(_ r: Int) -> some View {
        HStack {
            Image(systemName: "timer")
            Text("Отдых \(r / 60):" + String(format: "%02d", r % 60)).font(.headline).monospacedDigit()
            Spacer()
            Button("Пропустить") { restEnd = nil; cancelRest() }.foregroundStyle(Theme.accent)
        }
        .glass(16)
    }

    // MARK: - Выбор упражнения

    private var recentNames: [String] {
        let typed = newName.trimmingCharacters(in: .whitespaces).lowercased()
        let used = Set(exercises.map { $0.name.lowercased() })
        var seen = Set<String>()
        var out: [String] = []
        for w in history.prefix(30) {
            for e in w.sortedExercises {
                let k = e.name.lowercased()
                if used.contains(k) || seen.contains(k) { continue }
                if !typed.isEmpty && !k.contains(typed) { continue }
                seen.insert(k); out.append(e.name)
            }
        }
        return Array(out.prefix(8))
    }

    private func chipRow(_ items: [String]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack { ForEach(items, id: \.self) { s in Chip(text: s) { begin(s) } } }
        }
    }

    private var addCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Какое упражнение?").font(.headline)
            TextField("Название", text: $newName).font(.title3).sparkField()
            if !queue.isEmpty {
                Text("По плану").font(.caption).foregroundStyle(.white.opacity(0.6))
                chipRow(queue)
            }
            if !recentNames.isEmpty {
                Text("Недавние").font(.caption).foregroundStyle(.white.opacity(0.6))
                chipRow(recentNames)
            }
            Button { begin(newName) } label: {
                Text("Начать упражнение").font(.headline)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(RoundedRectangle(cornerRadius: 18)
                        .fill(Theme.accent2.opacity(newName.trimmingCharacters(in: .whitespaces).isEmpty ? 0.3 : 0.85)))
            }
            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass()
    }

    private func lastEntry(for name: String) -> ExerciseEntry? {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return nil }
        for w in history {
            if let e = w.sortedExercises.last(where: { $0.name.caseInsensitiveCompare(n) == .orderedSame }) { return e }
        }
        return nil
    }

    private func begin(_ raw: String) {
        let name = raw.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        exercises.append(SEx(name: name))
        if let l = lastEntry(for: name) { weight = l.weight; reps = max(1, l.reps) }
        queue.removeAll { $0.caseInsensitiveCompare(name) == .orderedSame }
        newName = ""
        addingNew = false
        lightHaptic()
    }

    // MARK: - Текущее упражнение

    private func currentCard(_ idx: Int) -> some View {
        let ex = exercises[idx]
        return VStack(spacing: 14) {
            Text(ex.name).font(.title2.bold()).frame(maxWidth: .infinity, alignment: .leading)
            if let l = lastEntry(for: ex.name) {
                Text("Прошлый раз: \(l.sets)×\(l.reps) · \(fmt(l.weight)) кг")
                    .font(.caption).foregroundStyle(.white.opacity(0.6))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !ex.sets.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84))], spacing: 8) {
                    ForEach(Array(ex.sets.enumerated()), id: \.element.id) { i, s in
                        Text("\(i + 1). \(fmt(s.weight))×\(s.reps)")
                            .font(.caption.bold())
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(Capsule().fill(Theme.accent2.opacity(0.5)))
                            .contextMenu {
                                Button(role: .destructive) {
                                    if exercises[idx].sets.indices.contains(i) { exercises[idx].sets.remove(at: i) }
                                } label: { Label("Удалить подход", systemImage: "trash") }
                            }
                    }
                }
            }
            stepperRow("Вес, кг", fmt(weight),
                       minus: { weight = max(0, weight - weightStep) },
                       plus: { weight += weightStep })
            stepperRow("Повторы", "\(reps)",
                       minus: { reps = max(1, reps - 1) },
                       plus: { reps += 1 })
            Button { logSet(idx) } label: {
                Text("Подход выполнен ✓").font(.title3.bold())
                    .frame(maxWidth: .infinity).padding(.vertical, 20)
                    .background(RoundedRectangle(cornerRadius: 22).fill(Theme.accent2.opacity(0.9)))
            }
        }
        .glass()
    }

    private func stepperRow(_ label: String, _ value: String,
                            minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack {
            bigButton("minus", minus)
            VStack(spacing: 0) {
                Text(label).font(.caption).foregroundStyle(.white.opacity(0.6))
                Text(value).font(.system(size: 44, weight: .bold, design: .rounded)).monospacedDigit()
            }
            .frame(maxWidth: .infinity)
            bigButton("plus", plus)
        }
    }

    private func bigButton(_ icon: String, _ action: @escaping () -> Void) -> some View {
        Button { lightHaptic(); action() } label: {
            Image(systemName: icon).font(.system(size: 24, weight: .bold))
                .frame(width: 64, height: 64)
                .background(Circle().fill(Color.white.opacity(0.14)))
        }
    }

    private func logSet(_ idx: Int) {
        guard exercises.indices.contains(idx) else { return }
        exercises[idx].sets.append(SSet(weight: weight, reps: reps))
        haptic()
        restEnd = Date().addingTimeInterval(Double(restSeconds))
        let c = UNMutableNotificationContent()
        c.title = "⏱ Отдых закончился"
        c.body = "Пора на следующий подход"
        c.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: Double(restSeconds), repeats: false)
        UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: "rest-timer", content: c, trigger: trigger))
    }

    private func cancelRest() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["rest-timer"])
    }

    // MARK: - Уже сделанные

    @ViewBuilder private var doneList: some View {
        let finished = adding ? exercises : Array(exercises.dropLast())
        ForEach(finished) { ex in
            VStack(alignment: .leading, spacing: 4) {
                Text(ex.name).font(.subheadline.bold())
                Text(ex.sets.map { "\(fmt($0.weight))×\($0.reps)" }.joined(separator: "  ·  "))
                    .font(.caption).foregroundStyle(.white.opacity(0.6))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glass(14)
        }
    }

    // MARK: - Сохранение

    private func finish() {
        cancelRest()
        guard totalSets > 0 else { dismiss(); return }
        let t = title.trimmingCharacters(in: .whitespaces)
        let w = Workout(date: Date(), title: t.isEmpty ? "Тренировка" : t)
        ctx.insert(w)
        var entries: [ExerciseEntry] = []
        var order = 0
        for ex in exercises where !ex.sets.isEmpty {
            var i = 0
            while i < ex.sets.count {
                let s = ex.sets[i]
                var j = i + 1
                while j < ex.sets.count && ex.sets[j].weight == s.weight && ex.sets[j].reps == s.reps { j += 1 }
                let e = ExerciseEntry(name: ex.name, sets: j - i, reps: s.reps, weight: s.weight, order: order)
                ctx.insert(e)
                entries.append(e)
                order += 1
                i = j
            }
        }
        w.exercises = entries
        dismiss()
    }
}
