import SwiftUI
import SwiftData

enum Mode: CaseIterable {
    case today, events, workouts, money, girl
    var title: String {
        switch self {
        case .today: "Сегодня"; case .events: "Календарь"; case .workouts: "Зал"
        case .money: "Деньги"; case .girl: "Она"
        }
    }
    var icon: String {
        switch self {
        case .today: "sun.max.fill"; case .events: "calendar"; case .workouts: "dumbbell.fill"
        case .money: "chart.pie.fill"; case .girl: "heart.fill"
        }
    }
}

enum QuickAdd: String, Identifiable {
    case task, event, expense, workout
    var id: String { rawValue }
}

struct RootView: View {
    @Environment(\.modelContext) private var ctx
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("accentIdx") private var accentIdx = 0
    @AppStorage("bgIdx") private var bgIdx = 0
    @AppStorage("currency") private var currency = "₽"
    @State private var mode: Mode = .today
    @State private var unlocked = false
    @State private var taps = 0
    @State private var lastTap = Date.distantPast
    @State private var showSettings = false
    @State private var showSearch = false
    @State private var showSport = false
    @State private var quick: QuickAdd?

    private var modes: [Mode] { unlocked ? Mode.allCases : [.today, .events, .workouts, .money] }
    private var themeKey: String { "\(accentIdx)-\(bgIdx)-\(currency)" }

    var body: some View {
        ZStack {
            SparkBackground()
            VStack(spacing: 0) {
                header
                Group {
                    switch mode {
                    case .today: TodayView()
                    case .events: EventsView()
                    case .workouts: WorkoutView()
                    case .money: MoneyView()
                    case .girl: GirlView()
                    }
                }
                .frame(maxHeight: .infinity)
                tabBar
            }
        }
        .id(themeKey)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showSettings) { SettingsSheet() }
        .sheet(isPresented: $showSearch) {
            SearchSheet(includeSecret: unlocked) { m in mode = m }
        }
        .sheet(item: $quick) { q in quickSheet(q) }
        .fullScreenCover(isPresented: $showSport) { SportModeView(presetTitle: "") }
        .task { Notifier.sync(ctx) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { lock() }
            if phase == .active { Notifier.sync(ctx) }
        }
    }

    @ViewBuilder private func quickSheet(_ q: QuickAdd) -> some View {
        switch q {
        case .task: AddTaskSheet(task: nil)
        case .event: AddEventSheet(event: nil, date: Date())
        case .expense: AddExpenseSheet(expense: nil)
        case .workout: AddWorkoutSheet(workout: nil, date: Date())
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles").foregroundStyle(Theme.accent)
                Text("Spark").font(.system(size: 28, weight: .bold, design: .rounded))
            }
            .contentShape(Rectangle())
            .onTapGesture { registerTap() }   // 7 быстрых нажатий + Face ID
            Spacer()
            IconButton(name: "magnifyingglass") { showSearch = true }
            Menu {
                Button { quick = .task } label: { Label("Задача", systemImage: "checklist") }
                Button { quick = .event } label: { Label("Событие", systemImage: "calendar.badge.plus") }
                Button { quick = .expense } label: { Label("Расход", systemImage: "minus.circle") }
                Button { quick = .workout } label: { Label("Тренировка", systemImage: "dumbbell") }
                Button { showSport = true } label: { Label("Режим зала", systemImage: "figure.strengthtraining.traditional") }
            } label: { IconLabel(name: "plus") }
            IconButton(name: "gearshape") { showSettings = true }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 4)
    }

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(modes, id: \.self) { m in
                Button { mode = m } label: {
                    VStack(spacing: 4) {
                        Image(systemName: m.icon).font(.system(size: 19))
                        Text(m.title).font(.system(size: 10)).lineLimit(1)
                    }
                    .foregroundStyle(mode == m ? .white : .white.opacity(0.5))
                    .frame(maxWidth: .infinity).padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 18)
                        .fill(mode == m ? Theme.accent2.opacity(0.6) : .clear))
                }
            }
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 24).fill(Color.white.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.white.opacity(0.18), lineWidth: 1))
        .padding(.horizontal, 12).padding(.bottom, 6)
    }

    private func registerTap() {
        if Date().timeIntervalSince(lastTap) > 1.5 { taps = 0 }
        taps += 1; lastTap = Date()
        guard taps >= 7 else { return }
        taps = 0
        haptic()
        if unlocked { lock(); return }
        Auth.authenticate(reason: "Подтвердите личность") { ok in
            if ok { unlocked = true; mode = .girl }
        }
    }

    private func lock() {
        unlocked = false
        if mode == .girl { mode = .today }
    }
}
