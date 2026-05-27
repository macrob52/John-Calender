//
//  ContentView.swift
//  John Calender
//
//  Created by Matthew C. Dolinski on 4/10/26.
//

import SwiftUI
import SwiftData
import UserNotifications
import PhotosUI

private enum PlannerViewMode: String, CaseIterable, Identifiable {
    case list
    case calendar
    case pastDue

    var id: String { rawValue }

    var title: String {
        switch self {
        case .list:
            "List"
        case .calendar:
            "Calendar"
        case .pastDue:
            "Past Due"
        }
    }

    var systemImage: String {
        switch self {
        case .list:
            "list.bullet.rectangle.portrait"
        case .calendar:
            "calendar"
        case .pastDue:
            "exclamationmark.triangle"
        }
    }
}

private enum ThemeColorOption: String, CaseIterable, Identifiable {
    case ocean
    case sky
    case mint
    case emerald
    case amber
    case coral
    case rose
    case plum
    case indigo
    case graphite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ocean:
            "Ocean"
        case .sky:
            "Sky"
        case .mint:
            "Mint"
        case .emerald:
            "Emerald"
        case .amber:
            "Amber"
        case .coral:
            "Coral"
        case .rose:
            "Rose"
        case .plum:
            "Plum"
        case .indigo:
            "Indigo"
        case .graphite:
            "Graphite"
        }
    }

    var color: Color {
        switch self {
        case .ocean:
            Color(red: 0.12, green: 0.44, blue: 0.84)
        case .sky:
            Color(red: 0.35, green: 0.67, blue: 0.95)
        case .mint:
            Color(red: 0.34, green: 0.82, blue: 0.73)
        case .emerald:
            Color(red: 0.11, green: 0.64, blue: 0.42)
        case .amber:
            Color(red: 0.92, green: 0.64, blue: 0.18)
        case .coral:
            Color(red: 0.94, green: 0.43, blue: 0.40)
        case .rose:
            Color(red: 0.86, green: 0.34, blue: 0.58)
        case .plum:
            Color(red: 0.59, green: 0.34, blue: 0.75)
        case .indigo:
            Color(red: 0.32, green: 0.39, blue: 0.82)
        case .graphite:
            Color(red: 0.30, green: 0.34, blue: 0.39)
        }
    }
}

private struct ThemePalette {
    let backgroundTop: Color
    let backgroundBottom: Color
    let accent: Color
    let cardTint: Color
}

private enum ThemePreset: String, CaseIterable, Identifiable {
    case bluebird
    case grove
    case studio
    case ember
    case velvet
    case sunrise

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bluebird:
            "Bluebird"
        case .grove:
            "Grove"
        case .studio:
            "Studio"
        case .ember:
            "Ember"
        case .velvet:
            "Velvet"
        case .sunrise:
            "Sunrise"
        }
    }

    var palette: (top: ThemeColorOption, bottom: ThemeColorOption, accent: ThemeColorOption, card: ThemeColorOption) {
        switch self {
        case .bluebird:
            (.sky, .ocean, .indigo, .sky)
        case .grove:
            (.mint, .emerald, .emerald, .sky)
        case .studio:
            (.graphite, .indigo, .plum, .graphite)
        case .ember:
            (.amber, .graphite, .coral, .amber)
        case .velvet:
            (.plum, .rose, .indigo, .rose)
        case .sunrise:
            (.amber, .rose, .coral, .amber)
        }
    }

    static let defaultPreset: ThemePreset = .bluebird
}

private struct AssignmentDraft {
    var name = ""
    var details = ""
    var dueDate = Date()
}

private struct CalendarDay: Identifiable {
    let id = UUID()
    let date: Date?
}

private struct ItemGroups {
    let active: [Item]
    let completed: [Item]
    let overdue: [Item]
    let nextUpcoming: Item?
}

private struct SavedTheme: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var backgroundTopRaw: String
    var backgroundBottomRaw: String
    var accentRaw: String
    var cardTintRaw: String
    var backgroundImageData: Data

    init(
        id: UUID = UUID(),
        name: String,
        backgroundTopRaw: String,
        backgroundBottomRaw: String,
        accentRaw: String,
        cardTintRaw: String,
        backgroundImageData: Data
    ) {
        self.id = id
        self.name = name
        self.backgroundTopRaw = backgroundTopRaw
        self.backgroundBottomRaw = backgroundBottomRaw
        self.accentRaw = accentRaw
        self.cardTintRaw = cardTintRaw
        self.backgroundImageData = backgroundImageData
    }
}

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Item.timestamp) private var items: [Item]

    @AppStorage("plannerViewMode") private var plannerViewModeRaw = PlannerViewMode.list.rawValue
    @AppStorage("themeBackgroundTop") private var themeBackgroundTopRaw = ThemePreset.defaultPreset.palette.top.rawValue
    @AppStorage("themeBackgroundBottom") private var themeBackgroundBottomRaw = ThemePreset.defaultPreset.palette.bottom.rawValue
    @AppStorage("themeAccent") private var themeAccentRaw = ThemePreset.defaultPreset.palette.accent.rawValue
    @AppStorage("themeCardTint") private var themeCardTintRaw = ThemePreset.defaultPreset.palette.card.rawValue
    @AppStorage("backgroundImageData") private var backgroundImageData = Data()
    @AppStorage("savedThemesData") private var savedThemesData = Data()
    @AppStorage("backgroundImageTintEnabled") private var backgroundImageTintEnabled = true

    @State private var selectedDay = Calendar.current.startOfDay(for: .now)
    @State private var displayedMonth = Calendar.current.startOfMonth(for: .now)
    @State private var showingEditor = false
    @State private var editingItem: Item?
    @State private var editorSessionID = UUID()
    @State private var draft = AssignmentDraft()
    @State private var showingSettings = false
    @State private var showingArchive = false
    @State private var selectedBackgroundPhoto: PhotosPickerItem?
    @State private var backgroundUIImage: UIImage?

    private let calendar = Calendar.current
    private let notificationManager = NotificationManager.shared

    private var plannerViewMode: PlannerViewMode {
        PlannerViewMode(rawValue: plannerViewModeRaw) ?? .list
    }

    private var plannerViewModeBinding: Binding<PlannerViewMode> {
        Binding(
            get: { plannerViewMode },
            set: { plannerViewModeRaw = $0.rawValue }
        )
    }

    private var theme: ThemePalette {
        ThemePalette(
            backgroundTop: themeOption(for: themeBackgroundTopRaw).color,
            backgroundBottom: themeOption(for: themeBackgroundBottomRaw).color,
            accent: themeOption(for: themeAccentRaw).color,
            cardTint: themeOption(for: themeCardTintRaw).color
        )
    }

    private var itemGroups: ItemGroups {
        let active = items.filter { !$0.isCompleted }
        let completed = items
            .filter(\.isCompleted)
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
        let overdue = active.filter { $0.timestamp < .now }
        let nextUpcoming = active.first(where: { $0.timestamp >= .now }) ?? active.first

        return ItemGroups(
            active: active,
            completed: completed,
            overdue: overdue,
            nextUpcoming: nextUpcoming
        )
    }

    private var assignmentsForSelectedDay: [Item] {
        itemGroups.active.filter { calendar.isDate($0.timestamp, inSameDayAs: selectedDay) }
    }

    private var notificationRefreshToken: String {
        items
            .map {
                "\($0.persistentModelID)-\($0.timestamp.timeIntervalSinceReferenceDate)-\($0.isCompleted)"
            }
            .joined(separator: "|")
    }

    private var backgroundImage: Image? {
        guard let backgroundUIImage else { return nil }
        return Image(uiImage: backgroundUIImage)
    }

    private var hasBackgroundImage: Bool {
        backgroundUIImage != nil
    }

    var body: some View {
        NavigationStack {
            ZStack {
                backgroundLayer

                ScrollView {
                    VStack(spacing: 20) {
                        headerCard
                        modePicker

                        if plannerViewMode == .list {
                            listContent
                        } else if plannerViewMode == .calendar {
                            calendarContent
                        } else {
                            pastDueContent
                        }

                    }
                    .frame(maxWidth: 760)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
            }
            .navigationTitle("John Calender")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    HStack(spacing: 14) {
                        Button {
                            showingArchive = true
                        } label: {
                            Image(systemName: "archivebox")
                        }

                        Button {
                            showingSettings = true
                        } label: {
                            Image(systemName: "paintpalette")
                        }
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        prepareNewAssignment()
                    } label: {
                        Label("New Assignment", systemImage: "plus")
                    }
                }
            }
            .tint(theme.accent)
            .sheet(isPresented: $showingEditor) {
                AssignmentEditorSheet(
                    draft: $draft,
                    sessionID: editorSessionID,
                    isEditing: editingItem != nil,
                    accentColor: theme.accent
                ) {
                    saveAssignment()
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsSheet(
                    backgroundTopRaw: $themeBackgroundTopRaw,
                    backgroundBottomRaw: $themeBackgroundBottomRaw,
                    accentRaw: $themeAccentRaw,
                    cardTintRaw: $themeCardTintRaw,
                    backgroundImageData: $backgroundImageData,
                    selectedPhoto: $selectedBackgroundPhoto,
                    savedThemesData: $savedThemesData,
                    backgroundImageTintEnabled: $backgroundImageTintEnabled,
                    onResetAllData: resetAllData
                )
            }
            .sheet(isPresented: $showingArchive) {
                ArchiveSheet(
                    items: itemGroups.completed,
                    accentColor: theme.accent,
                    onRestore: restore
                )
            }
            .task {
                synchronizeSelection()
                await notificationManager.refreshNotifications(for: items)
            }
            .task(id: notificationRefreshToken) {
                synchronizeSelection()
                await notificationManager.refreshNotifications(for: items)
            }
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                await notificationManager.refreshNotifications(for: items)
            }
            .task(id: selectedBackgroundPhoto) {
                guard let selectedBackgroundPhoto else { return }
                await loadBackgroundImage(from: selectedBackgroundPhoto)
            }
            .task(id: backgroundImageData) {
                refreshBackgroundImageCache()
            }
        }
    }

    private var headerCard: some View {
        VStack(spacing: 18) {
            Text("Upcoming assignments")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)

            Text("Keep everything in one place.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            statsGroup
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .plannerGlassSurface(
            theme: theme,
            cornerRadius: 28,
            tint: theme.cardTint,
            elevatedContrast: hasBackgroundImage
        )
    }

    private var modePicker: some View {
        Picker("View", selection: plannerViewModeBinding) {
            ForEach(PlannerViewMode.allCases) { mode in
                Label(mode.title, systemImage: mode.systemImage)
                    .tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .plannerGlassSurface(
            theme: theme,
            cornerRadius: 22,
            tint: theme.backgroundTop,
            elevatedContrast: hasBackgroundImage
        )
    }

    private var listContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            if itemGroups.active.isEmpty {
                emptyStateCard(
                    title: "No assignments",
                    message: "Add one to get started."
                )
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(itemGroups.active) { item in
                        assignmentRow(for: item)
                            .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .trailing).combined(with: .opacity)))
                    }
                }
            }
        }
    }

    private var calendarContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionTitle("Calendar")

            VStack(spacing: 16) {
                HStack {
                    Button {
                        displayedMonth = calendar.date(byAdding: .month, value: -1, to: displayedMonth) ?? displayedMonth
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.headline)
                            .frame(width: 36, height: 36)
                            .plannerInteractiveGlass(tint: theme.accent, cornerRadius: 18)
                    }

                    Spacer()

                    Text(displayedMonth.formatted(.dateTime.month(.wide).year()))
                        .font(.title3.weight(.semibold))

                    Spacer()

                    Button {
                        displayedMonth = calendar.date(byAdding: .month, value: 1, to: displayedMonth) ?? displayedMonth
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.headline)
                            .frame(width: 36, height: 36)
                            .plannerInteractiveGlass(tint: theme.accent, cornerRadius: 18)
                    }
                }

                weekdayHeader
                calendarGrid
            }
            .padding(18)
            .background(cardBackground)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 12) {
                Text(selectedDay.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(.headline)
                    .foregroundStyle(.primary)

                if assignmentsForSelectedDay.isEmpty {
                    emptyStateCard(
                        title: "No assignments",
                        message: "Nothing due this day."
                    )
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(assignmentsForSelectedDay) { item in
                            assignmentRow(for: item)
                        }
                    }
                }
            }
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private var pastDueContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Past Due")

            if itemGroups.overdue.isEmpty {
                emptyStateCard(
                    title: "Nothing past due",
                    message: "You’re caught up."
                )
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(itemGroups.overdue) { item in
                        assignmentRow(for: item)
                            .transition(.opacity.combined(with: .move(edge: .trailing)))
                    }
                }
            }
        }
    }

    private var weekdayHeader: some View {
        let symbols = calendar.shortStandaloneWeekdaySymbols

        return HStack(spacing: 8) {
            ForEach(symbols, id: \.self) { symbol in
                Text(symbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var calendarGrid: some View {
        let days = makeDaysForMonth(displayedMonth)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)

        return LazyVGrid(columns: columns, spacing: 10) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                if let date = day.date {
                    Button {
                        selectedDay = calendar.startOfDay(for: date)
                    } label: {
                        calendarDayCell(for: date)
                    }
                    .buttonStyle(.plain)
                } else {
                    Color.clear
                        .frame(height: 58)
                }
            }
        }
    }

    private func calendarDayCell(for date: Date) -> some View {
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDay)
        let isToday = calendar.isDateInToday(date)
        let hasAssignments = !assignments(on: date).isEmpty

        return VStack(spacing: 6) {
            Text(date.formatted(.dateTime.day()))
                .font(.subheadline.weight(isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? Color.white : Color.primary)

            Circle()
                .fill(hasAssignments ? (isSelected ? Color.white : theme.accent) : Color.clear)
                .frame(width: 6, height: 6)
        }
        .frame(maxWidth: .infinity, minHeight: 58)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    isSelected ? theme.accent :
                        isToday ? theme.accent.opacity(0.14) : Color.white.opacity(0.6)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(isToday ? theme.accent.opacity(0.45) : Color.clear, lineWidth: 1)
        )
    }

    private func assignmentRow(for item: Item) -> some View {
        HStack(spacing: 14) {
            Button {
                complete(item)
            } label: {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(theme.accent)
                    .frame(width: 36, height: 36)
                    .plannerInteractiveGlass(tint: theme.accent, cornerRadius: 18)
            }
            .buttonStyle(.plain)

            Button {
                showAssignmentDate(item.timestamp)
            } label: {
                HStack(spacing: 14) {
                    VStack(spacing: 4) {
                        Text(item.timestamp.formatted(.dateTime.day()))
                            .font(.title3.weight(.bold))

                        Text(item.timestamp.formatted(.dateTime.month(.abbreviated)))
                            .font(.caption.weight(.semibold))
                            .textCase(.uppercase)
                    }
                    .foregroundStyle(theme.accent)
                    .frame(width: 56, height: 56)
                    .background(theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.name)
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .lineLimit(2)

                        Text(item.timestamp.formatted(.dateTime.weekday(.abbreviated).hour().minute()))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        if item.timestamp < .now {
                            overdueBadge
                        }

                        if !item.details.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Text(item.details)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }

                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)

            Menu {
                Button("Edit", systemImage: "square.and.pencil") {
                    beginEditing(item)
                }

                Button("Delete", systemImage: "trash", role: .destructive) {
                    delete(item)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(width: 34, height: 34)
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    private var overdueBadge: some View {
        Text("Past due")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.red.opacity(0.85), in: Capsule())
    }

    private func emptyStateCard(title: String, message: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.title3.weight(.semibold))
                .foregroundStyle(theme.accent)

            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .center)
        .background(cardBackground)
    }

    private var cardBackground: some View {
        Color.clear
        .plannerGlassSurface(
            theme: theme,
            cornerRadius: 24,
            tint: theme.cardTint,
            elevatedContrast: hasBackgroundImage
        )
    }

    private func statCard(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(subtitle)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(title)
                .font(.title3.weight(.bold))
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .plannerGlassSurface(
            theme: theme,
            cornerRadius: 22,
            tint: theme.accent,
            elevatedContrast: hasBackgroundImage
        )
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.semibold))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func prepareNewAssignment() {
        editingItem = nil
        editorSessionID = UUID()
        draft = AssignmentDraft(
            name: "",
            details: "",
            dueDate: defaultDueDate(for: selectedDay)
        )
        showingEditor = true
    }

    private func beginEditing(_ item: Item) {
        editingItem = item
        editorSessionID = UUID()
        draft = AssignmentDraft(
            name: item.name,
            details: item.details,
            dueDate: item.timestamp
        )
        showingEditor = true
    }

    private func saveAssignment() {
        let trimmedName = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        withAnimation {
            if let editingItem {
                editingItem.name = trimmedName
                editingItem.details = draft.details.trimmingCharacters(in: .whitespacesAndNewlines)
                editingItem.timestamp = draft.dueDate
            } else {
                let item = Item(
                    name: trimmedName,
                    details: draft.details.trimmingCharacters(in: .whitespacesAndNewlines),
                    timestamp: draft.dueDate
                )
                modelContext.insert(item)
            }

            selectedDay = calendar.startOfDay(for: draft.dueDate)
            displayedMonth = calendar.startOfMonth(for: draft.dueDate)
        }

        editingItem = nil
        showingEditor = false

        refreshNotifications(requestPermission: true)
    }

    private func delete(_ item: Item) {
        withAnimation {
            modelContext.delete(item)
        }

        refreshNotifications()
    }

    private func complete(_ item: Item) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
            item.isCompleted = true
            item.completedAt = .now
        }

        refreshNotifications()
    }

    private func restore(_ item: Item) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
            item.isCompleted = false
            item.completedAt = nil
        }

        refreshNotifications()
    }

    private func synchronizeSelection() {
        if let firstItem = itemGroups.active.first {
            showAssignmentDate(firstItem.timestamp)
        }
    }

    private func makeDaysForMonth(_ month: Date) -> [CalendarDay] {
        guard
            let monthInterval = calendar.dateInterval(of: .month, for: month),
            let firstWeekday = calendar.dateInterval(of: .weekOfMonth, for: monthInterval.start)
        else {
            return []
        }

        var days: [CalendarDay] = []
        var currentDate = firstWeekday.start

        while currentDate < monthInterval.end || calendar.isDate(currentDate, equalTo: monthInterval.end, toGranularity: .weekOfMonth) {
            if calendar.isDate(currentDate, equalTo: month, toGranularity: .month) {
                days.append(CalendarDay(date: currentDate))
            } else {
                days.append(CalendarDay(date: nil))
            }

            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate) ?? currentDate

            if days.count >= 42 {
                break
            }
        }

        return days
    }

    private func assignments(on date: Date) -> [Item] {
        itemGroups.active.filter { calendar.isDate($0.timestamp, inSameDayAs: date) }
    }

    private func themeOption(for rawValue: String) -> ThemeColorOption {
        ThemeColorOption(rawValue: rawValue) ?? .ocean
    }

    private func defaultDueDate(for day: Date) -> Date {
        calendar.date(bySettingHour: 6, minute: 0, second: 0, of: day) ?? day
    }

    private func loadBackgroundImage(from item: PhotosPickerItem) async {
        guard
            let data = try? await item.loadTransferable(type: Data.self),
            let uiImage = UIImage(data: data)
        else {
            return
        }

        let normalizedData = uiImage.jpegData(compressionQuality: 0.82) ?? data

        await MainActor.run {
            backgroundImageData = normalizedData
            backgroundUIImage = UIImage(data: normalizedData)
            selectedBackgroundPhoto = nil
        }
    }

    private func refreshBackgroundImageCache() {
        guard !backgroundImageData.isEmpty else {
            backgroundUIImage = nil
            return
        }

        backgroundUIImage = UIImage(data: backgroundImageData)
    }

    private func refreshNotifications(requestPermission: Bool = false) {
        Task {
            if requestPermission {
                await notificationManager.requestAuthorizationIfNeeded()
            }
            await notificationManager.refreshNotifications(for: items)
        }
    }

    private func resetAllData() {
        let defaultPreset = ThemePreset.defaultPreset

        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
            for item in items {
                modelContext.delete(item)
            }

            plannerViewModeRaw = PlannerViewMode.list.rawValue
            themeBackgroundTopRaw = defaultPreset.palette.top.rawValue
            themeBackgroundBottomRaw = defaultPreset.palette.bottom.rawValue
            themeAccentRaw = defaultPreset.palette.accent.rawValue
            themeCardTintRaw = defaultPreset.palette.card.rawValue
            backgroundImageTintEnabled = true
            backgroundImageData = Data()
            savedThemesData = Data()
            selectedBackgroundPhoto = nil
            backgroundUIImage = nil
            selectedDay = calendar.startOfDay(for: .now)
            displayedMonth = calendar.startOfMonth(for: .now)
        }

        editingItem = nil
        showingEditor = false
        showingArchive = false
        synchronizeSelection()
        refreshNotifications()
    }

    private func showAssignmentDate(_ date: Date) {
        selectedDay = calendar.startOfDay(for: date)
        displayedMonth = calendar.startOfMonth(for: date)
    }

    private var backgroundLayer: some View {
        GeometryReader { proxy in
            ZStack {
                if let backgroundImage {
                    backgroundImage
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                        .overlay(Color.black.opacity(backgroundImageTintEnabled ? 0.12 : 0.0))
                        .transition(.opacity)
                }

                LinearGradient(
                    colors: [
                        theme.backgroundTop.opacity(hasBackgroundImage ? (backgroundImageTintEnabled ? 0.48 : 0.0) : 0.22),
                        theme.backgroundBottom.opacity(hasBackgroundImage ? (backgroundImageTintEnabled ? 0.56 : 0.0) : 0.28),
                        Color.white.opacity(hasBackgroundImage ? (backgroundImageTintEnabled ? 0.82 : 0.0) : 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var statsGroup: some View {
        let cards = HStack(spacing: 14) {
            statCard(
                title: "\(itemGroups.active.count)",
                subtitle: itemGroups.active.count == 1 ? "Assignment" : "Assignments"
            )

            statCard(
                title: itemGroups.nextUpcoming.map {
                    $0.timestamp.formatted(.dateTime.month(.abbreviated).day().hour().minute())
                } ?? "None",
                subtitle: "Next Deadline"
            )
        }

        if #available(iOS 26.0, macOS 26.0, *) {
            GlassEffectContainer(spacing: 18) {
                cards
            }
        } else {
            cards
        }
    }
}

private struct AssignmentEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var draft: AssignmentDraft
    let sessionID: UUID
    let isEditing: Bool
    let accentColor: Color
    let onSave: () -> Void

    @FocusState private var isNameFocused: Bool

    private var trimmedName: String {
        draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Assignment title", text: $draft.name)
                        .font(.title2.weight(.semibold))
                        .focused($isNameFocused)

                    TextEditor(text: $draft.details)
                        .frame(minHeight: 140)
                }

                Section("Deadline") {
                    DatePicker(
                        "Date",
                        selection: $draft.dueDate,
                        displayedComponents: [.date]
                    )
                    .datePickerStyle(.graphical)

                    DatePicker(
                        "Time",
                        selection: $draft.dueDate,
                        displayedComponents: [.hourAndMinute]
                    )
                    .datePickerStyle(.compact)
                }
            }
            .navigationTitle(trimmedName.isEmpty ? "Assignment" : trimmedName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onSave()
                    }
                    .disabled(trimmedName.isEmpty)
                    .tint(accentColor)
                }
            }
        }
        .interactiveDismissDisabled(false)
        .task(id: sessionID) {
            isNameFocused = false
            try? await Task.sleep(for: .milliseconds(180))
            isNameFocused = true
        }
        .onDisappear {
            isNameFocused = false
        }
        .id(sessionID)
        .presentationDetents([.large])
    }
}

private struct ArchiveSheet: View {
    @Environment(\.dismiss) private var dismiss

    let items: [Item]
    let accentColor: Color
    let onRestore: (Item) -> Void

    var body: some View {
        NavigationStack {
            List {
                if items.isEmpty {
                    Text("No completed assignments")
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(items) { item in
                        HStack(spacing: 14) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(accentColor)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.name)
                                    .font(.headline)

                                Text(item.timestamp.formatted(.dateTime.month(.abbreviated).day().hour().minute()))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Button("Restore") {
                                onRestore(item)
                            }
                            .plannerGlassButtonStyle(prominent: true)
                            .tint(accentColor)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Archive")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var backgroundTopRaw: String
    @Binding var backgroundBottomRaw: String
    @Binding var accentRaw: String
    @Binding var cardTintRaw: String
    @Binding var backgroundImageData: Data
    @Binding var selectedPhoto: PhotosPickerItem?
    @Binding var savedThemesData: Data
    @Binding var backgroundImageTintEnabled: Bool
    let onResetAllData: () -> Void

    @State private var showingSaveThemeSheet = false
    @State private var showingResetConfirmation = false
    @State private var themeName = ""

    private var savedThemes: [SavedTheme] {
        guard let themes = try? JSONDecoder().decode([SavedTheme].self, from: savedThemesData) else {
            return []
        }
        return themes
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Theme Presets") {
                    ThemePresetPicker(
                        backgroundTopRaw: $backgroundTopRaw,
                        backgroundBottomRaw: $backgroundBottomRaw,
                        accentRaw: $accentRaw,
                        cardTintRaw: $cardTintRaw,
                    )
                }

                Section("Photo Background") {
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        HStack(spacing: 12) {
                            Image(systemName: "photo.on.rectangle")
                                .foregroundStyle(.primary)

                            Text(backgroundImageData.isEmpty ? "Choose Photo" : "Change Photo")

                            Spacer()

                            if !backgroundImageData.isEmpty {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .plannerGlassButtonStyle()

                    if !backgroundImageData.isEmpty {
                        Toggle("Use Tint Overlay", isOn: $backgroundImageTintEnabled)

                        Button("Remove Photo", role: .destructive) {
                            backgroundImageData = Data()
                            selectedPhoto = nil
                        }
                        .plannerGlassButtonStyle()
                    } else {
                        Text("Add a photo if you want the background image to show through the app.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Saved Themes") {
                    Button("Save Current Theme") {
                        themeName = suggestedThemeName
                        showingSaveThemeSheet = true
                    }
                    .plannerGlassButtonStyle()

                    SavedThemePicker(
                        savedThemes: savedThemes,
                        backgroundTopRaw: $backgroundTopRaw,
                        backgroundBottomRaw: $backgroundBottomRaw,
                        accentRaw: $accentRaw,
                        cardTintRaw: $cardTintRaw,
                        backgroundImageData: $backgroundImageData,
                        selectedPhoto: $selectedPhoto,
                        onDelete: deleteTheme
                    )
                }

                Section("Colors") {
                    ThemeOptionSection(title: "Accent", selection: $accentRaw)
                    ThemeOptionSection(title: "Card Tint", selection: $cardTintRaw)
                    ThemeOptionSection(title: "Background Top", selection: $backgroundTopRaw)
                    ThemeOptionSection(title: "Background Bottom", selection: $backgroundBottomRaw)
                }

                Section {
                    Button("Reset All Data", role: .destructive) {
                        showingResetConfirmation = true
                    }
                    .frame(maxWidth: .infinity)
                    .plannerGlassButtonStyle()
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showingSaveThemeSheet) {
                SaveThemeSheet(themeName: $themeName) {
                    saveTheme()
                }
            }
            .confirmationDialog(
                "Reset all saved data?",
                isPresented: $showingResetConfirmation,
                titleVisibility: .visible
            ) {
                Button("Reset All Data", role: .destructive) {
                    onResetAllData()
                    dismiss()
                }

                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes assignments, completed work, saved themes, and your current appearance settings.")
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.large])
    }

    private var suggestedThemeName: String {
        "Theme \(savedThemes.count + 1)"
    }

    private func saveTheme() {
        let trimmedName = themeName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        var themes = savedThemes
        themes.append(
            SavedTheme(
                name: trimmedName,
                backgroundTopRaw: backgroundTopRaw,
                backgroundBottomRaw: backgroundBottomRaw,
                accentRaw: accentRaw,
                cardTintRaw: cardTintRaw,
                backgroundImageData: backgroundImageData
            )
        )
        persist(themes)
        showingSaveThemeSheet = false
    }

    private func deleteTheme(_ theme: SavedTheme) {
        persist(savedThemes.filter { $0.id != theme.id })
    }

    private func persist(_ themes: [SavedTheme]) {
        guard let data = try? JSONEncoder().encode(themes) else { return }
        savedThemesData = data
    }
}

private struct ThemeOptionPicker: View {
    @Binding var selection: String

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 2)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(ThemeColorOption.allCases) { option in
                Button {
                    selection = option.rawValue
                } label: {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(option.color)
                            .frame(width: 24, height: 24)

                        Text(option.title)
                            .font(.subheadline.weight(.semibold))

                        Spacer()

                        if selection == option.rawValue {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(option.color)
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(option.color.opacity(selection == option.rawValue ? 0.16 : 0.08))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct ThemeOptionSection: View {
    let title: String
    @Binding var selection: String
    @State private var isExpanded = false

    private var selectedOption: ThemeColorOption {
        ThemeColorOption(rawValue: selection) ?? .ocean
    }

    var body: some View {
        Section {
            DisclosureGroup(isExpanded: $isExpanded) {
                ThemeOptionPicker(selection: $selection)
                    .padding(.top, 8)
            } label: {
                HStack(spacing: 12) {
                    Circle()
                        .fill(selectedOption.color)
                        .frame(width: 18, height: 18)

                    Text(title)
                        .font(.subheadline.weight(.semibold))

                    Spacer()

                    Text(selectedOption.title)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.9)
                }
                .padding(.vertical, 4)
            }
            .plannerInteractiveGlass(tint: selectedOption.color, cornerRadius: 16)
        }
    }
}

private struct ThemePresetPicker: View {
    @Binding var backgroundTopRaw: String
    @Binding var backgroundBottomRaw: String
    @Binding var accentRaw: String
    @Binding var cardTintRaw: String

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 2)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(ThemePreset.allCases) { preset in
                Button {
                    apply(preset)
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(preset.palette.top.color)
                            Circle()
                                .fill(preset.palette.bottom.color)
                            Circle()
                                .fill(preset.palette.accent.color)
                            Circle()
                                .fill(preset.palette.card.color)
                        }
                        .frame(height: 18)

                        Text(preset.title)
                            .font(.subheadline.weight(.semibold))
                    }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .plannerInteractiveGlass(
                    tint: isSelected(preset) ? preset.palette.accent.color : preset.palette.card.color,
                    cornerRadius: 18
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(isSelected(preset) ? preset.palette.accent.color.opacity(0.4) : Color.clear, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }

    private func apply(_ preset: ThemePreset) {
        backgroundTopRaw = preset.palette.top.rawValue
        backgroundBottomRaw = preset.palette.bottom.rawValue
        accentRaw = preset.palette.accent.rawValue
        cardTintRaw = preset.palette.card.rawValue
    }

    private func isSelected(_ preset: ThemePreset) -> Bool {
        backgroundTopRaw == preset.palette.top.rawValue &&
        backgroundBottomRaw == preset.palette.bottom.rawValue &&
        accentRaw == preset.palette.accent.rawValue &&
        cardTintRaw == preset.palette.card.rawValue
    }
}

private struct SavedThemePicker: View {
    let savedThemes: [SavedTheme]
    @Binding var backgroundTopRaw: String
    @Binding var backgroundBottomRaw: String
    @Binding var accentRaw: String
    @Binding var cardTintRaw: String
    @Binding var backgroundImageData: Data
    @Binding var selectedPhoto: PhotosPickerItem?
    let onDelete: (SavedTheme) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 2)

    var body: some View {
        if savedThemes.isEmpty {
            Text("Save a theme to keep it here.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(savedThemes) { theme in
                    ZStack(alignment: .topTrailing) {
                        Button {
                            apply(theme)
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(themeOption(for: theme.backgroundTopRaw).color)
                                    Circle()
                                        .fill(themeOption(for: theme.backgroundBottomRaw).color)
                                    Circle()
                                        .fill(themeOption(for: theme.accentRaw).color)
                                    Circle()
                                        .fill(themeOption(for: theme.cardTintRaw).color)
                                }
                                .frame(height: 18)

                                HStack(alignment: .top) {
                                    Text(theme.name)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(2)

                                    Spacer()

                                    if isSelected(theme) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(themeOption(for: theme.accentRaw).color)
                                    }
                                }

                                HStack {
                                    if !theme.backgroundImageData.isEmpty {
                                        Label("Photo", systemImage: "photo")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .plannerInteractiveGlass(
                                tint: themeOption(for: theme.accentRaw).color,
                                cornerRadius: 18
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(themeOption(for: theme.accentRaw).color.opacity(isSelected(theme) ? 0.4 : 0), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)

                        Button(role: .destructive) {
                            onDelete(theme)
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption.weight(.semibold))
                                .frame(width: 28, height: 28)
                                .plannerInteractiveGlass(tint: .red, cornerRadius: 14)
                        }
                        .buttonStyle(.plain)
                        .padding(8)
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func isSelected(_ theme: SavedTheme) -> Bool {
        backgroundTopRaw == theme.backgroundTopRaw &&
        backgroundBottomRaw == theme.backgroundBottomRaw &&
        accentRaw == theme.accentRaw &&
        cardTintRaw == theme.cardTintRaw &&
        backgroundImageData == theme.backgroundImageData
    }

    private func apply(_ theme: SavedTheme) {
        backgroundTopRaw = theme.backgroundTopRaw
        backgroundBottomRaw = theme.backgroundBottomRaw
        accentRaw = theme.accentRaw
        cardTintRaw = theme.cardTintRaw
        backgroundImageData = theme.backgroundImageData
        selectedPhoto = nil
    }

    private func themeOption(for rawValue: String) -> ThemeColorOption {
        ThemeColorOption(rawValue: rawValue) ?? .ocean
    }
}

private struct SaveThemeSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var themeName: String
    let onSave: () -> Void

    private var trimmedName: String {
        themeName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Theme name", text: $themeName)
            }
            .navigationTitle("Save Theme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave()
                    }
                    .disabled(trimmedName.isEmpty)
                }
            }
        }
        .presentationDetents([.fraction(0.28)])
    }
}

@MainActor
private final class NotificationManager: NSObject {
    static let shared = NotificationManager()

    private let center = UNUserNotificationCenter.current()
    private let identifierPrefix = "daily-summary-"

    private override init() {
        super.init()
        center.delegate = self
    }

    func requestAuthorizationIfNeeded() async {
        let settings = await center.notificationSettings()

        guard settings.authorizationStatus == .notDetermined else {
            return
        }

        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return
        }
    }

    func refreshNotifications(for items: [Item]) async {
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            return
        }

        let identifiers = await pendingAssignmentIdentifiers()
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)

        let groupedItems = Dictionary(grouping: items.filter { !$0.isCompleted }) { item in
            Calendar.current.startOfDay(for: item.timestamp)
        }

        for (day, dayItems) in groupedItems {
            let summaryDate = summaryTriggerDate(for: day)
            guard let summaryDate, summaryDate > .now else { continue }

            let content = UNMutableNotificationContent()
            content.title = notificationTitle(for: day)
            content.body = notificationBody(for: dayItems)
            content.sound = .default

            let components = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: summaryDate
            )

            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: identifier(for: day),
                content: content,
                trigger: trigger
            )

            do {
                try await center.add(request)
            } catch {
                continue
            }
        }
    }

    private func pendingAssignmentIdentifiers() async -> [String] {
        let requests = await center.pendingNotificationRequests()
        return requests
            .map(\.identifier)
            .filter { $0.hasPrefix(identifierPrefix) }
    }

    private func identifier(for day: Date) -> String {
        let dayKey = day.formatted(.iso8601.year().month().day())
        return "\(identifierPrefix)\(dayKey)"
    }

    private func notificationTitle(for day: Date) -> String {
        if Calendar.current.isDateInToday(day) {
            return "Due Today"
        }

        return "Due \(day.formatted(.dateTime.weekday(.wide)))"
    }

    private func notificationBody(for items: [Item]) -> String {
        let sortedItems = items.sorted { $0.timestamp < $1.timestamp }
        let names = sortedItems.map(\.name)

        if names.count == 1 {
            return names[0]
        }

        if names.count == 2 {
            return "\(names[0]) and \(names[1])"
        }

        let preview = names.prefix(2).joined(separator: ", ")
        let remainingCount = names.count - 2
        return "\(preview), and \(remainingCount) more"
    }

    private func summaryTriggerDate(for day: Date) -> Date? {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: .now)

        guard day >= startOfToday else {
            return nil
        }

        if calendar.isDateInToday(day) {
            if let sixAMToday = calendar.date(bySettingHour: 6, minute: 0, second: 0, of: day),
               sixAMToday > .now {
                return sixAMToday
            }

            return calendar.date(byAdding: .minute, value: 1, to: .now)
        }

        return calendar.date(
            bySettingHour: 6,
            minute: 0,
            second: 0,
            of: day
        )
    }
}

extension NotificationManager: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .badge]
    }
}

private extension Calendar {
    func startOfMonth(for date: Date) -> Date {
        self.date(from: dateComponents([.year, .month], from: date)) ?? date
    }
}

private extension View {
    @ViewBuilder
    func plannerGlassSurface(
        theme: ThemePalette,
        cornerRadius: CGFloat,
        tint: Color,
        elevatedContrast: Bool = false
    ) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(tint.opacity(elevatedContrast ? 0.14 : 0.08))
                )
                .glassEffect(
                    .regular.tint(tint.opacity(elevatedContrast ? 0.28 : 0.22)).interactive(),
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(theme.accent.opacity(elevatedContrast ? 0.18 : 0.12), lineWidth: 1)
                )
        } else {
            self
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(theme.cardTint.opacity(elevatedContrast ? 0.22 : 0.14))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(theme.accent.opacity(elevatedContrast ? 0.18 : 0.12), lineWidth: 1)
                )
        }
    }

    @ViewBuilder
    func plannerInteractiveGlass(tint: Color, cornerRadius: CGFloat) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(tint.opacity(0.06))
                )
                .glassEffect(
                    .regular.tint(tint.opacity(0.2)).interactive(),
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
        } else {
            self
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(tint.opacity(0.12))
                )
        }
    }

    @ViewBuilder
    func plannerGlassButtonStyle(prominent: Bool = false) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            if prominent {
                self.buttonStyle(.glassProminent)
            } else {
                self.buttonStyle(.glass)
            }
        } else {
            self
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Item.self, inMemory: true)
}
