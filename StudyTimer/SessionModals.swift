import SwiftUI

// MARK: - Reusable Session Row Card

struct SessionRowCard: View {
    let session: StudySession
    let subject: Subject?
    let showDate: Bool
    let onTap: () -> Void

    private var timeLabel: String {
        if showDate {
            return "\(session.endTime.formatted(.dateTime.month(.abbreviated).day())) • \(session.endTime.formatted(.dateTime.hour().minute()))"
        }
        return session.endTime.formatted(.dateTime.hour().minute())
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Circle()
                    .fill(subject?.color ?? AppTheme.blue)
                    .frame(width: 10, height: 10)
                    .padding(.top, 5)
                    .frame(maxHeight: .infinity, alignment: .top)

                VStack(alignment: .leading, spacing: 3) {
                    Text(subject?.name ?? "Unknown Subject")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    if !session.note.isEmpty {
                        Text(session.note)
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.textSecondary)
                            .lineLimit(2)
                    }

                    Text(timeLabel)
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textMuted)
                }

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    Text(TimeFormat.human(session.durationSec))
                        .font(.system(size: 15, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.textPrimary)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.textMuted)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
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

// MARK: - Finish & Log Stopwatch Sheet

struct FinishLogSheet: View {
    @Environment(\.dismiss) private var dismiss
    let subject: Subject
    let elapsedSec: Int
    let onSave: (String) -> Void

    @State private var note: String = ""

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(subject.color)
                            .frame(width: 10, height: 10)
                        Text(subject.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text(TimeFormat.hms(TimeInterval(elapsedSec)))
                            .font(.system(size: 17, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.green)
                    }
                    .padding(14)
                    .background(AppTheme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(AppTheme.border, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 6) {
                        Text("OPTIONAL SESSION NOTE")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(AppTheme.textMuted)
                            .tracking(0.8)

                        TextField("e.g., Lecture 6 summary, script debugging...", text: $note)
                            .padding(12)
                            .background(AppTheme.card)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(AppTheme.textPrimary)
                    }

                    Button {
                        Haptics.notify(.success)
                        onSave(note.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    } label: {
                        Text("Save Session")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Color(hex: "#052E16"))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AppTheme.green)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .padding(.top, 4)

                    Spacer()
                }
                .padding(18)
            }
            .navigationTitle("Log Study Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
        .presentationDetents([.height(310)])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }
}

// MARK: - Manual Entry & Edit Session Sheet

struct SessionEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Bindable var storage: StorageManager
    let defaultSubjectId: String
    let existingSession: StudySession?

    @State private var selectedSubjectId: String
    @State private var sessionDate: Date
    @State private var hours: Int
    @State private var minutes: Int
    @State private var note: String

    init(storage: StorageManager, defaultSubjectId: String, existingSession: StudySession? = nil) {
        self.storage = storage
        self.defaultSubjectId = defaultSubjectId
        self.existingSession = existingSession

        if let sess = existingSession {
            let totalMins = max(1, Int((Double(sess.durationSec) / 60.0).rounded()))
            _selectedSubjectId = State(initialValue: sess.subjectId)
            _sessionDate = State(initialValue: sess.endTime)
            _hours = State(initialValue: totalMins / 60)
            _minutes = State(initialValue: totalMins % 60)
            _note = State(initialValue: sess.note)
        } else {
            _selectedSubjectId = State(initialValue: defaultSubjectId)
            _sessionDate = State(initialValue: Date())
            _hours = State(initialValue: 0)
            _minutes = State(initialValue: 45)
            _note = State(initialValue: "")
        }
    }

    private var availableSubjects: [Subject] {
        storage.subjects.filter { !$0.archived || $0.id == selectedSubjectId }
    }

    private var totalMinutes: Int {
        max(0, hours) * 60 + max(0, minutes)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        // Subject Picker
                        VStack(alignment: .leading, spacing: 6) {
                            Text("SUBJECT / PROJECT")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.textMuted)
                                .tracking(0.8)

                            Picker("Subject", selection: $selectedSubjectId) {
                                ForEach(availableSubjects) { subj in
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

                        // Date Picker
                        VStack(alignment: .leading, spacing: 6) {
                            Text("DATE")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.textMuted)
                                .tracking(0.8)

                            DatePicker(
                                "Session Date",
                                selection: $sessionDate,
                                in: ...Date(),
                                displayedComponents: [.date]
                            )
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

                        // Duration Inputs
                        VStack(alignment: .leading, spacing: 6) {
                            Text("DURATION")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.textMuted)
                                .tracking(0.8)

                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Hours")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(AppTheme.textSecondary)
                                    Stepper(value: $hours, in: 0...24) {
                                        Text("\(hours)h")
                                            .font(.system(size: 16, weight: .bold))
                                            .monospacedDigit()
                                            .foregroundStyle(AppTheme.textPrimary)
                                    }
                                }
                                .padding(12)
                                .background(AppTheme.card)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(AppTheme.border, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Minutes")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(AppTheme.textSecondary)
                                    Stepper(value: $minutes, in: 0...59) {
                                        Text("\(minutes)m")
                                            .font(.system(size: 16, weight: .bold))
                                            .monospacedDigit()
                                            .foregroundStyle(AppTheme.textPrimary)
                                    }
                                }
                                .padding(12)
                                .background(AppTheme.card)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(AppTheme.border, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }

                        // Note
                        VStack(alignment: .leading, spacing: 6) {
                            Text("OPTIONAL NOTE")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.textMuted)
                                .tracking(0.8)

                            TextField("e.g., Past paper review, lab report...", text: $note)
                                .padding(12)
                                .background(AppTheme.card)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(AppTheme.border, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .foregroundStyle(AppTheme.textPrimary)
                        }

                        // Save Button
                        Button(action: saveSession) {
                            Text(existingSession == nil ? "Save Session" : "Save Changes")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(Color(hex: "#052E16"))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(totalMinutes > 0 ? AppTheme.green : AppTheme.green.opacity(0.35))
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .disabled(totalMinutes < 1)
                        .padding(.top, 4)

                        // Delete Button (Edit Mode Only)
                        if let existing = existingSession {
                            Button {
                                Haptics.notify(.warning)
                                storage.deleteSession(id: existing.id)
                                dismiss()
                            } label: {
                                Text("Delete Session")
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
            .navigationTitle(existingSession == nil ? "Log Manual Session" : "Edit Session")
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

    private func saveSession() {
        guard totalMinutes >= 1 else { return }
        let durationSec = totalMinutes * 60
        let cleanedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let cal = Calendar.current
        let isToday = cal.isDateInToday(sessionDate)

        let computedEnd: Date
        if let existing = existingSession {
            if cal.isDate(existing.endTime, inSameDayAs: sessionDate) {
                computedEnd = existing.endTime
            } else {
                let timeComps = cal.dateComponents([.hour, .minute], from: existing.endTime)
                var dayComps = cal.dateComponents([.year, .month, .day], from: sessionDate)
                dayComps.hour = timeComps.hour ?? 12
                dayComps.minute = timeComps.minute ?? 0
                computedEnd = cal.date(from: dayComps) ?? sessionDate
            }
            let updated = StudySession(
                id: existing.id,
                subjectId: selectedSubjectId,
                startTime: computedEnd.addingTimeInterval(-TimeInterval(durationSec)),
                endTime: computedEnd,
                durationSec: durationSec,
                note: cleanedNote
            )
            storage.updateSession(updated)
        } else {
            if isToday {
                computedEnd = Date()
            } else {
                var dayComps = cal.dateComponents([.year, .month, .day], from: sessionDate)
                dayComps.hour = 12
                dayComps.minute = 0
                computedEnd = cal.date(from: dayComps) ?? sessionDate
            }
            let newSession = StudySession(
                subjectId: selectedSubjectId,
                startTime: computedEnd.addingTimeInterval(-TimeInterval(durationSec)),
                endTime: computedEnd,
                durationSec: durationSec,
                note: cleanedNote
            )
            storage.addSession(newSession)
        }

        Haptics.notify(.success)
        dismiss()
    }
}

// MARK: - Add / Edit Subject Sheet

struct SubjectEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Bindable var storage: StorageManager
    let existingSubject: Subject?
    let onCreated: ((Subject) -> Void)?

    @State private var name: String
    @State private var colorHex: String
    @State private var note: String

    init(storage: StorageManager, existingSubject: Subject? = nil, onCreated: ((Subject) -> Void)? = nil) {
        self.storage = storage
        self.existingSubject = existingSubject
        self.onCreated = onCreated
        let nextOrder = storage.subjects.count
        _name = State(initialValue: existingSubject?.name ?? "")
        _colorHex = State(initialValue: existingSubject?.colorHex ?? AppTheme.paletteHex[nextOrder % AppTheme.paletteHex.count])
        _note = State(initialValue: existingSubject?.note ?? "")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("NAME")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(AppTheme.textMuted)
                            .tracking(0.8)

                        TextField("e.g., Thermodynamics", text: $name)
                            .padding(12)
                            .background(AppTheme.card)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(AppTheme.textPrimary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("COLOR TAG")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(AppTheme.textMuted)
                            .tracking(0.8)

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8), spacing: 10) {
                            ForEach(AppTheme.paletteHex, id: \.self) { hex in
                                Button {
                                    colorHex = hex
                                    Haptics.impact(.light)
                                } label: {
                                    Circle()
                                        .fill(Color(hex: hex))
                                        .frame(width: 30, height: 30)
                                        .overlay(
                                            Circle()
                                                .stroke(Color.white, lineWidth: colorHex == hex ? 2.5 : 0)
                                                .padding(-2)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("PINNED NOTE / GOAL")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(AppTheme.textMuted)
                            .tracking(0.8)

                        TextField("e.g., Exam prep — focus on past papers", text: $note)
                            .padding(12)
                            .background(AppTheme.card)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(AppTheme.textPrimary)
                    }

                    Button {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

                        if let subj = existingSubject {
                            var updated = subj
                            updated.name = trimmed
                            updated.colorHex = colorHex
                            updated.note = trimmedNote
                            storage.updateSubject(updated)
                        } else {
                            let newSubj = Subject(
                                name: trimmed,
                                colorHex: colorHex,
                                note: trimmedNote,
                                archived: false,
                                sortOrder: storage.subjects.count
                            )
                            storage.addSubject(newSubj)
                            onCreated?(newSubj)
                        }
                        Haptics.notify(.success)
                        dismiss()
                    } label: {
                        Text(existingSubject == nil ? "Add Subject" : "Save Changes")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? AppTheme.blue.opacity(0.35) : AppTheme.blue)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .padding(.top, 4)

                    Spacer()
                }
                .padding(18)
            }
            .navigationTitle(existingSubject == nil ? "New Subject" : "Edit Subject")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }
}
