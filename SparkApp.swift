import SwiftUI
import SwiftData

@main
struct SparkApp: App {
    init() { Notifier.requestAuth() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.locale, Locale(identifier: "ru_RU"))
        }
        .modelContainer(for: [SparkEvent.self, Workout.self, ExerciseEntry.self, WorkoutTemplate.self,
                              Gift.self, HerDate.self, HerFact.self,
                              TaskItem.self, Expense.self, PlanDay.self, DayMark.self])
    }
}
