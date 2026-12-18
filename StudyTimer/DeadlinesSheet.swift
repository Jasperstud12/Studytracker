import SwiftUI

struct DeadlinesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var storage: StorageManager
    let defaultSubjectId: String

    @State private var displayedMonth: Date = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date())) ?? Date()
    @State private var selectedDayKey: String? = nil
    @State private var showAddSheet = false
    @State private var editingDeadline: DeadlineEvent? = nil

    private struct CalendarCell: Identifiable {
        let id: String
        let dayNumber: Int
        let dayKey: String
        let isCurrentMonth: Bool
        let isToday: Bool
    }

    private var subjectMap: [String: Subject] {
        Dictionary(uniqueKeysWithValues: storage.subjects.map { ($0.id, $0) })
    }

    private var deadlinesByDate: [String: [DeadlineEvent]] {
        Dictionary(grouping: storage.deadlines, by: { $0.date })
    }

    private var filteredDeadlines: [DeadlineEvent] {
        let all = storage.deadlines.sorted { $0.date < $1.date }
        guard let key = selectedDayKey else { return all }
        return all.filter { $0.date == key }
    }

    private var monthCells: [CalendarCell] {
        let cal = Calendar.current
        guard let range = cal.range(of: .day, in: .month, for: displayedMonth),
              let firstOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: displayedMonth)) else {
            return []
        }

        let firstWeekday = (cal.component(.weekday, from: firstOfMonth) + 5) % 7 // Mon=0..Sun=6
        let totalDays = range.count
        let totalSlots = Int(ceil(Double(firstWeekday + totalDays) / 7.0)) * 7
        let todayKey = TimeFormat.dayKey(Date())

        var cells: [CalendarCell] = []
        for idx in 0..<totalSlots {
            let dayOffset = idx - firstWeekday
            guard let cellDate = cal.date(byAdding: .day, value: dayOffset, to: firstOfMonth) else { continue }
            let key = TimeFormat.dayKey(cellDate)
            let dayNum = cal.component(.day, from: cellDate)
            let inMonth = dayOffset >= 0 && dayOffset < totalDays
            cells.append(
                CalendarCell(
                    id: "\(idx)-\(key)",
                    dayNumber: dayNum,
                    dayKey: key,
                    isCurrentMonth: inMonth,
                    isToday: key == todayKey
                )
            )
        }
        return cells
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        // Mini Calendar Card
                        VStack(spacing: 10) {
                            HStack {
                                Button {
                                    shiftMonth(by: -1)
                                } label: {
                                    Image(systemName: "chevron.left")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .frame(width: 32, height: 32)
                                        .background(AppTheme.cardElevated)
                                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                }

                                Spacer()

                                Text(displayedMonth.formatted(.dateTime.month(.wide).year()))
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(AppTheme.textPrimary)

                                Spacer()

                                Button {
                                    shiftMonth(by: 1)
                                } label: {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(AppTheme.textPrimary)
                                        .frame(width: 32, height: 32)
                                        .background(AppTheme.cardElevated)
                                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                }
                            }

                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                                ForEach(["MO", "TU", "WE", "TH", "FR", "SA", "SU"], id: \.self) { wd in
                                    Text(wd)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(AppTheme.textMuted)
                                        .frame(maxWidth: .infinity)
                                }
                            }

                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                                ForEach(monthCells) { cell in
                                    calendarCellView(cell)
                                }
                            }
                        }
                        .padding(14)
                        .background(AppTheme.card)
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(AppTheme.border, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                        // Filter Bar when a day is selected
                        if let key = selectedDayKey {
                            HStack {
                                Text("Selected: \(key)")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                Spacer()
                                Button("+ Add on date") {
                                    showAddSheet = true
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AppTheme.blue)

                                Button("Show all") {
                                    selectedDayKey = nil
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AppTheme.textMuted)
                            }
                            .padding(.horizontal, 4)
                        }

                        // Deadlines List
                        if filteredDeadlines.isEmpty {
                            Text(selectedDayKey == nil ? "No exams or deadlines yet. Tap + Add above." : "No exams or deadlines on this date.")
                                .font(.system(size: 13))
                                .foregroundStyle(AppTheme.textMuted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                                .background(AppTheme.card)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(AppTheme.border, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        } else {
                            LazyVStack(spacing: 8) {
                                ForEach(filteredDeadlines) { item in
                                    deadlineRow(item)
                                }
                            }
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Exams & Deadlines")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("+ Add") {
                        showAddSheet = true
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(AppTheme.blue)
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            DeadlineEditorSheet(
                storage: storage,
                defaultSubjectId: defaultSubjectId,
                presetDateKey: selectedDayKey,
                existingDeadline: nil
            )
        }
        .sheet(item: $editingDeadline) { item in
            DeadlineEditorSheet(
                storage: storage,
                defaultSubjectId: item.subjectId,
                presetDateKey: nil,
                existingDeadline: item
            )
        }
        .preferredColorScheme(.dark)
    }

    private func shiftMonth(by delta: Int) {
        if let next = Calendar.current.date(byAdding: .month, value: delta, to: displayedMonth) {
            displayedMonth = next
        }
    }

    private func calendarCellView(_ cell: CalendarCell) -> some View {
        let events = deadlinesByDate[cell.dayKey] ?? []
        let isSelected = selectedDayKey == cell.dayKey

        return Button {
            selectedDayKey = isSelected ? nil : cell.dayKey
            Haptics.impact(.light)
        } label: {
            VStack(spacing: 2) {
                Text("\(cell.dayNumber)")
                    .font(.system(size: 12, weight: cell.isToday || isSelected ? .bold : .medium))
                    .foregroundStyle(cell.isToday ? Color(hex: "#93C5FD") : AppTheme.textPrimary)

                HStack(spacing: 2) {
                    ForEach(Array(events.prefix(3))) { ev in
                        Circle()
                            .fill(ev.isExam ? AppTheme.danger : AppTheme.blue)
                            .frame(width: 4.5, height: 4.5)
                    }
                }
                .frame(height: 5)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(isSelected ? AppTheme.blue.opacity(0.22) : Color.clear)
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(cell.isToday || isSelected ? AppTheme.blue : Color.clear, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .opacity(cell.isCurrentMonth ? 1.0 : 0.25)
        }
        .buttonStyle(.plain)
    }

    private func deadlineRow(_ item: DeadlineEvent) -> some View {
        let subj = subjectMap[item.subjectId]
        let diff = item.daysUntil ?? 0
        let countdownText: String = {
            if diff == 0 { return "Today" }
            if diff > 0 { return "in \(diff)d" }
            return "\(abs(diff))d ago"
        }()
        let countdownColor: Color = {
            if diff == 0 { return Color(hex: "#FCA5A5") }
            if diff > 0 && diff <= 7 { return Color(hex: "#FCD34D") }
            if diff < 0 { return AppTheme.textMuted }
            return AppTheme.textSecondary
        }()
        let dateLabel = item.parsedDate?.formatted(.dateTime.month(.abbreviated).day()) ?? item.date

        return Button {
            editingDeadline = item
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(item.isExam ? "EXAM" : "DEADLINE")
                            .font(.system(size: 9, weight: .bold))
                            .tracking(0.5)
                            .foregroundStyle(item.isExam ? Color(hex: "#FCA5A5") : Color(hex: "#93C5FD"))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background((item.isExam ? AppTheme.danger : AppTheme.blue).opacity(0.16))
                            .clipShape(Capsule())

                        Text(item.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)
                    }

                    HStack(spacing: 6) {
                        if let subj {
                            Circle()
                                .fill(subj.color)
                                .frame(width: 7, height: 7)
                            Text(subj.name)
                                .font(.system(size: 11))
                                .foregroundStyle(AppTheme.textMuted)
                                .lineLimit(1)
                            Text("•")
                                .font(.system(size: 11))
                                .foregroundStyle(AppTheme.textMuted)
                        }
                        Text(dateLabel)
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textMuted)
                    }

                    if !item.note.isEmpty {
                        Text(item.note)
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 6)

                Text(countdownText)
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(countdownColor)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background(AppTheme.card)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct DeadlineEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var storage: StorageManager

    let existingDeadline: DeadlineEvent?

    @State private var title: String
    @State private var kind: String
    @State private var date: Date
    @State private var subjectId: String
    @State private var note: String

    init(
        storage: StorageManager,
        defaultSubjectId: String,
        presetDateKey: String?,
        existingDeadline: DeadlineEvent?
    ) {
        self.storage = storage
        self.existingDeadline = existingDeadline

        if let existing = existingDeadline {
            _title = State(initialValue: existing.title)
            _kind = State(initialValue: existing.kind)
            _date = State(initialValue: existing.parsedDate ?? Date())
            _subjectId = State(initialValue: existing.subjectId)
            _note = State(initialValue: existing.note)
        } else {
            let initialDate: Date = {
                if let key = presetDateKey {
                    let parts = key.split(separator: "-").compactMap { Int($0) }
                    if parts.count == 3 {
                        var comps = DateComponents()
                        comps.year = parts[0]
                        comps.month = parts[1]
                        comps.day = parts[2]
                        if let d = Calendar.current.date(from: comps) { return d }
                    }
                }
                return Date()
            }()
            _title = State(initialValue: "")
            _kind = State(initialValue: "exam")
            _date = State(initialValue: initialDate)
            _subjectId = State(initialValue: defaultSubjectId)
            _note = State(initialValue: "")
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("TITLE")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.textMuted)
                                .tracking(0.8)

                            TextField("e.g., Wind Energy Exam, Report 1...", text: $title)
                                .padding(12)
                                .background(AppTheme.card)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(AppTheme.border, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .foregroundStyle(AppTheme.textPrimary)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("TYPE")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.textMuted)
                                .tracking(0.8)

                            Picker("Type", selection: $kind) {
                                Text("Exam").tag("exam")
                                Text("Deadline").tag("deadline")
                            }
                            .pickerStyle(.segmented)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("DATE")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.textMuted)
                                .tracking(0.8)

                            DatePicker("Date", selection: $date, displayedComponents: [.date])
                                .datePickerStyle(.compact)
                                .labelsHidden()
                                .tint(AppTheme.blue)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(AppTheme.card)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(AppTheme.border, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("SUBJECT / PROJECT")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.textMuted)
                                .tracking(0.8)

                            Picker("Subject", selection: $subjectId) {
                                Text("General / No Subject").tag("")
                                ForEach(storage.subjects.filter { !$0.archived || $0.id == subjectId }) { subj in
                                    Text(subj.name).tag(subj.id)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(AppTheme.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(AppTheme.card)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("OPTIONAL NOTE")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.textMuted)
                                .tracking(0.8)

                            TextField("e.g., Chapters 1-7, Room Hall B...", text: $note)
                                .padding(12)
                                .background(AppTheme.card)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(AppTheme.border, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .foregroundStyle(AppTheme.textPrimary)
                        }

                        Button(action: save) {
                            Text(existingDeadline == nil ? "Save" : "Save Changes")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? AppTheme.blue.opacity(0.35) : AppTheme.blue)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        if let existing = existingDeadline {
                            Button {
                                Haptics.notify(.warning)
                                storage.deleteDeadline(id: existing.id)
                                dismiss()
                            } label: {
                                Text("Delete")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Color(hex: "#F87171"))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(AppTheme.danger.opacity(0.12))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(AppTheme.danger.opacity(0.28), lineWidth: 1)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle(existingDeadline == nil ? "Add Exam / Deadline" : "Edit Exam / Deadline")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let key = TimeFormat.dayKey(date)
        let cleanedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        if let existing = existingDeadline {
            let updated = DeadlineEvent(
                id: existing.id,
                title: trimmed,
                subjectId: subjectId,
                date: key,
                kind: kind,
                note: cleanedNote
            )
            storage.updateDeadline(updated)
        } else {
            let created = DeadlineEvent(
                title: trimmed,
                subjectId: subjectId,
                date: key,
                kind: kind,
                note: cleanedNote
            )
            storage.addDeadline(created)
        }
        Haptics.notify(.success)
        dismiss()
    }
}
