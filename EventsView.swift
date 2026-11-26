import SwiftUI
import SwiftData
import EventKit

private struct Preset { let emoji: String; let title: String; let cat: EventCategory; let yearly: Bool }
private let presets: [Preset] = [
    Preset(emoji: "🎂", title: "День рождения", cat: .family, yearly: true),
    Preset(emoji: "💍", title: "Годовщина", cat: .family, yearly: true),
    Preset(emoji: "⏰", title: "Дедлайн", cat: .work, yearly: false),
    Preset(emoji: "🤝", title: "Встреча", cat: .work, yearly: false),
    Preset(emoji: "✈️", title: "Поездка", cat: .travel, yearly: false),
    Preset(emoji: "🩺", title: "Врач", cat: .health, yearly: false),
    Preset(emoji: "💳", title: "Платёж", cat: .money, yearly: false),
    Preset(emoji: "🎓", title: "Экзамен", cat: .work, yearly: false)
]

struct EventsView: View {
    @Query(sort: \SparkEvent.date) private var events: [SparkEvent]
    @State private var selected = Date()
    @State private var showAdd = false
    @State private var editing: SparkEvent?
    @State private var showImport = false
    @State private var search = ""
    @State private var filter: EventCategory?
    @Query private var dayMarks: [DayMark]
    @State private var markTarget: MarkTarget?
    private let sync = CalendarSync()

    private var base: [SparkEvent] {
        events.filter { e in
            let catOK = filter == nil || e.category == filter!.rawValue
            let textOK = search.isEmpty
                || e.title.localizedCaseInsensitiveContains(search)
                || e.note.localizedCaseInsensitiveContains(search)
            return catOK && textOK
        }
    }
    private var dayEvents: [SparkEvent] { base.filter { $0.occurs(on: selected) } }
    private var upcoming: [SparkEvent] {
        let today = Calendar.current.startOfDay(for: Date())
        return Array(base.filter { $0.nextDate >= today }.sorted { $0.nextDate < $1.nextDate }.prefix(8))
    }
    private var results: [SparkEvent] { base.sorted { $0.nextDate < $1.nextDate } }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text("Календарь").font(.title2.bold())
                    Spacer()
                    IconButton(name: "arrow.triangle.2.circlepath") { showImport = true }
                    IconButton(name: "plus") { showAdd = true }
                }
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.white.opacity(0.5))
                    TextField("Поиск", text: $search)
                }
                .sparkField()
                categoryChips
                if search.isEmpty { calendarSection } else { searchSection }
            }
            .padding(.horizontal, 16).padding(.bottom, 12)
            .foregroundStyle(.white)
        }
        .sheet(isPresented: $showAdd) { AddEventSheet(event: nil, date: selected) }
        .sheet(item: $editing) { AddEventSheet(event: $0, date: selected) }
        .sheet(isPresented: $showImport) { ImportSheet(sync: sync) }
        .sheet(item: $markTarget) { DayMarkSheet(day: $0.day) }
    }

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                Chip(text: "Все", selected: filter == nil) { filter = nil }
                ForEach(EventCategory.allCases) { c in
                    Chip(text: c.title, selected: filter == c) { filter = (filter == c ? nil : c) }
                }
            }
        }
    }

    @ViewBuilder private var calendarSection: some View {
        MonthGrid(selected: $selected,
                  decor: { d in decorFor(d, dayMarks) },
                  onLongPress: { d in selected = d; markTarget = MarkTarget(day: d) },
                  marks: { d in
            var colors: [Color] = []
            for e in base where e.occurs(on: d) {
                let c = e.cat.color
                if !colors.contains(c) { colors.append(c) }
            }
            return colors
        })
        HStack {
            SectionTitle(selected.formatted(.dateTime.day().month(.wide)))
            Button { markTarget = MarkTarget(day: selected) } label: {
                Label("Оформить", systemImage: "paintbrush").font(.caption)
            }
            .foregroundStyle(Theme.accent)
        }
        if dayEvents.isEmpty {
            Text("Нет событий").foregroundStyle(.white.opacity(0.5))
                .frame(maxWidth: .infinity).glass(18)
        } else {
            ForEach(dayEvents) { e in EventRow(event: e, sync: sync) { editing = e } }
        }
        SectionTitle("Ближайшие")
        ForEach(upcoming) { e in EventRow(event: e, sync: sync) { editing = e } }
    }

    @ViewBuilder private var searchSection: some View {
        SectionTitle("Найдено: \(results.count)")
        ForEach(results) { e in EventRow(event: e, sync: sync) { editing = e } }
    }
}

struct EventRow: View {
    let event: SparkEvent
    let sync: CalendarSync
    let onEdit: () -> Void
    @Environment(\.modelContext) private var ctx

    private var days: Int {
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: Date()),
                                  to: cal.startOfDay(for: event.nextDate)).day ?? 0
    }
    private var badge: String {
        switch days {
        case 0: return "Сегодня"
        case 1: return "Завтра"
        case ..<0: return "Прошло"
        default: return "через \(days) дн."
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2).fill(event.cat.color).frame(width: 4, height: 38)
            Text(event.emoji).font(.title2)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(event.title).font(.headline)
                    if event.repeatsYearly {
                        Image(systemName: "arrow.2.circlepath").font(.caption2).foregroundStyle(.white.opacity(0.5))
                    }
                }
                Text(event.nextDate.formatted(.dateTime.day().month(.abbreviated).year()))
                    .font(.caption).foregroundStyle(.white.opacity(0.6))
                if !event.note.isEmpty {
                    Text(event.note).font(.caption).foregroundStyle(.white.opacity(0.5))
                }
            }
            Spacer()
            Text(badge).font(.caption.bold())
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(Theme.accent2.opacity(0.5)))
        }
        .glass(18)
        .contentShape(Rectangle())
        .onTapGesture { onEdit() }
        .contextMenu {
            Button { onEdit() } label: { Label("Изменить", systemImage: "pencil") }
            Button { Task { _ = await sync.export(event) } } label: {
                Label("В календарь iPhone", systemImage: "square.and.arrow.up")
            }
            Button(role: .destructive) {
                ctx.delete(event); Notifier.sync(ctx)
            } label: { Label("Удалить", systemImage: "trash") }
        }
    }
}

struct AddEventSheet: View {
    let event: SparkEvent?
    @State private var date: Date
    @State private var title: String
    @State private var emoji: String
    @State private var note: String
    @State private var category: EventCategory
    @State private var yearly: Bool
    @Environment(\.modelContext) private var ctx

    init(event: SparkEvent?, date: Date) {
        self.event = event
        _date = State(initialValue: event?.date ?? date)
        _title = State(initialValue: event?.title ?? "")
        _emoji = State(initialValue: event?.emoji ?? "⭐️")
        _note = State(initialValue: event?.note ?? "")
        _category = State(initialValue: event?.cat ?? .general)
        _yearly = State(initialValue: event?.repeatsYearly ?? false)
    }

    var body: some View {
        ZStack {
            SparkBackground()
            ScrollView {
                VStack(spacing: 14) {
                    SheetBar(title: event == nil ? "Новое событие" : "Изменить", saveEnabled: !title.isEmpty, onSave: save)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(presets, id: \.title) { p in
                                Chip(text: "\(p.emoji) \(p.title)") {
                                    emoji = p.emoji; title = p.title; category = p.cat; yearly = p.yearly
                                }
                            }
                        }
                    }
                    HStack {
                        TextField("", text: $emoji).frame(width: 40).multilineTextAlignment(.center)
                        TextField("Название", text: $title)
                    }.sparkField()
                    DatePicker("Дата", selection: $date, displayedComponents: .date).sparkField()
                    Toggle("Повторять каждый год", isOn: $yearly).tint(Theme.accent).sparkField()
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(EventCategory.allCases) { c in
                                Chip(text: c.title, selected: category == c) { category = c }
                            }
                        }
                    }
                    TextField("Заметка", text: $note, axis: .vertical).sparkField()
                    Text("Напомню за 7, 3, 1 день и в день события в 9:00")
                        .font(.caption).foregroundStyle(.white.opacity(0.6))
                }
                .padding(16).foregroundStyle(.white)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func save() {
        if let e = event {
            e.title = title; e.emoji = emoji; e.date = date; e.note = note
            e.category = category.rawValue; e.repeatsYearly = yearly
        } else {
            ctx.insert(SparkEvent(title: title, emoji: emoji, date: date, note: note,
                                  category: category.rawValue, repeatsYearly: yearly))
        }
        Notifier.sync(ctx)
    }
}

struct ImportSheet: View {
    let sync: CalendarSync
    @Environment(\.modelContext) private var ctx
    @Query private var existing: [SparkEvent]
    @State private var items: [EKEvent] = []
    @State private var picked: Set<String> = []
    @State private var loaded = false

    private func key(_ e: EKEvent) -> String {
        "\(e.calendarItemIdentifier)-\(Int(e.startDate.timeIntervalSince1970))"
    }

    var body: some View {
        ZStack {
            SparkBackground()
            VStack(spacing: 12) {
                SheetBar(title: "Из календаря iPhone", saveEnabled: !picked.isEmpty) {
                    for e in items where picked.contains(key(e)) {
                        if existing.contains(where: { $0.ekKey == key(e) }) { continue }
                        ctx.insert(SparkEvent(title: e.title ?? "Событие", emoji: "📅",
                                              date: e.startDate, ekKey: key(e)))
                    }
                    Notifier.sync(ctx)
                }
                if loaded && items.isEmpty {
                    Text("Событий нет или нет доступа.\nНастройки → Spark → Календари")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white.opacity(0.6)).padding(.top, 40)
                }
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(items, id: \.self) { e in
                            Button {
                                if picked.contains(key(e)) { picked.remove(key(e)) } else { picked.insert(key(e)) }
                            } label: {
                                HStack {
                                    Image(systemName: picked.contains(key(e)) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(Theme.accent)
                                    VStack(alignment: .leading) {
                                        Text(e.title ?? "").font(.headline)
                                        Text(e.startDate.formatted(.dateTime.day().month().year()))
                                            .font(.caption).foregroundStyle(.white.opacity(0.6))
                                    }
                                    Spacer()
                                }
                                .glass(16)
                            }
                        }
                    }
                }
            }
            .padding(16).foregroundStyle(.white)
        }
        .preferredColorScheme(.dark)
        .task { items = await sync.upcoming(); loaded = true }
    }
}
