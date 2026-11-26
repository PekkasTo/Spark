import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(\.modelContext) private var ctx
    @Query private var tasks: [TaskItem]
    @Query(sort: \SparkEvent.date) private var events: [SparkEvent]
    @Query private var plans: [PlanDay]
    @Query(sort: \Workout.date, order: .reverse) private var workouts: [Workout]
    @State private var addTask = false
    @State private var editing: TaskItem?
    @State private var showDone = false
    @State private var showSport = false

    private var startToday: Date { Calendar.current.startOfDay(for: Date()) }

    private var openTasks: [TaskItem] {
        tasks.filter { !$0.done }.sorted { a, b in
            let da = a.due.map { Calendar.current.startOfDay(for: $0) } ?? Date.distantFuture
            let db = b.due.map { Calendar.current.startOfDay(for: $0) } ?? Date.distantFuture
            if da != db { return da < db }
            return a.priority > b.priority
        }
    }
    private var doneTasks: [TaskItem] {
        tasks.filter { $0.done }.sorted { ($0.doneDate ?? Date.distantPast) > ($1.doneDate ?? Date.distantPast) }
    }
    private var todayEvents: [SparkEvent] { events.filter { $0.occurs(on: Date()) } }
    private var soon: [SparkEvent] {
        Array(events.filter { $0.nextDate >= startToday }.sorted { $0.nextDate < $1.nextDate }.prefix(4))
    }
    private var planToday: PlanDay? {
        plans.first { $0.weekday == Calendar.current.component(.weekday, from: Date()) }
    }
    private var workoutToday: Workout? { workouts.first { $0.date.isSameDay(Date()) } }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Сегодня").font(.title2.bold())
                    Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)).capitalized)
                        .font(.subheadline).foregroundStyle(.white.opacity(0.6))
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if !soon.isEmpty { countdowns }
                if !todayEvents.isEmpty || workoutToday != nil || planToday != nil { todayCard }
                tasksSection
                if !doneTasks.isEmpty { doneSection }
            }
            .padding(.horizontal, 16).padding(.bottom, 12)
            .foregroundStyle(.white)
        }
        .sheet(isPresented: $addTask) { AddTaskSheet(task: nil) }
        .sheet(item: $editing) { AddTaskSheet(task: $0) }
        .fullScreenCover(isPresented: $showSport) { SportModeView(presetTitle: planToday?.title ?? "") }
    }

    private var countdowns: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(soon) { e in
                    let d = daysUntil(e.nextDate)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(d == 0 ? "Сегодня" : "\(d)")
                            .font(.system(size: d == 0 ? 26 : 38, weight: .bold, design: .rounded))
                            .foregroundStyle(e.cat.color)
                        Text(d == 0 ? " " : (d == 1 ? "день" : "дн."))
                            .font(.caption).foregroundStyle(.white.opacity(0.6))
                        Text("\(e.emoji) \(e.title)").font(.caption).lineLimit(1)
                    }
                    .frame(width: 128, alignment: .leading)
                    .glass(20)
                }
            }
        }
    }

    private var todayCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(todayEvents) { e in
                HStack(spacing: 8) {
                    Text(e.emoji)
                    Text(e.title).font(.subheadline.bold())
                    Spacer()
                }
            }
            if let w = workoutToday {
                HStack(spacing: 8) {
                    Text("🏋️")
                    Text("Тренировка записана: \(w.title)").font(.subheadline)
                    Spacer()
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent)
                }
            } else if let p = planToday {
                HStack(spacing: 8) {
                    Text("🏋️")
                    Text("По плану: \(p.title)").font(.subheadline)
                    Spacer()
                    Button("Начать") { showSport = true }
                        .font(.subheadline.bold()).foregroundStyle(Theme.accent)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(18)
    }

    private var tasksSection: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Задачи").font(.headline)
                Spacer()
                Button { addTask = true } label: {
                    Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.accent)
                }
            }
            if openTasks.isEmpty {
                Text("Нет задач").foregroundStyle(.white.opacity(0.5))
                    .frame(maxWidth: .infinity).glass(18)
            } else {
                ForEach(openTasks) { t in taskRow(t) }
            }
        }
    }

    private var doneSection: some View {
        VStack(spacing: 10) {
            HStack {
                Button { withAnimation(.snappy) { showDone.toggle() } } label: {
                    HStack(spacing: 6) {
                        Text("Выполненные (\(doneTasks.count))").font(.subheadline)
                        Image(systemName: showDone ? "chevron.up" : "chevron.down").font(.caption)
                    }
                    .foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                if showDone {
                    Button("Очистить") { for t in doneTasks { ctx.delete(t) } }
                        .font(.subheadline).foregroundStyle(Theme.accent)
                }
            }
            if showDone { ForEach(doneTasks) { t in taskRow(t) } }
        }
    }

    private func priorityColor(_ p: Int) -> Color {
        switch p {
        case 3: Color(red: 1.0, green: 0.45, blue: 0.5)
        case 2: Color(red: 1.0, green: 0.80, blue: 0.4)
        default: Color(red: 0.55, green: 0.75, blue: 1.0)
        }
    }

    private func dueLabel(_ d: Date) -> (String, Color) {
        let n = daysUntil(d)
        if n < 0 { return ("Просрочено", Color(red: 1.0, green: 0.45, blue: 0.5)) }
        if n == 0 { return ("Сегодня", Theme.accent) }
        if n == 1 { return ("Завтра", .white.opacity(0.7)) }
        return (d.formatted(.dateTime.day().month(.abbreviated)), .white.opacity(0.6))
    }

    private func taskRow(_ t: TaskItem) -> some View {
        HStack(spacing: 12) {
            Button { toggle(t) } label: {
                Image(systemName: t.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 26))
                    .foregroundStyle(t.done ? Theme.accent : priorityColor(t.priority))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(t.title).font(.body)
                    .strikethrough(t.done)
                    .foregroundStyle(t.done ? .white.opacity(0.5) : .white)
                HStack(spacing: 6) {
                    if let d = t.due, !t.done {
                        let l = dueLabel(d)
                        Text(l.0).font(.caption).foregroundStyle(l.1)
                    }
                    if t.repeatRule != "none" {
                        Image(systemName: "arrow.2.circlepath").font(.caption2).foregroundStyle(.white.opacity(0.5))
                    }
                    if !t.note.isEmpty {
                        Text(t.note).font(.caption).foregroundStyle(.white.opacity(0.5)).lineLimit(1)
                    }
                }
            }
            Spacer()
            if !t.done {
                Text(String(repeating: "!", count: t.priority))
                    .font(.subheadline.bold()).foregroundStyle(priorityColor(t.priority))
            }
        }
        .glass(16)
        .contentShape(Rectangle())
        .onTapGesture { editing = t }
        .contextMenu {
            Button(role: .destructive) { ctx.delete(t) } label: { Label("Удалить", systemImage: "trash") }
        }
    }

    private func step(_ d: Date, _ rule: String) -> Date {
        let cal = Calendar.current
        switch rule {
        case "daily": return cal.date(byAdding: .day, value: 1, to: d) ?? d
        case "weekly": return cal.date(byAdding: .day, value: 7, to: d) ?? d
        default: return cal.date(byAdding: .month, value: 1, to: d) ?? d
        }
    }

    private func toggle(_ t: TaskItem) {
        lightHaptic()
        if !t.done, t.repeatRule != "none", let due = t.due {
            // повторяющаяся задача не закрывается, а переезжает на следующий срок
            var d = step(due, t.repeatRule)
            var guardCount = 0
            while d <= startToday && guardCount < 1000 { d = step(d, t.repeatRule); guardCount += 1 }
            t.due = d
        } else {
            t.done.toggle()
            t.doneDate = t.done ? Date() : nil
        }
    }
}

struct AddTaskSheet: View {
    let task: TaskItem?
    @State private var title: String
    @State private var note: String
    @State private var priority: Int
    @State private var hasDue: Bool
    @State private var due: Date
    @State private var rule: String
    @Environment(\.modelContext) private var ctx

    private let rules: [(String, String)] = [("none", "Не повторять"), ("daily", "Каждый день"),
                                             ("weekly", "Каждую неделю"), ("monthly", "Каждый месяц")]
    private let priorities: [(Int, String)] = [(1, "Низкий"), (2, "Средний"), (3, "Высокий")]

    init(task: TaskItem?) {
        self.task = task
        _title = State(initialValue: task?.title ?? "")
        _note = State(initialValue: task?.note ?? "")
        _priority = State(initialValue: task?.priority ?? 2)
        _hasDue = State(initialValue: task?.due != nil)
        _due = State(initialValue: task?.due ?? Date())
        _rule = State(initialValue: task?.repeatRule ?? "none")
    }

    var body: some View {
        ZStack {
            SparkBackground()
            ScrollView {
                VStack(spacing: 14) {
                    SheetBar(title: task == nil ? "Новая задача" : "Изменить", saveEnabled: !title.isEmpty, onSave: save)
                    TextField("Что нужно сделать", text: $title).sparkField()
                    Text("Приоритет").font(.caption).foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack {
                        ForEach(priorities, id: \.0) { p in
                            Chip(text: p.1, selected: priority == p.0) { priority = p.0 }
                        }
                        Spacer()
                    }
                    Toggle("Срок", isOn: $hasDue).tint(Theme.accent).sparkField()
                    if hasDue {
                        DatePicker("Дата", selection: $due, displayedComponents: .date).sparkField()
                    }
                    Text("Повтор").font(.caption).foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(rules, id: \.0) { r in
                                Chip(text: r.1, selected: rule == r.0) {
                                    rule = r.0
                                    if r.0 != "none" { hasDue = true }
                                }
                            }
                        }
                    }
                    TextField("Заметка", text: $note, axis: .vertical).sparkField()
                }
                .padding(16).foregroundStyle(.white)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func save() {
        let d: Date? = (hasDue || rule != "none") ? due : nil
        if let t = task {
            t.title = title; t.note = note; t.priority = priority; t.due = d; t.repeatRule = rule
        } else {
            ctx.insert(TaskItem(title: title, note: note, due: d, priority: priority, repeatRule: rule))
        }
    }
}
