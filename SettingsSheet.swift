import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SettingsSheet: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.dismiss) private var dismiss
    @AppStorage("accentIdx") private var accentIdx = 0
    @AppStorage("bgIdx") private var bgIdx = 0
    @AppStorage("currency") private var currency = "₽"
    @AppStorage("notifyHour") private var notifyHour = 9
    @AppStorage("eventOffsets") private var eventOffsets = "7,3,1,0"
    @AppStorage("restSeconds") private var restSeconds = 90
    @AppStorage("weightStep") private var weightStep: Double = 2.5
    @AppStorage("planHighlight") private var planHighlight = true
    @AppStorage("planColorIdx") private var planColorIdx = 0

    @State private var exportURL: URL?
    @State private var showImporter = false
    @State private var pending: BackupData?
    @State private var message: String?

    private var offsetSet: Set<Int> { Set(eventOffsets.split(separator: ",").compactMap { Int($0) }) }

    var body: some View {
        ZStack {
            SparkBackground()
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Text("Настройки").font(.title2.bold())
                        Spacer()
                        Button("Закрыть") { dismiss() }.foregroundStyle(Theme.accent)
                    }
                    appearance
                    calendarCard
                    notifications
                    gym
                    currencyCard
                    backup
                    if let message {
                        Text(message).font(.subheadline).foregroundStyle(Theme.accent)
                    }
                }
                .padding(16).foregroundStyle(.white)
            }
        }
        .preferredColorScheme(.dark)
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            let ok = url.startAccessingSecurityScopedResource()
            defer { if ok { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                pending = try BackupManager.decode(data)
            } catch { message = "Файл не подходит" }
        }
        .alert("Заменить все данные?", isPresented: Binding(
            get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            Button("Заменить", role: .destructive) {
                if let p = pending { BackupManager.restore(p, ctx); message = "Данные восстановлены" }
                pending = nil
            }
            Button("Отмена", role: .cancel) { pending = nil }
        } message: { Text("Текущие данные будут удалены и заменены данными из файла.") }
    }

    private func card<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass()
    }

    private var appearance: some View {
        card("Оформление") {
            Text("Акцентный цвет").font(.caption).foregroundStyle(.white.opacity(0.6))
            HStack(spacing: 12) {
                ForEach(Array(Theme.accents.enumerated()), id: \.offset) { i, a in
                    Circle().fill(a.a).frame(width: 36, height: 36)
                        .overlay(Circle().stroke(Color.white, lineWidth: accentIdx == i ? 3 : 0))
                        .onTapGesture { accentIdx = i }
                }
            }
            Text("Фон").font(.caption).foregroundStyle(.white.opacity(0.6))
            HStack {
                ForEach(Array(Theme.backgrounds.enumerated()), id: \.offset) { i, b in
                    Chip(text: b.name, selected: bgIdx == i) { bgIdx = i }
                }
            }
        }
    }

    private var calendarCard: some View {
        card("Календарь") {
            Toggle("Подсвечивать дни плана тренировок", isOn: $planHighlight).tint(Theme.accent)
            if planHighlight {
                Text("Цвет подсветки").font(.caption).foregroundStyle(.white.opacity(0.6))
                HStack(spacing: 10) {
                    ForEach(Array(markColors.enumerated()), id: \.offset) { i, c in
                        Circle().fill(c).frame(width: 32, height: 32)
                            .overlay(Circle().stroke(Color.white, lineWidth: planColorIdx == i ? 3 : 0))
                            .onTapGesture { planColorIdx = i }
                    }
                }
            }
            Text("Любой день можно оформить отдельно: удерживай его в календаре или нажми «Оформить».")
                .font(.caption).foregroundStyle(.white.opacity(0.5))
        }
    }

    private var notifications: some View {
        card("Уведомления о событиях") {
            Stepper("Время: \(notifyHour):00", value: $notifyHour, in: 6...22)
                .onChange(of: notifyHour) { _, _ in Notifier.sync(ctx) }
            Text("Когда напоминать").font(.caption).foregroundStyle(.white.opacity(0.6))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach([14, 7, 3, 1, 0], id: \.self) { off in
                        Chip(text: off == 0 ? "В день" : "За \(off) дн.", selected: offsetSet.contains(off)) {
                            var s = offsetSet
                            if s.contains(off) { s.remove(off) } else { s.insert(off) }
                            eventOffsets = s.sorted(by: >).map(String.init).joined(separator: ",")
                            Notifier.sync(ctx)
                        }
                    }
                }
            }
        }
    }

    private var gym: some View {
        card("Зал") {
            Text("Отдых между подходами").font(.caption).foregroundStyle(.white.opacity(0.6))
            HStack {
                ForEach([60, 90, 120, 180], id: \.self) { s in
                    Chip(text: "\(s) с", selected: restSeconds == s) { restSeconds = s }
                }
            }
            Text("Шаг веса в режиме зала").font(.caption).foregroundStyle(.white.opacity(0.6))
            HStack {
                ForEach([1.0, 2.5, 5.0], id: \.self) { s in
                    Chip(text: "\(s.formatted()) кг", selected: weightStep == s) { weightStep = s }
                }
            }
        }
    }

    private var currencyCard: some View {
        card("Валюта") {
            HStack {
                ForEach(["₽", "$", "€", "₸", "₴"], id: \.self) { c in
                    Chip(text: c, selected: currency == c) { currency = c }
                }
            }
        }
    }

    private var backup: some View {
        card("Резервная копия") {
            Text("Если сертификат истёк и приложение пришлось поставить заново, данные пропадут. Создай копию заранее, отправь её себе в Telegram или сохрани в «Файлы», а потом восстанови.")
                .font(.caption).foregroundStyle(.white.opacity(0.6))
            Button {
                do { exportURL = try BackupManager.export(ctx); message = nil }
                catch { message = "Не удалось создать копию" }
            } label: {
                Label("Создать копию", systemImage: "externaldrive.badge.plus")
                    .frame(maxWidth: .infinity).sparkField()
            }
            if let exportURL {
                ShareLink(item: exportURL) {
                    Label("Отправить файл копии", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity).sparkField()
                }
            }
            Button { showImporter = true } label: {
                Label("Восстановить из файла", systemImage: "arrow.down.doc")
                    .frame(maxWidth: .infinity).sparkField()
            }
        }
    }
}
