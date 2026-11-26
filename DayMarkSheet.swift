import SwiftUI
import SwiftData

struct MarkTarget: Identifiable { let id = UUID(); let day: Date }

struct DayMarkSheet: View {
    let day: Date
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @Query private var allMarks: [DayMark]
    @State private var emoji = ""
    @State private var colorIdx = -1
    @State private var loaded = false

    private let quick = ["💪", "🔥", "🏋️", "❤️", "⭐️", "🎉", "✈️", "🎂", "💤", "🚫"]
    private var existing: DayMark? { allMarks.first { $0.day.isSameDay(day) } }

    var body: some View {
        ZStack {
            SparkBackground()
            ScrollView {
                VStack(spacing: 14) {
                    SheetBar(title: day.formatted(.dateTime.day().month(.wide)), onSave: save)

                    Text("Эмодзи").font(.caption).foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    TextField("Любой эмодзи", text: $emoji)
                        .font(.title2)
                        .sparkField()
                        .onChange(of: emoji) { _, v in
                            if v.count > 1 { emoji = String(v.suffix(1)) }
                        }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(quick, id: \.self) { e in
                                Chip(text: e, selected: emoji == e) { emoji = e }
                            }
                        }
                    }

                    Text("Подсветка дня").font(.caption).foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 10) {
                        Image(systemName: "nosign")
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.white.opacity(0.12)))
                            .overlay(Circle().stroke(Color.white, lineWidth: colorIdx == -1 ? 3 : 0))
                            .onTapGesture { colorIdx = -1 }
                        ForEach(Array(markColors.enumerated()), id: \.offset) { i, c in
                            Circle().fill(c).frame(width: 34, height: 34)
                                .overlay(Circle().stroke(Color.white, lineWidth: colorIdx == i ? 3 : 0))
                                .onTapGesture { colorIdx = i }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if existing != nil {
                        Button(role: .destructive) {
                            if let m = existing { ctx.delete(m) }
                            dismiss()
                        } label: {
                            Text("Убрать оформление").frame(maxWidth: .infinity).sparkField()
                        }
                        .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.5))
                    }
                }
                .padding(16).foregroundStyle(.white)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            emoji = existing?.emoji ?? ""
            colorIdx = existing?.colorIdx ?? -1
        }
    }

    private func save() {
        let cleared = emoji.isEmpty && colorIdx < 0
        if let m = existing {
            if cleared { ctx.delete(m) } else { m.emoji = emoji; m.colorIdx = colorIdx }
        } else if !cleared {
            ctx.insert(DayMark(day: Calendar.current.startOfDay(for: day), emoji: emoji, colorIdx: colorIdx))
        }
    }
}
