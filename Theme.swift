import SwiftUI
import UIKit

enum Theme {
    struct AccentSet { let name: String; let a: Color; let b: Color }
    struct BGSet { let name: String; let colors: [Color] }

    static let accents: [AccentSet] = [
        AccentSet(name: "Фиолетовый", a: Color(red: 0.66, green: 0.55, blue: 1.0), b: Color(red: 0.43, green: 0.33, blue: 0.90)),
        AccentSet(name: "Синий", a: Color(red: 0.45, green: 0.70, blue: 1.0), b: Color(red: 0.25, green: 0.45, blue: 0.95)),
        AccentSet(name: "Розовый", a: Color(red: 1.0, green: 0.55, blue: 0.75), b: Color(red: 0.85, green: 0.30, blue: 0.55)),
        AccentSet(name: "Зелёный", a: Color(red: 0.45, green: 0.85, blue: 0.60), b: Color(red: 0.20, green: 0.60, blue: 0.40)),
        AccentSet(name: "Оранжевый", a: Color(red: 1.0, green: 0.65, blue: 0.40), b: Color(red: 0.90, green: 0.45, blue: 0.20))
    ]
    static let backgrounds: [BGSet] = [
        BGSet(name: "Фиолетовый", colors: [Color(red: 0.09, green: 0.06, blue: 0.22), Color(red: 0.20, green: 0.14, blue: 0.46), Color(red: 0.45, green: 0.40, blue: 0.78)]),
        BGSet(name: "Графит", colors: [Color(red: 0.04, green: 0.04, blue: 0.06), Color(red: 0.09, green: 0.09, blue: 0.13), Color(red: 0.17, green: 0.17, blue: 0.23)]),
        BGSet(name: "Океан", colors: [Color(red: 0.03, green: 0.08, blue: 0.18), Color(red: 0.06, green: 0.17, blue: 0.35), Color(red: 0.20, green: 0.40, blue: 0.62)])
    ]

    private static func idx(_ key: String, _ count: Int) -> Int {
        min(max(UserDefaults.standard.integer(forKey: key), 0), count - 1)
    }
    static var accent: Color { accents[idx("accentIdx", accents.count)].a }
    static var accent2: Color { accents[idx("accentIdx", accents.count)].b }
    static var bg: [Color] { backgrounds[idx("bgIdx", backgrounds.count)].colors }
}

struct SparkBackground: View {
    var body: some View {
        LinearGradient(colors: Theme.bg, startPoint: .top, endPoint: .bottom).ignoresSafeArea()
    }
}

struct Glass: ViewModifier {
    var radius: CGFloat
    func body(content: Content) -> some View {
        content
            .padding(14)
            .background(RoundedRectangle(cornerRadius: radius).fill(Color.white.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(Color.white.opacity(0.18), lineWidth: 1))
    }
}

extension View {
    func glass(_ radius: CGFloat = 22) -> some View { modifier(Glass(radius: radius)) }
    func sparkField() -> some View {
        self.padding(12)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.15), lineWidth: 1))
    }
}

extension Date {
    func isSameDay(_ other: Date) -> Bool { Calendar.current.isDate(self, inSameDayAs: other) }
}

func money(_ v: Double) -> String {
    let cur = UserDefaults.standard.string(forKey: "currency") ?? "₽"
    return v.formatted(.number.precision(.fractionLength(0...2))) + " " + cur
}

func daysUntil(_ d: Date) -> Int {
    let c = Calendar.current
    return c.dateComponents([.day], from: c.startOfDay(for: Date()), to: c.startOfDay(for: d)).day ?? 0
}

func linkURL(_ s: String) -> URL? {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return nil }
    return URL(string: t.contains("://") ? t : "https://" + t)
}

func haptic() { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
func lightHaptic() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }

struct IconLabel: View {
    let name: String
    var body: some View {
        Image(systemName: name)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 42, height: 42)
            .background(Circle().fill(Color.white.opacity(0.12)))
            .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
    }
}

struct IconButton: View {
    let name: String
    let action: () -> Void
    var body: some View {
        Button(action: action) { IconLabel(name: name) }
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.headline).foregroundStyle(.white.opacity(0.9))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SheetBar: View {
    let title: String
    var saveEnabled: Bool = true
    let onSave: () -> Void
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        HStack {
            Button("Отмена") { dismiss() }.foregroundStyle(.white.opacity(0.7))
            Spacer()
            Text(title).font(.headline)
            Spacer()
            Button("Готово") { onSave(); dismiss() }
                .fontWeight(.bold)
                .foregroundStyle(saveEnabled ? Theme.accent : .gray)
                .disabled(!saveEnabled)
        }
    }
}

struct Chip: View {
    let text: String
    var selected: Bool = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(text).font(.subheadline).foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Capsule().fill(selected ? Theme.accent2.opacity(0.75) : Color.white.opacity(0.12)))
                .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
        }
    }
}

func stars(_ n: Int) -> String {
    String(repeating: "★", count: n) + String(repeating: "☆", count: max(0, 3 - n))
}
