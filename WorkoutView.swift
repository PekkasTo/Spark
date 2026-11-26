import SwiftUI
import SwiftData
import Charts
import UserNotifications

let weekOrder = [2, 3, 4, 5, 6, 7, 1]
let weekShort: [Int: String] = [1: "Вс", 2: "Пн", 3: "Вт", 4: "Ср", 5: "Чт", 6: "Пт", 7: "Сб"]

struct WorkoutView: View {
    @Query(sort: \Workout.date, order: .reverse) private var workouts: [Workout]
    @Query private var plans: [PlanDay]
    @State private var showSport = false
    @State private var showPlan = false
    @Query private var dayMarks: [DayMark]
    @State private var markTarget: MarkTarget?
    @AppStorage("planHighlight") private var planHighlight = true
    @AppStorage("planColorIdx") private var planColorIdx = 0
    @State private var selected = Date()
    @State private var showAdd = false
    @State private var editing: Workout?
    @State private var showTimer = false
    @State private var showProgress = false

    private var dayWorkouts: [Workout] { workouts.filter { $0.date.isSameDay(selected) } }
    private var monthCount: Int {
        workouts.filter { Calendar.current.isDate($0.date, equalTo: selected, toGranularity: .month) }.count
    }

    /// Сколько недель подряд была хотя бы одна тренировка
    private var streakWeeks: Int {
        var c = Calendar.current
        c.firstWeekday = 2
        let cal = c
        func weekStart(_ d: Date) -> Date { cal.dateInterval(of: .weekOfYear, for: d)?.start ?? d }
        let weeks = Set(workouts.map { weekStart($0.date) })
        var cursor = weekStart(Date())
        if !weeks.contains(cursor) {
            cursor = cal.date(byAdding: .weekOfYear, value: -1, to: cursor) ?? cursor
        }
        var n = 0
        while weeks.contains(cursor) {
            n += 1
            guard let prev = cal.date(byAdding: .weekOfYear, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return n
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text("Тренировки").font(.title2.bold())
                    Spacer()
                    IconButton(name: "timer") { showTimer = true }
                    IconButton(name: "chart.xyaxis.line") { showProgress = true }
                    IconButton(name: "plus") { showAdd = true }
                }
                sportButton
                planCard
                HStack(spacing: 10) {
                    stat("В месяце", "\(monthCount)")
                    stat("Всего", "\(workouts.count)")
                    stat("Недель 🔥", "\(streakWeeks)")
                }
                MonthGrid(selected: $selected,
                          decor: { d in workoutDecor(d) },
                          onLongPress: { d in selected = d; markTarget = MarkTarget(day: d) },
                          marks: { d in workouts.contains { $0.date.isSameDay(d) } ? [Theme.accent] : [] })
                HStack {
                    SectionTitle(selected.formatted(.dateTime.day().month(.wide)))
                    Button { markTarget = MarkTarget(day: selected) } label: {
                        Label("Оформить", systemImage: "paintbrush").font(.caption)
                    }
                    .foregroundStyle(Theme.accent)
                }
                if dayWorkouts.isEmpty {
                    Text("В этот день тренировки нет").foregroundStyle(.white.opacity(0.5))
                        .frame(maxWidth: .infinity).glass(18)
                } else {
                    ForEach(dayWorkouts) { w in WorkoutCard(workout: w) { editing = w } }
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 12)
            .foregroundStyle(.white)
        }
        .sheet(isPresented: $showAdd) { AddWorkoutSheet(workout: nil, date: selected) }
        .sheet(item: $editing) { AddWorkoutSheet(workout: $0, date: selected) }
        .sheet(isPresented: $showTimer) { RestTimerSheet() }
        .sheet(isPresented: $showProgress) { ProgressSheet() }
        .sheet(isPresented: $showPlan) { PlanSheet() }
        .sheet(item: $markTarget) { DayMarkSheet(day: $0.day) }
        .fullScreenCover(isPresented: $showSport) { SportModeView(presetTitle: planTitleToday) }
    }

    /// Ручная метка важнее; дни из плана подсвечиваются выбранным цветом
    private func workoutDecor(_ d: Date) -> DayDecor? {
        let manual = decorFor(d, dayMarks)
        var planned: Color? = nil
        if planHighlight,
           d >= Calendar.current.startOfDay(for: Date()),
           plans.contains(where: { $0.weekday == Calendar.current.component(.weekday, from: d) }),
           !workouts.contains(where: { $0.date.isSameDay(d) }) {
            planned = markColors[min(max(planColorIdx, 0), markColors.count - 1)]
        }
        let color = manual?.color ?? planned
        let emoji = manual?.emoji ?? ""
        if color == nil && emoji.isEmpty { return nil }
        return DayDecor(emoji: emoji, color: color)
    }

    private var planTitleToday: String {
        plans.first { $0.weekday == Calendar.current.component(.weekday, from: Date()) }?.title ?? ""
    }

    private var sportButton: some View {
        Button { showSport = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "figure.strengthtraining.traditional").font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Режим зала").font(.headline)
                    Text("Быстрый ввод подходов в зале").font(.caption).foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.white.opacity(0.5))
            }
            .foregroundStyle(.white)
            .glass(20)
        }
    }

    private var planCard: some View {
        Button { showPlan = true } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("План недели").font(.subheadline.bold())
                    Spacer()
                    Image(systemName: "pencil").font(.caption).foregroundStyle(.white.opacity(0.5))
                }
                HStack(spacing: 4) {
                    ForEach(weekOrder, id: \.self) { wd in
                        VStack(spacing: 3) {
                            Text(weekShort[wd] ?? "").font(.caption2).foregroundStyle(.white.opacity(0.5))
                            Text(plans.first { $0.weekday == wd }?.title ?? "—")
                                .font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .foregroundStyle(.white)
            .glass(18)
        }
    }

    private func stat(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading) {
            Text(t).font(.caption).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
            Text(v).font(.system(size: 30, weight: .bold, design: .rounded))
        }
        .frame(maxWidth: .infinity, alignment: .leading).glass(18)
    }
}

struct WorkoutCard: View {
    let workout: Workout
    let onEdit: () -> Void
    @State private var open = false
    @Environment(\.modelContext) private var ctx

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(workout.title).font(.headline)
                    Text("\(workout.exercises.count) упр. · объём \(Int(workout.volume)) кг")
                        .font(.caption).foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Image(systemName: open ? "chevron.up" : "chevron.down").foregroundStyle(.white.opacity(0.6))
            }
            if open {
                Divider().overlay(Color.white.opacity(0.2))
                ForEach(workout.sortedExercises) { e in
                    HStack {
                        Text(e.name)
                        Spacer()
                        Text("\(e.sets)×\(e.reps) · \(e.weight.formatted(.number.precision(.fractionLength(0...2)))) кг")
                            .foregroundStyle(Theme.accent)
                    }
                    .font(.subheadline)
                }
                if !workout.note.isEmpty {
                    Text(workout.note).font(.caption).foregroundStyle(.white.opacity(0.6))
                }
                Button(action: onEdit) {
                    Label("Изменить", systemImage: "pencil").font(.subheadline)
                }
                .foregroundStyle(Theme.accent)
            }
        }
        .glass(18)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.snappy) { open.toggle() } }
        .contextMenu {
            Button(action: onEdit) { Label("Изменить", systemImage: "pencil") }
            Button(role: .destructive) { ctx.delete(workout) } label: {
                Label("Удалить", systemImage: "trash")
            }
        }
    }
}

struct ExerciseDraft: Identifiable {
    let id = UUID()
    var name = ""
    var sets = "3"
    var reps = "10"
    var weight = ""
}

struct AddWorkoutSheet: View {
    let workout: Workout?
    @State private var date: Date
    @State private var title: String
    @State private var note: String
    @State private var drafts: [ExerciseDraft]
    @State private var saveTemplate = false
    @Environment(\.modelContext) private var ctx
    @Query(sort: \WorkoutTemplate.name) private var templates: [WorkoutTemplate]
    @Query(sort: \Workout.date, order: .reverse) private var history: [Workout]
    @Query private var plans: [PlanDay]

    private let types = ["Грудь", "Спина", "Ноги", "Плечи", "Руки", "Кардио", "Фулбади"]

    init(workout: Workout?, date: Date) {
        self.workout = workout
        _date = State(initialValue: workout?.date ?? date)
        _title = State(initialValue: workout?.title ?? "")
        _note = State(initialValue: workout?.note ?? "")
        var ds: [ExerciseDraft] = []
        if let w = workout {
            for e in w.sortedExercises {
                ds.append(ExerciseDraft(name: e.name, sets: String(e.sets), reps: String(e.reps),
                                        weight: e.weight == 0 ? "" : e.weight.formatted(.number.grouping(.never))))
            }
        }
        _drafts = State(initialValue: ds.isEmpty ? [ExerciseDraft()] : ds)
    }

    var body: some View {
        ZStack {
            SparkBackground()
            ScrollView {
                VStack(spacing: 14) {
                    SheetBar(title: workout == nil ? "Тренировка" : "Изменить", saveEnabled: !title.isEmpty, onSave: save)
                    if !templates.isEmpty { templateRow }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack { ForEach(types, id: \.self) { t in Chip(text: t) { title = t } } }
                    }
                    TextField("Название (например, Грудь + трицепс)", text: $title).sparkField()
                    DatePicker("Дата", selection: $date, displayedComponents: .date).sparkField()

                    SectionTitle("Упражнения")
                    ForEach($drafts) { $d in exerciseBlock($d) }
                    Button { drafts.append(ExerciseDraft()) } label: {
                        Label("Добавить упражнение", systemImage: "plus")
                            .frame(maxWidth: .infinity).sparkField()
                    }
                    TextField("Заметка о тренировке", text: $note, axis: .vertical).sparkField()
                    if workout == nil {
                        Toggle("Сохранить как шаблон", isOn: $saveTemplate).tint(Theme.accent).sparkField()
                    }
                }
                .padding(16).foregroundStyle(.white)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            guard workout == nil, title.isEmpty,
                  let p = plans.first(where: { $0.weekday == Calendar.current.component(.weekday, from: date) })
            else { return }
            title = p.title
            if let t = templates.first(where: { $0.name == p.title }) { apply(t) }
        }
    }

    private var templateRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Шаблоны (удерживай, чтобы удалить)").font(.caption).foregroundStyle(.white.opacity(0.5))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(templates) { t in
                        Chip(text: "📋 \(t.name)") { apply(t) }
                            .contextMenu {
                                Button(role: .destructive) { ctx.delete(t) } label: {
                                    Label("Удалить шаблон", systemImage: "trash")
                                }
                            }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func exerciseBlock(_ d: Binding<ExerciseDraft>) -> some View {
        let item = d.wrappedValue
        VStack(spacing: 8) {
            HStack {
                TextField("Упражнение", text: d.name)
                Button { drafts.removeAll { $0.id == item.id } } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.white.opacity(0.4))
                }
            }
            .sparkField()

            let sugg = suggestions(for: item.name)
            if !sugg.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack { ForEach(sugg, id: \.self) { s in Chip(text: s) { d.name.wrappedValue = s } } }
                }
            }
            if let last = lastEntry(for: item.name) {
                Button {
                    d.sets.wrappedValue = String(last.sets)
                    d.reps.wrappedValue = String(last.reps)
                    d.weight.wrappedValue = last.weight == 0 ? "" : last.weight.formatted(.number.grouping(.never))
                } label: {
                    Text("Прошлый раз: \(last.sets)×\(last.reps) · \(last.weight.formatted(.number.precision(.fractionLength(0...2)))) кг  ↩︎")
                        .font(.caption).foregroundStyle(Theme.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            HStack(spacing: 8) {
                small("Подходы", d.sets, .numberPad)
                small("Повторы", d.reps, .numberPad)
                small("Вес, кг", d.weight, .decimalPad)
            }
        }
    }

    private func small(_ label: String, _ text: Binding<String>, _ kb: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundStyle(.white.opacity(0.5))
            TextField("0", text: text).keyboardType(kb)
        }
        .sparkField()
    }

    private func lastEntry(for name: String) -> ExerciseEntry? {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return nil }
        for w in history where w !== workout && w.date <= date {
            if let e = w.sortedExercises.last(where: { $0.name.caseInsensitiveCompare(n) == .orderedSame }) {
                return e
            }
        }
        return nil
    }

    private func suggestions(for text: String) -> [String] {
        let t = text.trimmingCharacters(in: .whitespaces).lowercased()
        guard !t.isEmpty else { return [] }
        var seen = Set<String>()
        var out: [String] = []
        for w in history {
            for e in w.exercises {
                let k = e.name.lowercased()
                if k != t, k.contains(t), !seen.contains(k) { seen.insert(k); out.append(e.name) }
            }
        }
        return Array(out.prefix(5))
    }

    private func apply(_ t: WorkoutTemplate) {
        title = t.name
        var result: [ExerciseDraft] = []
        for line in t.exercisesText.split(separator: "\n") {
            let r = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            if r.count >= 3 { result.append(ExerciseDraft(name: r[0], sets: r[1], reps: r[2], weight: "")) }
        }
        drafts = result.isEmpty ? [ExerciseDraft()] : result
    }

    private func save() {
        let w: Workout
        if let existing = workout {
            w = existing
            w.date = date; w.title = title; w.note = note
            for e in existing.exercises { ctx.delete(e) }
            existing.exercises = []
        } else {
            w = Workout(date: date, title: title, note: note)
            ctx.insert(w)
        }
        var entries: [ExerciseEntry] = []
        for (i, d) in drafts.enumerated() where !d.name.isEmpty {
            let e = ExerciseEntry(name: d.name,
                                  sets: Int(d.sets) ?? 0,
                                  reps: Int(d.reps) ?? 0,
                                  weight: Double(d.weight.replacingOccurrences(of: ",", with: ".")) ?? 0,
                                  order: i)
            ctx.insert(e)
            entries.append(e)
        }
        w.exercises = entries
        if saveTemplate && workout == nil {
            let text = drafts.filter { !$0.name.isEmpty }
                .map { "\($0.name.replacingOccurrences(of: "|", with: "/"))|\($0.sets)|\($0.reps)" }
                .joined(separator: "\n")
            ctx.insert(WorkoutTemplate(name: title, exercisesText: text))
        }
    }
}

struct ProgressSheet: View {
    @Query(sort: \Workout.date) private var workouts: [Workout]
    @State private var tab = 0
    @State private var name = ""
    @Environment(\.dismiss) private var dismiss

    struct Point: Identifiable { let id = UUID(); let date: Date; let weight: Double }
    struct Record: Identifiable { let id = UUID(); let name: String; let weight: Double; let reps: Int; let date: Date }
    struct WeekVol: Identifiable { let id = UUID(); let start: Date; let volume: Double }

    private var names: [String] {
        var seen = Set<String>()
        var out: [String] = []
        for w in workouts {
            for e in w.exercises {
                let k = e.name.lowercased()
                if !seen.contains(k) { seen.insert(k); out.append(e.name) }
            }
        }
        return out.sorted()
    }

    private var points: [Point] {
        var result: [Point] = []
        for w in workouts {
            let ws = w.exercises.filter { $0.name.caseInsensitiveCompare(name) == .orderedSame }.map { $0.weight }
            if let m = ws.max() { result.append(Point(date: w.date, weight: m)) }
        }
        return result
    }

    private var records: [Record] {
        var best: [String: Record] = [:]
        for w in workouts {
            for e in w.exercises where e.weight > 0 {
                let k = e.name.lowercased()
                if let cur = best[k], cur.weight >= e.weight { continue }
                best[k] = Record(name: e.name, weight: e.weight, reps: e.reps, date: w.date)
            }
        }
        return best.values.sorted { $0.name < $1.name }
    }

    private var weeks: [WeekVol] {
        var c = Calendar.current
        c.firstWeekday = 2
        let cal = c
        let thisWeek = cal.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        var out: [WeekVol] = []
        for i in (0..<8).reversed() {
            guard let start = cal.date(byAdding: .weekOfYear, value: -i, to: thisWeek),
                  let end = cal.date(byAdding: .weekOfYear, value: 1, to: start) else { continue }
            let vol = workouts.filter { $0.date >= start && $0.date < end }.reduce(0) { $0 + $1.volume }
            out.append(WeekVol(start: start, volume: vol))
        }
        return out
    }

    var body: some View {
        ZStack {
            SparkBackground()
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Text("Прогресс").font(.title2.bold())
                        Spacer()
                        Button("Закрыть") { dismiss() }.foregroundStyle(Theme.accent)
                    }
                    Picker("", selection: $tab) {
                        Text("Вес").tag(0)
                        Text("Рекорды").tag(1)
                        Text("Объём").tag(2)
                    }
                    .pickerStyle(.segmented)
                    if workouts.isEmpty {
                        Text("Пока нет данных. Добавь тренировки с весами.")
                            .foregroundStyle(.white.opacity(0.6)).padding(.top, 40)
                    } else {
                        switch tab {
                        case 0: weightTab
                        case 1: recordsTab
                        default: volumeTab
                        }
                    }
                }
                .padding(16).foregroundStyle(.white)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { if name.isEmpty, let f = names.first { name = f } }
    }

    @ViewBuilder private var weightTab: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack { ForEach(names, id: \.self) { n in Chip(text: n, selected: n == name) { name = n } } }
        }
        if points.isEmpty {
            Text("Выбери упражнение").foregroundStyle(.white.opacity(0.6))
        } else {
            Chart(points) { p in
                LineMark(x: .value("Дата", p.date), y: .value("кг", p.weight))
                    .foregroundStyle(Theme.accent)
                    .interpolationMethod(.catmullRom)
                PointMark(x: .value("Дата", p.date), y: .value("кг", p.weight))
                    .foregroundStyle(.white)
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(height: 240)
            .glass()
            let best = points.map { $0.weight }.max() ?? 0
            let delta = (points.last?.weight ?? 0) - (points.first?.weight ?? 0)
            HStack(spacing: 10) {
                VStack(alignment: .leading) {
                    Text("Рекорд").font(.caption).foregroundStyle(.white.opacity(0.6))
                    Text("\(best.formatted(.number.precision(.fractionLength(0...2)))) кг").font(.title3.bold())
                }.frame(maxWidth: .infinity, alignment: .leading).glass(18)
                VStack(alignment: .leading) {
                    Text("С начала").font(.caption).foregroundStyle(.white.opacity(0.6))
                    Text("\(delta >= 0 ? "+" : "")\(delta.formatted(.number.precision(.fractionLength(0...2)))) кг").font(.title3.bold())
                }.frame(maxWidth: .infinity, alignment: .leading).glass(18)
            }
        }
    }

    @ViewBuilder private var recordsTab: some View {
        if records.isEmpty {
            Text("Нет рекордов: укажи вес в упражнениях").foregroundStyle(.white.opacity(0.6))
        }
        ForEach(records) { r in
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.name).font(.headline)
                    Text(r.date.formatted(.dateTime.day().month().year()))
                        .font(.caption).foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Text("\(r.weight.formatted(.number.precision(.fractionLength(0...2)))) кг × \(r.reps)")
                    .font(.subheadline.bold()).foregroundStyle(Theme.accent)
            }
            .glass(16)
        }
    }

    @ViewBuilder private var volumeTab: some View {
        let w = weeks
        Chart(w) { x in
            BarMark(x: .value("Неделя", x.start, unit: .weekOfYear), y: .value("кг", x.volume))
                .foregroundStyle(Theme.accent)
        }
        .frame(height: 220)
        .glass()
        let cur = w.last?.volume ?? 0
        let prev = w.count >= 2 ? w[w.count - 2].volume : 0
        HStack(spacing: 10) {
            VStack(alignment: .leading) {
                Text("Эта неделя").font(.caption).foregroundStyle(.white.opacity(0.6))
                Text("\(Int(cur)) кг").font(.title3.bold())
            }.frame(maxWidth: .infinity, alignment: .leading).glass(18)
            VStack(alignment: .leading) {
                Text("Прошлая").font(.caption).foregroundStyle(.white.opacity(0.6))
                Text("\(Int(prev)) кг").font(.title3.bold())
            }.frame(maxWidth: .infinity, alignment: .leading).glass(18)
        }
        Text("Объём = подходы × повторы × вес").font(.caption).foregroundStyle(.white.opacity(0.5))
    }
}

struct PlanSheet: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Query private var plans: [PlanDay]
    @Query(sort: \WorkoutTemplate.name) private var templates: [WorkoutTemplate]

    private func binding(_ wd: Int) -> Binding<String> {
        Binding(
            get: { plans.first { $0.weekday == wd }?.title ?? "" },
            set: { new in
                if let p = plans.first(where: { $0.weekday == wd }) {
                    if new.isEmpty { ctx.delete(p) } else { p.title = new }
                } else if !new.isEmpty {
                    ctx.insert(PlanDay(weekday: wd, title: new))
                }
            })
    }

    var body: some View {
        ZStack {
            SparkBackground()
            ScrollView {
                VStack(spacing: 12) {
                    HStack {
                        Text("План недели").font(.title2.bold())
                        Spacer()
                        Button("Готово") { dismiss() }.foregroundStyle(Theme.accent)
                    }
                    Text("Название дня, например «Грудь». Если есть шаблон с таким же именем, упражнения подставятся сами.")
                        .font(.caption).foregroundStyle(.white.opacity(0.6))
                    ForEach(weekOrder, id: \.self) { wd in
                        HStack(spacing: 12) {
                            Text(weekShort[wd] ?? "").font(.headline).frame(width: 34, alignment: .leading)
                            TextField("Отдых", text: binding(wd))
                        }
                        .sparkField()
                    }
                    if !templates.isEmpty {
                        Text("Шаблоны: " + templates.map { $0.name }.joined(separator: ", "))
                            .font(.caption).foregroundStyle(.white.opacity(0.5))
                    }
                }
                .padding(16).foregroundStyle(.white)
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct RestTimerSheet: View {
    @State private var total = 90
    @State private var remaining = 90
    @State private var endDate: Date?
    @Environment(\.dismiss) private var dismiss
    private let ticker = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    private var running: Bool { endDate != nil }

    var body: some View {
        ZStack {
            SparkBackground()
            VStack(spacing: 24) {
                HStack {
                    Text("Таймер отдыха").font(.title2.bold())
                    Spacer()
                    Button("Закрыть") { dismiss() }.foregroundStyle(Theme.accent)
                }
                Spacer()
                Text(String(format: "%d:%02d", remaining / 60, remaining % 60))
                    .font(.system(size: 80, weight: .bold, design: .rounded))
                    .monospacedDigit()
                HStack {
                    ForEach([60, 90, 120, 180], id: \.self) { s in
                        Chip(text: "\(s) с", selected: total == s) {
                            if !running { total = s; remaining = s }
                        }
                    }
                }
                Button { running ? stop() : start() } label: {
                    Text(running ? "Стоп" : "Старт").font(.title3.bold())
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.accent2.opacity(0.8)))
                }
                Text("Когда время выйдет, придёт уведомление, даже если приложение свёрнуто.")
                    .font(.caption).foregroundStyle(.white.opacity(0.6)).multilineTextAlignment(.center)
                Spacer()
            }
            .padding(20).foregroundStyle(.white)
        }
        .preferredColorScheme(.dark)
        .onReceive(ticker) { _ in tick() }
    }

    private func start() {
        remaining = total
        endDate = Date().addingTimeInterval(Double(total))
        let c = UNMutableNotificationContent()
        c.title = "⏱ Отдых закончился"
        c.body = "Пора на следующий подход"
        c.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: Double(total), repeats: false)
        UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: "rest-timer", content: c, trigger: trigger))
    }

    private func stop() {
        endDate = nil
        remaining = total
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["rest-timer"])
    }

    private func tick() {
        guard let end = endDate else { return }
        let r = Int(ceil(end.timeIntervalSinceNow))
        if r <= 0 {
            remaining = 0
            endDate = nil
            haptic()
        } else {
            remaining = r
        }
    }
}
