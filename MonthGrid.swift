import SwiftUI

struct MonthGrid: View {
    @Binding var selected: Date
    @State private var month = Date()
    let decor: (Date) -> DayDecor?
    let onLongPress: ((Date) -> Void)?
    let marks: (Date) -> [Color]

    init(selected: Binding<Date>,
         decor: @escaping (Date) -> DayDecor? = { _ in nil },
         onLongPress: ((Date) -> Void)? = nil,
         marks: @escaping (Date) -> [Color]) {
        _selected = selected
        self.decor = decor
        self.onLongPress = onLongPress
        self.marks = marks
    }

    private var cal: Calendar { var c = Calendar.current; c.firstWeekday = 2; return c }

    private var days: [Date?] {
        let start = cal.date(from: cal.dateComponents([.year, .month], from: month))!
        let range = cal.range(of: .day, in: .month, for: start)!
        let weekday = cal.component(.weekday, from: start)
        let offset = (weekday - cal.firstWeekday + 7) % 7
        var arr: [Date?] = Array(repeating: nil, count: offset)
        for d in range { arr.append(cal.date(byAdding: .day, value: d - 1, to: start)) }
        return arr
    }

    private func shift(_ v: Int) {
        if let m = cal.date(byAdding: .month, value: v, to: month) { month = m }
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year()).capitalized)
                    .font(.headline)
                Spacer()
                Button { shift(1) } label: { Image(systemName: "chevron.right") }
            }
            .foregroundStyle(.white)

            HStack {
                ForEach(["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"], id: \.self) {
                    Text($0).font(.caption2).frame(maxWidth: .infinity)
                        .foregroundStyle(.white.opacity(0.5))
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, d in
                    if let d { cell(d) } else { Color.clear.frame(height: 46) }
                }
            }
        }
        .glass()
    }

    private func cell(_ d: Date) -> some View {
        let isSel = d.isSameDay(selected)
        let isToday = d.isSameDay(Date())
        let dec = decor(d)
        let base: Color = isToday ? Color.white.opacity(0.12) : Color.clear
        let fill: Color = isSel ? Theme.accent2.opacity(0.7) : (dec?.color?.opacity(0.35) ?? base)
        let ring: Color = dec?.color ?? Color.clear
        return Button { selected = d } label: {
            VStack(spacing: 3) {
                Text("\(cal.component(.day, from: d))").font(.callout)
                HStack(spacing: 3) {
                    ForEach(Array(marks(d).prefix(3).enumerated()), id: \.offset) { _, c in
                        Circle().fill(c).frame(width: 5, height: 5)
                    }
                }
                .frame(height: 5)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(RoundedRectangle(cornerRadius: 12).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(ring, lineWidth: isSel ? 2 : 0))
            .overlay(alignment: .topTrailing) {
                if let e = dec?.emoji, !e.isEmpty {
                    Text(e).font(.system(size: 11)).padding(2)
                }
            }
        }
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in
            if let f = onLongPress { haptic(); f(d) }
        })
    }
}
