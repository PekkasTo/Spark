import Foundation
import SwiftData
import SwiftUI

enum EventCategory: String, CaseIterable, Identifiable {
    case general, work, family, health, money, travel
    var id: String { rawValue }
    var title: String {
        switch self {
        case .general: "Общее"; case .work: "Работа"; case .family: "Семья"
        case .health: "Здоровье"; case .money: "Финансы"; case .travel: "Поездки"
        }
    }
    var color: Color {
        switch self {
        case .general: Color(red: 0.66, green: 0.55, blue: 1.0)
        case .work: Color(red: 0.40, green: 0.70, blue: 1.0)
        case .family: Color(red: 1.0, green: 0.50, blue: 0.70)
        case .health: Color(red: 0.40, green: 0.85, blue: 0.55)
        case .money: Color(red: 1.0, green: 0.80, blue: 0.35)
        case .travel: Color(red: 1.0, green: 0.60, blue: 0.35)
        }
    }
}

/// Ближайшие даты события (для повторяющихся — следующие годовщины)
func occurrences(of date: Date, yearly: Bool, count: Int = 2, from ref: Date = Date()) -> [Date] {
    let cal = Calendar.current
    let today = cal.startOfDay(for: ref)
    let start = cal.startOfDay(for: date)
    guard yearly else { return start >= today ? [date] : [] }
    let dc = cal.dateComponents([.month, .day], from: date)
    let firstYear = cal.component(.year, from: today)
    var result: [Date] = []
    var year = firstYear
    while result.count < count && year < firstYear + 6 {
        var c = DateComponents()
        c.year = year; c.month = dc.month; c.day = dc.day
        if let d = cal.date(from: c), d >= today, d >= start { result.append(d) }
        year += 1
    }
    return result
}

@Model final class SparkEvent {
    var uid: UUID = UUID()
    var title: String = ""
    var emoji: String = "⭐️"
    var date: Date = Date()
    var note: String = ""
    var ekKey: String? = nil
    var category: String = "general"
    var repeatsYearly: Bool = false

    init(title: String, emoji: String, date: Date, note: String = "", ekKey: String? = nil,
         category: String = "general", repeatsYearly: Bool = false) {
        self.title = title; self.emoji = emoji; self.date = date; self.note = note
        self.ekKey = ekKey; self.category = category; self.repeatsYearly = repeatsYearly
    }

    var cat: EventCategory { EventCategory(rawValue: category) ?? .general }

    var nextDate: Date { occurrences(of: date, yearly: repeatsYearly, count: 1).first ?? date }

    func occurs(on day: Date) -> Bool {
        if !repeatsYearly { return date.isSameDay(day) }
        let cal = Calendar.current
        return cal.component(.month, from: date) == cal.component(.month, from: day)
            && cal.component(.day, from: date) == cal.component(.day, from: day)
            && cal.startOfDay(for: day) >= cal.startOfDay(for: date)
    }
}

@Model final class Workout {
    var date: Date = Date()
    var title: String = ""
    var note: String = ""
    @Relationship(deleteRule: .cascade, inverse: \ExerciseEntry.workout)
    var exercises: [ExerciseEntry] = []

    init(date: Date, title: String, note: String = "") {
        self.date = date; self.title = title; self.note = note
    }

    var sortedExercises: [ExerciseEntry] { exercises.sorted { $0.order < $1.order } }
    var volume: Double { exercises.reduce(0) { $0 + Double($1.sets * $1.reps) * $1.weight } }
}

@Model final class ExerciseEntry {
    var name: String = ""
    var sets: Int = 0
    var reps: Int = 0
    var weight: Double = 0
    var order: Int = 0
    var workout: Workout? = nil

    init(name: String, sets: Int, reps: Int, weight: Double, order: Int) {
        self.name = name; self.sets = sets; self.reps = reps
        self.weight = weight; self.order = order
    }
}

@Model final class WorkoutTemplate {
    var name: String = ""
    var exercisesText: String = ""   // строки "название|подходы|повторы"
    init(name: String, exercisesText: String) { self.name = name; self.exercisesText = exercisesText }
}

@Model final class Gift {
    var title: String = ""
    var price: Double = 0
    var date: Date = Date()
    var given: Bool = false
    var note: String = ""
    var priority: Int = 2
    var url: String = ""

    init(title: String, price: Double, date: Date = Date(), given: Bool, note: String = "",
         priority: Int = 2, url: String = "") {
        self.title = title; self.price = price; self.date = date
        self.given = given; self.note = note; self.priority = priority; self.url = url
    }
}

@Model final class HerDate {
    var uid: UUID = UUID()
    var title: String = ""
    var emoji: String = "💝"
    var date: Date = Date()
    var note: String = ""
    var yearly: Bool = true
    init(title: String, emoji: String, date: Date, note: String = "", yearly: Bool = true) {
        self.title = title; self.emoji = emoji; self.date = date; self.note = note; self.yearly = yearly
    }
    var nextDate: Date { occurrences(of: date, yearly: yearly, count: 1).first ?? date }
}

@Model final class HerFact {
    var title: String = ""
    var value: String = ""
    init(title: String, value: String) { self.title = title; self.value = value }
}

@Model final class TaskItem {
    var title: String = ""
    var note: String = ""
    var due: Date? = nil
    var priority: Int = 2          // 1 низкий, 2 средний, 3 высокий
    var done: Bool = false
    var doneDate: Date? = nil
    var repeatRule: String = "none" // none, daily, weekly, monthly
    var createdAt: Date = Date()

    init(title: String, note: String = "", due: Date? = nil, priority: Int = 2, repeatRule: String = "none") {
        self.title = title; self.note = note; self.due = due
        self.priority = priority; self.repeatRule = repeatRule
    }
}

@Model final class Expense {
    var title: String = ""
    var amount: Double = 0
    var date: Date = Date()
    var category: String = "Другое"
    init(title: String, amount: Double, date: Date, category: String) {
        self.title = title; self.amount = amount; self.date = date; self.category = category
    }
}

@Model final class PlanDay {
    var weekday: Int = 2   // 1 = воскресенье … 7 = суббота
    var title: String = ""
    init(weekday: Int, title: String) { self.weekday = weekday; self.title = title }
}

let expenseCategories = ["Еда", "Транспорт", "Дом", "Отдых", "Здоровье", "Покупки", "Другое"]
func catEmoji(_ name: String) -> String {
    switch name {
    case "Еда": "🍔"; case "Транспорт": "🚌"; case "Дом": "🏠"; case "Отдых": "🎮"
    case "Здоровье": "💊"; case "Покупки": "🛍"; default: "💸"
    }
}

/// Оформление дня в календаре: эмодзи и/или цветная подсветка
@Model final class DayMark {
    var day: Date = Date()      // начало дня
    var emoji: String = ""
    var colorIdx: Int = -1      // -1 = без цвета
    init(day: Date, emoji: String, colorIdx: Int) {
        self.day = day; self.emoji = emoji; self.colorIdx = colorIdx
    }
}

let markColors: [Color] = [
    Color(red: 1.0, green: 0.35, blue: 0.40),   // красный
    Color(red: 1.0, green: 0.60, blue: 0.30),   // оранжевый
    Color(red: 1.0, green: 0.82, blue: 0.30),   // жёлтый
    Color(red: 0.40, green: 0.85, blue: 0.55),  // зелёный
    Color(red: 0.40, green: 0.70, blue: 1.0),   // синий
    Color(red: 1.0, green: 0.50, blue: 0.75),   // розовый
    Color(red: 0.66, green: 0.55, blue: 1.0)    // фиолетовый
]

struct DayDecor { let emoji: String; let color: Color? }

func decorFor(_ d: Date, _ marks: [DayMark]) -> DayDecor? {
    guard let m = marks.first(where: { $0.day.isSameDay(d) }) else { return nil }
    let color: Color? = (m.colorIdx >= 0 && m.colorIdx < markColors.count) ? markColors[m.colorIdx] : nil
    if m.emoji.isEmpty && color == nil { return nil }
    return DayDecor(emoji: m.emoji, color: color)
}
