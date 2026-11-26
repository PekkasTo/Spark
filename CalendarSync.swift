import Foundation
import EventKit

final class CalendarSync {
    let store = EKEventStore()

    func requestAccess() async -> Bool {
        (try? await store.requestFullAccessToEvents()) ?? false
    }

    /// События из календаря iPhone на год вперёд
    func upcoming() async -> [EKEvent] {
        guard await requestAccess() else { return [] }
        let end = Calendar.current.date(byAdding: .year, value: 1, to: Date())!
        let pred = store.predicateForEvents(withStart: Date(), end: end, calendars: nil)
        return store.events(matching: pred).sorted { $0.startDate < $1.startDate }
    }

    /// Отправить событие Spark в календарь iPhone
    func export(_ e: SparkEvent) async -> Bool {
        guard await requestAccess() else { return false }
        let ev = EKEvent(eventStore: store)
        ev.title = "\(e.emoji) \(e.title)"
        ev.startDate = e.date
        ev.endDate = e.date
        ev.isAllDay = true
        ev.notes = e.note
        ev.calendar = store.defaultCalendarForNewEvents
        do { try store.save(ev, span: .thisEvent); return true } catch { return false }
    }
}
