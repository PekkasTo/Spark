import SwiftUI
import SwiftData

struct SearchSheet: View {
    let includeSecret: Bool
    let onPick: (Mode) -> Void
    @Environment(\.dismiss) private var dismiss
    @Query private var events: [SparkEvent]
    @Query private var tasks: [TaskItem]
    @Query private var workouts: [Workout]
    @Query private var expenses: [Expense]
    @Query private var gifts: [Gift]
    @Query private var herDates: [HerDate]
    @Query private var facts: [HerFact]
    @State private var text = ""

    struct Hit: Identifiable {
        let id = UUID()
        let icon: String
        let title: String
        let sub: String
        let mode: Mode
    }

    private func match(_ s: String) -> Bool { s.localizedCaseInsensitiveContains(text) }

    private var hits: [Hit] {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        var out: [Hit] = []
        for e in events where match(e.title) || match(e.note) {
            out.append(Hit(icon: e.emoji, title: e.title,
                           sub: "Событие · " + e.nextDate.formatted(.dateTime.day().month().year()), mode: .events))
        }
        for t in tasks where match(t.title) || match(t.note) {
            out.append(Hit(icon: t.done ? "✅" : "☑️", title: t.title, sub: "Задача", mode: .today))
        }
        for w in workouts where match(w.title) || match(w.note) || w.exercises.contains(where: { match($0.name) }) {
            out.append(Hit(icon: "🏋️", title: w.title,
                           sub: "Тренировка · " + w.date.formatted(.dateTime.day().month().year()), mode: .workouts))
        }
        for x in expenses where match(x.title) || match(x.category) {
            out.append(Hit(icon: catEmoji(x.category), title: x.title.isEmpty ? x.category : x.title,
                           sub: "Расход · " + money(x.amount), mode: .money))
        }
        if includeSecret {
            for g in gifts where match(g.title) || match(g.note) {
                out.append(Hit(icon: g.given ? "🎁" : "💡", title: g.title, sub: "Подарок · " + money(g.price), mode: .girl))
            }
            for d in herDates where match(d.title) || match(d.note) {
                out.append(Hit(icon: d.emoji, title: d.title, sub: "Дата", mode: .girl))
            }
            for f in facts where match(f.title) || match(f.value) {
                out.append(Hit(icon: "📝", title: f.title, sub: f.value, mode: .girl))
            }
        }
        return out
    }

    var body: some View {
        ZStack {
            SparkBackground()
            VStack(spacing: 12) {
                HStack {
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(.white.opacity(0.5))
                        TextField("Поиск по всему приложению", text: $text)
                    }
                    .sparkField()
                    Button("Закрыть") { dismiss() }.foregroundStyle(Theme.accent)
                }
                ScrollView {
                    VStack(spacing: 8) {
                        if !text.isEmpty && hits.isEmpty {
                            Text("Ничего не найдено").foregroundStyle(.white.opacity(0.5)).padding(.top, 30)
                        }
                        ForEach(hits) { h in
                            Button { onPick(h.mode); dismiss() } label: {
                                HStack(spacing: 12) {
                                    Text(h.icon).font(.title3)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(h.title).font(.headline)
                                        Text(h.sub).font(.caption).foregroundStyle(.white.opacity(0.6))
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
    }
}
