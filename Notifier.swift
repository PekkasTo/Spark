import Foundation
import SwiftData
import UserNotifications

enum Notifier {
    static func requestAuth() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    private struct Item {
        let id: String
        let comps: DateComponents
        let fire: Date
        let title: String
        let body: String
    }

    /// Пересобирает все напоминания (лимит iOS — 64, берём ближайшие 60)
    static func sync(_ ctx: ModelContext) {
        try? ctx.save()
        let events = (try? ctx.fetch(FetchDescriptor<SparkEvent>())) ?? []
        let hers = (try? ctx.fetch(FetchDescriptor<HerDate>())) ?? []
        let cal = Calendar.current
        var all: [Item] = []
        let hour = UserDefaults.standard.object(forKey: "notifyHour") as? Int ?? 9
        let evOffsets = (UserDefaults.standard.string(forKey: "eventOffsets") ?? "7,3,1,0")
            .split(separator: ",").compactMap { Int($0) }

        func add(uid: UUID, base: Date, yearly: Bool, offsets: [Int], title: String, body: (Int) -> String) {
            for occ in occurrences(of: base, yearly: yearly, count: 2) {
                for off in offsets {
                    guard let day = cal.date(byAdding: .day, value: -off, to: occ) else { continue }
                    var c = cal.dateComponents([.year, .month, .day], from: day)
                    c.hour = hour; c.minute = 0
                    guard let fire = cal.date(from: c), fire > Date() else { continue }
                    all.append(Item(id: "ev|\(uid.uuidString)|\(Int(occ.timeIntervalSince1970))|\(off)",
                                    comps: c, fire: fire, title: title, body: body(off)))
                }
            }
        }

        for e in events {
            add(uid: e.uid, base: e.date, yearly: e.repeatsYearly, offsets: evOffsets,
                title: "\(e.emoji) \(e.title)") { off in
                off == 0 ? "Сегодня!" : (off == 1 ? "Завтра" : "Через \(off) дн.")
            }
        }
        // Для скрытого раздела текст нейтральный, чтобы не раскрывать его на экране блокировки
        for h in hers {
            add(uid: h.uid, base: h.date, yearly: h.yearly, offsets: [14, 7, 3, 1, 0],
                title: "Spark") { off in
                off == 0 ? "Сегодня важная дата" : "Скоро важная дата — через \(off) дн."
            }
        }

        let list = Array(all.sorted { $0.fire < $1.fire }.prefix(60))
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { reqs in
            let old = reqs.map { $0.identifier }.filter { $0 != "rest-timer" }
            center.removePendingNotificationRequests(withIdentifiers: old)
            for p in list {
                let c = UNMutableNotificationContent()
                c.title = p.title; c.body = p.body; c.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: p.comps, repeats: false)
                center.add(UNNotificationRequest(identifier: p.id, content: c, trigger: trigger))
            }
        }
    }
}
