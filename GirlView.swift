import SwiftUI
import SwiftData

struct GiftTarget: Identifiable { let id = UUID(); let gift: Gift?; let given: Bool }
struct DateTarget: Identifiable { let id = UUID(); let item: HerDate? }
struct FactTarget: Identifiable { let id = UUID(); let item: HerFact? }

struct GirlView: View {
    @Environment(\.modelContext) private var ctx
    @Query(sort: \Gift.date, order: .reverse) private var gifts: [Gift]
    @Query private var dates: [HerDate]
    @Query private var facts: [HerFact]
    @State private var tab = 0
    @State private var giftTarget: GiftTarget?
    @State private var dateTarget: DateTarget?
    @State private var factTarget: FactTarget?
    @AppStorage("giftBudget") private var giftBudget: Double = 0
    @State private var showBudget = false
    @State private var budgetText = ""

    private var given: [Gift] { gifts.filter { $0.given } }
    private var ideas: [Gift] {
        gifts.filter { !$0.given }.sorted { ($0.priority, $0.price) > ($1.priority, $1.price) }
    }
    private var spentTotal: Double { given.reduce(0) { $0 + $1.price } }
    private var spentYear: Double {
        given.filter { Calendar.current.isDate($0.date, equalTo: Date(), toGranularity: .year) }
            .reduce(0) { $0 + $1.price }
    }
    private var ideasSum: Double { ideas.reduce(0) { $0 + $1.price } }
    private var sortedDates: [HerDate] { dates.sorted { $0.nextDate < $1.nextDate } }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text("Она").font(.title2.bold())
                    Spacer()
                    IconButton(name: "plus") { addTapped() }
                }
                HStack(spacing: 10) {
                    stat("За год", money(spentYear))
                    stat("Всего", money(spentTotal))
                    stat("Идеи на", money(ideasSum))
                }
                budgetCard
                Picker("", selection: $tab) {
                    Text("Подарено").tag(0)
                    Text("Идеи").tag(1)
                    Text("Даты").tag(2)
                    Text("О ней").tag(3)
                }
                .pickerStyle(.segmented)

                switch tab {
                case 0: givenHistory
                case 1: giftList(ideas, empty: "Добавь идеи, что можно подарить")
                case 2: datesList
                default: factsList
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 12)
            .foregroundStyle(.white)
        }
        .sheet(item: $giftTarget) { AddGiftSheet(gift: $0.gift, startAsGiven: $0.given) }
        .sheet(item: $dateTarget) { AddHerDateSheet(item: $0.item) }
        .sheet(item: $factTarget) { AddFactSheet(item: $0.item) }
        .alert("Бюджет на подарки в год", isPresented: $showBudget) {
            TextField("Сумма", text: $budgetText).keyboardType(.decimalPad)
            Button("Сохранить") { giftBudget = Double(budgetText.replacingOccurrences(of: ",", with: ".")) ?? 0 }
            Button("Отмена", role: .cancel) {}
        }
    }

    private var budgetCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            if giftBudget > 0 {
                let ratio = spentYear / giftBudget
                HStack {
                    Text("Бюджет на год").font(.caption).foregroundStyle(.white.opacity(0.6))
                    Spacer()
                    Text(spentYear <= giftBudget ? "Осталось \(money(giftBudget - spentYear))"
                         : "Перерасход \(money(spentYear - giftBudget))").font(.caption.bold())
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.12))
                        Capsule().fill(ratio > 1 ? Color(red: 1.0, green: 0.45, blue: 0.5) : Theme.accent)
                            .frame(width: g.size.width * min(1, ratio))
                    }
                }
                .frame(height: 8)
            }
            Button(giftBudget > 0 ? "Изменить бюджет" : "Задать бюджет на подарки в год") {
                budgetText = giftBudget > 0 ? giftBudget.formatted(.number.grouping(.never)) : ""
                showBudget = true
            }
            .font(.subheadline).foregroundStyle(Theme.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass(16)
    }

    @ViewBuilder private var givenHistory: some View {
        if given.isEmpty { emptyCard("Пока пусто") }
        let years = Array(Set(given.map { Calendar.current.component(.year, from: $0.date) })).sorted(by: >)
        ForEach(years, id: \.self) { y in
            let list = given.filter { Calendar.current.component(.year, from: $0.date) == y }
            SectionTitle("\(String(y)) · \(money(list.reduce(0) { $0 + $1.price }))")
            giftRows(list)
        }
    }

    private func addTapped() {
        switch tab {
        case 0: giftTarget = GiftTarget(gift: nil, given: true)
        case 1: giftTarget = GiftTarget(gift: nil, given: false)
        case 2: dateTarget = DateTarget(item: nil)
        default: factTarget = FactTarget(item: nil)
        }
    }

    private func stat(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading) {
            Text(t).font(.caption).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
            Text(v).font(.system(size: 17, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.5).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading).glass(16)
    }

    private func emptyCard(_ text: String) -> some View {
        Text(text).foregroundStyle(.white.opacity(0.5)).frame(maxWidth: .infinity).glass(18)
    }

    @ViewBuilder
    private func giftList(_ list: [Gift], empty: String) -> some View {
        if list.isEmpty { emptyCard(empty) }
        giftRows(list)
    }

    @ViewBuilder
    private func giftRows(_ list: [Gift]) -> some View {
        ForEach(list) { g in
            HStack(spacing: 12) {
                Text(g.given ? "🎁" : "💡").font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(g.title).font(.headline)
                    if g.given {
                        Text(g.date.formatted(.dateTime.day().month(.abbreviated).year()))
                            .font(.caption).foregroundStyle(.white.opacity(0.6))
                    } else {
                        Text(stars(g.priority)).font(.caption).foregroundStyle(Theme.accent)
                    }
                    if !g.note.isEmpty {
                        Text(g.note).font(.caption).foregroundStyle(.white.opacity(0.5))
                    }
                }
                Spacer()
                if let u = linkURL(g.url) {
                    Link(destination: u) {
                        Image(systemName: "link").foregroundStyle(Theme.accent).padding(8)
                    }
                }
                Text(money(g.price)).font(.subheadline.bold()).foregroundStyle(Theme.accent)
            }
            .glass(18)
            .contentShape(Rectangle())
            .onTapGesture { giftTarget = GiftTarget(gift: g, given: g.given) }
            .contextMenu {
                if !g.given {
                    Button { g.given = true; g.date = Date() } label: {
                        Label("Отметить подаренным", systemImage: "gift")
                    }
                }
                Button(role: .destructive) { ctx.delete(g) } label: {
                    Label("Удалить", systemImage: "trash")
                }
            }
        }
    }

    @ViewBuilder private var datesList: some View {
        if dates.isEmpty { emptyCard("Добавь важные даты: день рождения, годовщину") }
        ForEach(sortedDates) { d in
            let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: Date()),
                                                       to: Calendar.current.startOfDay(for: d.nextDate)).day ?? 0
            HStack(spacing: 12) {
                Text(d.emoji).font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(d.title).font(.headline)
                    Text(d.nextDate.formatted(.dateTime.day().month(.wide)))
                        .font(.caption).foregroundStyle(.white.opacity(0.6))
                    if !d.note.isEmpty {
                        Text(d.note).font(.caption).foregroundStyle(.white.opacity(0.5))
                    }
                }
                Spacer()
                Text(days == 0 ? "Сегодня" : (days < 0 ? "Прошло" : "через \(days) дн."))
                    .font(.caption.bold())
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(Theme.accent2.opacity(0.5)))
            }
            .glass(18)
            .contentShape(Rectangle())
            .onTapGesture { dateTarget = DateTarget(item: d) }
            .contextMenu {
                Button(role: .destructive) { ctx.delete(d); Notifier.sync(ctx) } label: {
                    Label("Удалить", systemImage: "trash")
                }
            }
        }
        if !dates.isEmpty {
            Text("Напоминания приходят за 14, 7, 3, 1 день и в день даты. Текст нейтральный, чтобы не раскрывать раздел.")
                .font(.caption).foregroundStyle(.white.opacity(0.5))
        }
    }

    @ViewBuilder private var factsList: some View {
        if facts.isEmpty { emptyCard("Размеры, любимые вещи, аллергии, цвета…") }
        ForEach(facts) { f in
            HStack {
                Text(f.title).font(.subheadline).foregroundStyle(.white.opacity(0.7))
                Spacer()
                Text(f.value).font(.headline)
            }
            .glass(16)
            .contentShape(Rectangle())
            .onTapGesture { factTarget = FactTarget(item: f) }
            .contextMenu {
                Button(role: .destructive) { ctx.delete(f) } label: { Label("Удалить", systemImage: "trash") }
            }
        }
    }
}

struct AddGiftSheet: View {
    let gift: Gift?
    @State private var given: Bool
    @State private var title: String
    @State private var price: String
    @State private var date: Date
    @State private var note: String
    @State private var priority: Int
    @State private var url: String
    @Environment(\.modelContext) private var ctx

    init(gift: Gift?, startAsGiven: Bool) {
        self.gift = gift
        _given = State(initialValue: gift?.given ?? startAsGiven)
        _title = State(initialValue: gift?.title ?? "")
        _price = State(initialValue: (gift == nil || gift?.price == 0) ? ""
                       : (gift?.price ?? 0).formatted(.number.grouping(.never)))
        _date = State(initialValue: gift?.date ?? Date())
        _note = State(initialValue: gift?.note ?? "")
        _priority = State(initialValue: gift?.priority ?? 2)
        _url = State(initialValue: gift?.url ?? "")
    }

    var body: some View {
        ZStack {
            SparkBackground()
            ScrollView {
                VStack(spacing: 14) {
                    SheetBar(title: gift == nil ? "Подарок" : "Изменить", saveEnabled: !title.isEmpty, onSave: save)
                    Picker("", selection: $given) {
                        Text("Подарил").tag(true)
                        Text("Идея").tag(false)
                    }.pickerStyle(.segmented)
                    TextField("Что за подарок", text: $title).sparkField()
                    TextField("Цена, ₽", text: $price).keyboardType(.decimalPad).sparkField()
                    if given {
                        DatePicker("Когда подарил", selection: $date, displayedComponents: .date).sparkField()
                    } else {
                        HStack {
                            Text("Приоритет")
                            Spacer()
                            ForEach(1...3, id: \.self) { n in
                                Chip(text: String(repeating: "★", count: n), selected: priority == n) { priority = n }
                            }
                        }
                        .sparkField()
                    }
                    TextField("Ссылка на товар", text: $url)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .sparkField()
                    TextField("Заметка / повод", text: $note, axis: .vertical).sparkField()
                }
                .padding(16).foregroundStyle(.white)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func save() {
        let p = Double(price.replacingOccurrences(of: ",", with: ".")) ?? 0
        if let g = gift {
            g.title = title; g.price = p; g.given = given; g.note = note; g.priority = priority; g.url = url
            if given { g.date = date }
        } else {
            ctx.insert(Gift(title: title, price: p, date: date, given: given, note: note, priority: priority, url: url))
        }
    }
}

struct AddHerDateSheet: View {
    let item: HerDate?
    @State private var title: String
    @State private var emoji: String
    @State private var date: Date
    @State private var note: String
    @State private var yearly: Bool
    @Environment(\.modelContext) private var ctx

    private let presets: [(String, String)] = [("🎂", "День рождения"), ("💍", "Годовщина"), ("💑", "Первое свидание"), ("🌹", "Другое")]

    init(item: HerDate?) {
        self.item = item
        _title = State(initialValue: item?.title ?? "")
        _emoji = State(initialValue: item?.emoji ?? "💝")
        _date = State(initialValue: item?.date ?? Date())
        _note = State(initialValue: item?.note ?? "")
        _yearly = State(initialValue: item?.yearly ?? true)
    }

    var body: some View {
        ZStack {
            SparkBackground()
            ScrollView {
                VStack(spacing: 14) {
                    SheetBar(title: item == nil ? "Важная дата" : "Изменить", saveEnabled: !title.isEmpty, onSave: save)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(presets, id: \.1) { p in
                                Chip(text: "\(p.0) \(p.1)") { emoji = p.0; title = p.1 }
                            }
                        }
                    }
                    HStack {
                        TextField("", text: $emoji).frame(width: 40).multilineTextAlignment(.center)
                        TextField("Название", text: $title)
                    }.sparkField()
                    DatePicker("Дата", selection: $date, displayedComponents: .date).sparkField()
                    Toggle("Повторять каждый год", isOn: $yearly).tint(Theme.accent).sparkField()
                    TextField("Заметка", text: $note, axis: .vertical).sparkField()
                }
                .padding(16).foregroundStyle(.white)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func save() {
        if let d = item {
            d.title = title; d.emoji = emoji; d.date = date; d.note = note; d.yearly = yearly
        } else {
            ctx.insert(HerDate(title: title, emoji: emoji, date: date, note: note, yearly: yearly))
        }
        Notifier.sync(ctx)
    }
}

struct AddFactSheet: View {
    let item: HerFact?
    @State private var title: String
    @State private var value: String
    @Environment(\.modelContext) private var ctx

    private let presets = ["Размер кольца", "Размер одежды", "Размер обуви", "Любимые цветы", "Любимый цвет", "Аллергии", "Духи"]

    init(item: HerFact?) {
        self.item = item
        _title = State(initialValue: item?.title ?? "")
        _value = State(initialValue: item?.value ?? "")
    }

    var body: some View {
        ZStack {
            SparkBackground()
            ScrollView {
                VStack(spacing: 14) {
                    SheetBar(title: item == nil ? "О ней" : "Изменить", saveEnabled: !title.isEmpty && !value.isEmpty, onSave: save)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack { ForEach(presets, id: \.self) { p in Chip(text: p) { title = p } } }
                    }
                    TextField("Что", text: $title).sparkField()
                    TextField("Значение", text: $value).sparkField()
                }
                .padding(16).foregroundStyle(.white)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func save() {
        if let f = item { f.title = title; f.value = value }
        else { ctx.insert(HerFact(title: title, value: value)) }
    }
}
