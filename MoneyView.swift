import SwiftUI
import SwiftData
import Charts

struct MoneyView: View {
    @Environment(\.modelContext) private var ctx
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @AppStorage("monthBudget") private var budget: Double = 0
    @State private var month = Date()
    @State private var showAdd = false
    @State private var editing: Expense?
    @State private var showBudget = false
    @State private var budgetText = ""

    private struct CatSum: Identifiable { let id = UUID(); let name: String; let sum: Double }

    private var monthItems: [Expense] {
        expenses.filter { Calendar.current.isDate($0.date, equalTo: month, toGranularity: .month) }
    }
    private var total: Double { monthItems.reduce(0) { $0 + $1.amount } }
    private var byCat: [CatSum] {
        Dictionary(grouping: monthItems, by: { $0.category })
            .map { CatSum(name: $0.key, sum: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.sum > $1.sum }
    }

    private func shift(_ v: Int) {
        if let m = Calendar.current.date(byAdding: .month, value: v, to: month) { month = m }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text("Деньги").font(.title2.bold())
                    Spacer()
                    IconButton(name: "plus") { showAdd = true }
                }
                monthSwitcher
                summaryCard
                if !byCat.isEmpty { chartCard }
                SectionTitle("Расходы")
                if monthItems.isEmpty {
                    Text("Пока пусто").foregroundStyle(.white.opacity(0.5))
                        .frame(maxWidth: .infinity).glass(18)
                }
                ForEach(monthItems) { e in row(e) }
            }
            .padding(.horizontal, 16).padding(.bottom, 12)
            .foregroundStyle(.white)
        }
        .sheet(isPresented: $showAdd) { AddExpenseSheet(expense: nil) }
        .sheet(item: $editing) { AddExpenseSheet(expense: $0) }
        .alert("Бюджет на месяц", isPresented: $showBudget) {
            TextField("Сумма", text: $budgetText).keyboardType(.decimalPad)
            Button("Сохранить") {
                budget = Double(budgetText.replacingOccurrences(of: ",", with: ".")) ?? 0
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    private var monthSwitcher: some View {
        HStack {
            Button { shift(-1) } label: { Image(systemName: "chevron.left") }
            Spacer()
            Text(month.formatted(.dateTime.month(.wide).year()).capitalized).font(.headline)
            Spacer()
            Button { shift(1) } label: { Image(systemName: "chevron.right") }
        }
        .foregroundStyle(.white)
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Потрачено").font(.caption).foregroundStyle(.white.opacity(0.6))
            Text(money(total)).font(.system(size: 34, weight: .bold, design: .rounded))
            if budget > 0 {
                let ratio = total / budget
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.12))
                        Capsule()
                            .fill(ratio > 1 ? Color(red: 1.0, green: 0.45, blue: 0.5) : Theme.accent)
                            .frame(width: g.size.width * min(1, ratio))
                    }
                }
                .frame(height: 10)
                HStack {
                    Text("Бюджет \(money(budget))").font(.caption).foregroundStyle(.white.opacity(0.6))
                    Spacer()
                    Text(budget >= total ? "Осталось \(money(budget - total))" : "Перерасход \(money(total - budget))")
                        .font(.caption.bold())
                }
            }
            Button(budget > 0 ? "Изменить бюджет" : "Задать бюджет на месяц") {
                budgetText = budget > 0 ? budget.formatted(.number.grouping(.never)) : ""
                showBudget = true
            }
            .font(.subheadline).foregroundStyle(Theme.accent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass()
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("По категориям").font(.headline)
            Chart(byCat) { c in
                BarMark(x: .value("Сумма", c.sum), y: .value("Категория", "\(catEmoji(c.name)) \(c.name)"))
                    .foregroundStyle(Theme.accent)
                    .annotation(position: .trailing) {
                        Text(money(c.sum)).font(.caption2).foregroundStyle(.white.opacity(0.7))
                    }
            }
            .chartXAxis(.hidden)
            .frame(height: CGFloat(byCat.count) * 38 + 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass()
    }

    private func row(_ e: Expense) -> some View {
        HStack(spacing: 12) {
            Text(catEmoji(e.category)).font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.title.isEmpty ? e.category : e.title).font(.headline)
                Text(e.date.formatted(.dateTime.day().month(.abbreviated)))
                    .font(.caption).foregroundStyle(.white.opacity(0.6))
            }
            Spacer()
            Text(money(e.amount)).font(.subheadline.bold())
        }
        .glass(16)
        .contentShape(Rectangle())
        .onTapGesture { editing = e }
        .contextMenu {
            Button(role: .destructive) { ctx.delete(e) } label: { Label("Удалить", systemImage: "trash") }
        }
    }
}

struct AddExpenseSheet: View {
    let expense: Expense?
    @State private var amount: String
    @State private var title: String
    @State private var category: String
    @State private var date: Date
    @Environment(\.modelContext) private var ctx

    init(expense: Expense?) {
        self.expense = expense
        _amount = State(initialValue: expense == nil ? "" : (expense?.amount ?? 0).formatted(.number.grouping(.never)))
        _title = State(initialValue: expense?.title ?? "")
        _category = State(initialValue: expense?.category ?? "Еда")
        _date = State(initialValue: expense?.date ?? Date())
    }

    private var value: Double { Double(amount.replacingOccurrences(of: ",", with: ".")) ?? 0 }

    var body: some View {
        ZStack {
            SparkBackground()
            ScrollView {
                VStack(spacing: 14) {
                    SheetBar(title: expense == nil ? "Расход" : "Изменить", saveEnabled: value > 0, onSave: save)
                    TextField("Сумма", text: $amount)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .sparkField()
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(expenseCategories, id: \.self) { c in
                                Chip(text: "\(catEmoji(c)) \(c)", selected: category == c) { category = c }
                            }
                        }
                    }
                    TextField("На что (необязательно)", text: $title).sparkField()
                    DatePicker("Дата", selection: $date, displayedComponents: .date).sparkField()
                }
                .padding(16).foregroundStyle(.white)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func save() {
        if let e = expense {
            e.amount = value; e.title = title; e.category = category; e.date = date
        } else {
            ctx.insert(Expense(title: title, amount: value, date: date, category: category))
        }
    }
}
