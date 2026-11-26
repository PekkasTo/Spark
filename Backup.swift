import Foundation
import SwiftData

struct BackupData: Codable {
    struct E: Codable {
        var title: String; var emoji: String; var date: Date; var note: String
        var category: String; var repeatsYearly: Bool
    }
    struct X: Codable { var name: String; var sets: Int; var reps: Int; var weight: Double; var order: Int }
    struct W: Codable { var date: Date; var title: String; var note: String; var exercises: [X] }
    struct G: Codable {
        var title: String; var price: Double; var date: Date; var given: Bool
        var note: String; var priority: Int; var url: String?
    }
    struct H: Codable { var title: String; var emoji: String; var note: String; var date: Date; var yearly: Bool }
    struct F: Codable { var title: String; var value: String }
    struct T: Codable { var name: String; var exercisesText: String }
    struct TK: Codable {
        var title: String; var note: String; var due: Date?; var priority: Int
        var done: Bool; var doneDate: Date?; var repeatRule: String
    }
    struct EX: Codable { var title: String; var amount: Double; var date: Date; var category: String }
    struct PD: Codable { var weekday: Int; var title: String }
    struct MK: Codable { var day: Date; var emoji: String; var colorIdx: Int }

    var events: [E] = []
    var workouts: [W] = []
    var gifts: [G] = []
    var herDates: [H] = []
    var herFacts: [F] = []
    var templates: [T] = []
    var tasks: [TK]? = nil
    var expenses: [EX]? = nil
    var plan: [PD]? = nil
    var marks: [MK]? = nil
}

enum BackupManager {
    static func export(_ ctx: ModelContext) throws -> URL {
        var b = BackupData()
        b.events = try ctx.fetch(FetchDescriptor<SparkEvent>()).map {
            BackupData.E(title: $0.title, emoji: $0.emoji, date: $0.date, note: $0.note,
                         category: $0.category, repeatsYearly: $0.repeatsYearly)
        }
        b.workouts = try ctx.fetch(FetchDescriptor<Workout>()).map { w in
            BackupData.W(date: w.date, title: w.title, note: w.note,
                         exercises: w.sortedExercises.map {
                             BackupData.X(name: $0.name, sets: $0.sets, reps: $0.reps, weight: $0.weight, order: $0.order)
                         })
        }
        b.gifts = try ctx.fetch(FetchDescriptor<Gift>()).map {
            BackupData.G(title: $0.title, price: $0.price, date: $0.date, given: $0.given,
                         note: $0.note, priority: $0.priority, url: $0.url)
        }
        b.herDates = try ctx.fetch(FetchDescriptor<HerDate>()).map {
            BackupData.H(title: $0.title, emoji: $0.emoji, note: $0.note, date: $0.date, yearly: $0.yearly)
        }
        b.herFacts = try ctx.fetch(FetchDescriptor<HerFact>()).map { BackupData.F(title: $0.title, value: $0.value) }
        b.templates = try ctx.fetch(FetchDescriptor<WorkoutTemplate>()).map {
            BackupData.T(name: $0.name, exercisesText: $0.exercisesText)
        }
        b.tasks = try ctx.fetch(FetchDescriptor<TaskItem>()).map {
            BackupData.TK(title: $0.title, note: $0.note, due: $0.due, priority: $0.priority,
                          done: $0.done, doneDate: $0.doneDate, repeatRule: $0.repeatRule)
        }
        b.expenses = try ctx.fetch(FetchDescriptor<Expense>()).map {
            BackupData.EX(title: $0.title, amount: $0.amount, date: $0.date, category: $0.category)
        }
        b.plan = try ctx.fetch(FetchDescriptor<PlanDay>()).map { BackupData.PD(weekday: $0.weekday, title: $0.title) }
        b.marks = try ctx.fetch(FetchDescriptor<DayMark>()).map { BackupData.MK(day: $0.day, emoji: $0.emoji, colorIdx: $0.colorIdx) }

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted]
        let stamp = Date().formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Spark-backup-\(stamp).json")
        try enc.encode(b).write(to: url)
        return url
    }

    static func decode(_ data: Data) throws -> BackupData {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return try dec.decode(BackupData.self, from: data)
    }

    static func restore(_ b: BackupData, _ ctx: ModelContext) {
        try? ctx.delete(model: SparkEvent.self)
        try? ctx.delete(model: ExerciseEntry.self)
        try? ctx.delete(model: Workout.self)
        try? ctx.delete(model: Gift.self)
        try? ctx.delete(model: HerDate.self)
        try? ctx.delete(model: HerFact.self)
        try? ctx.delete(model: WorkoutTemplate.self)
        try? ctx.delete(model: TaskItem.self)
        try? ctx.delete(model: Expense.self)
        try? ctx.delete(model: PlanDay.self)
        try? ctx.delete(model: DayMark.self)

        for e in b.events {
            ctx.insert(SparkEvent(title: e.title, emoji: e.emoji, date: e.date, note: e.note,
                                  category: e.category, repeatsYearly: e.repeatsYearly))
        }
        for w in b.workouts {
            let nw = Workout(date: w.date, title: w.title, note: w.note)
            ctx.insert(nw)
            var entries: [ExerciseEntry] = []
            for x in w.exercises {
                let en = ExerciseEntry(name: x.name, sets: x.sets, reps: x.reps, weight: x.weight, order: x.order)
                ctx.insert(en)
                entries.append(en)
            }
            nw.exercises = entries
        }
        for g in b.gifts {
            ctx.insert(Gift(title: g.title, price: g.price, date: g.date, given: g.given,
                            note: g.note, priority: g.priority, url: g.url ?? ""))
        }
        for h in b.herDates {
            ctx.insert(HerDate(title: h.title, emoji: h.emoji, date: h.date, note: h.note, yearly: h.yearly))
        }
        for f in b.herFacts { ctx.insert(HerFact(title: f.title, value: f.value)) }
        for t in b.templates { ctx.insert(WorkoutTemplate(name: t.name, exercisesText: t.exercisesText)) }
        for t in b.tasks ?? [] {
            let n = TaskItem(title: t.title, note: t.note, due: t.due, priority: t.priority, repeatRule: t.repeatRule)
            n.done = t.done; n.doneDate = t.doneDate
            ctx.insert(n)
        }
        for x in b.expenses ?? [] {
            ctx.insert(Expense(title: x.title, amount: x.amount, date: x.date, category: x.category))
        }
        for p in b.plan ?? [] { ctx.insert(PlanDay(weekday: p.weekday, title: p.title)) }
        for m in b.marks ?? [] { ctx.insert(DayMark(day: m.day, emoji: m.emoji, colorIdx: m.colorIdx)) }
        Notifier.sync(ctx)
    }
}
