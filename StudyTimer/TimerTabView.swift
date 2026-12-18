import SwiftUI

struct TimerTabView: View {
    @Bindable var storage: StorageManager
    @Bindable var timerVM: TimerViewModel

    @State private var showFinishSheet = false
    @State private var showManualEntrySheet = false
    @State private var showAddSubjectSheet = false
    @State private var showCalendarSheet = false
    @State private var editingSession: StudySession? = nil

    private var subjects: [Subject] { storage.subjects }
    private var sessions: [StudySession] { storage.sessions }

    private var activeSubjects: [Subject] {
        subjects.filter { !$0.archived }
    }

    private var currentSubject: Subject? {
        activeSubjects.first(where: { $0.id == timerVM.activeSubjectId }) ?? activeSubjects.first ?? subjects.first
    }

    private var subjectMap: [String: Subject] {
        Dictionary(uniqueKeysWithValues: subjects.map { ($0.id, $0) })
    }

    private var todaySessions: [StudySession] {
        let cal = Calendar.current
        return sessions.filter { cal.isDateInToday($0.endTime) }
    }

    private var todayTotalSec: Int {
        todaySessions.reduce(0) { $0 + $1.durationSec }
    }

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    // Header
                    HStack {
                        Text("Focus")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text("Today: \(TimeFormat.human(todayTotalSec))")
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.green)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(AppTheme.green.opacity(0.12))
                            .clipShape(Capsule())
                    }
                    .padding(.top, 4)

                    // Exam Countdown Banner (Opens Mini Calendar)
                    examCountdownBanner

                    // Subject Picker Pill
                    subjectPickerMenu

                    // Break Complete Banner
                    if timerVM.mode == .breakTime && timerVM.breakDone {
                        HStack {
                            Text("Break complete — ready to focus!")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color(hex: "#6EE7B7"))
                            Spacer()
                            Button("Resume") {
                                timerVM.endBreakAndResumeStudy()
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color(hex: "#052E16"))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(AppTheme.green)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(AppTheme.green.opacity(0.14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(AppTheme.green.opacity(0.42), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    // Main Timer Card
                    timerCard

                    // Break Buttons
                    HStack(spacing: 10) {
                        breakTriggerButton(title: "Small Break", subtitle: "Quick recharge", badge: "5m", accent: AppTheme.amber) {
                            timerVM.startBreak(minutes: 5, label: "Small Break")
                        }
                        breakTriggerButton(title: "Long Break", subtitle: "Deep reset", badge: "20m", accent: AppTheme.teal) {
                            timerVM.startBreak(minutes: 20, label: "Long Break")
                        }
                    }

                    // Today's Log Header
                    HStack(alignment: .center) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("Today's Log")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Text("\(todaySessions.count) session\(todaySessions.count == 1 ? "" : "s") • \(TimeFormat.human(todayTotalSec))")
                                .font(.system(size: 12, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.textMuted)
                        }
                        Spacer()
                        Button {
                            Haptics.impact(.light)
                            showManualEntrySheet = true
                        } label: {
                            Text("+ Manual Entry")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Color(hex: "#93C5FD"))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(AppTheme.blue.opacity(0.14))
                                .overlay(
                                    Capsule().stroke(AppTheme.blue.opacity(0.32), lineWidth: 1)
                                )
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.top, 4)

                    // Today's Sessions List
                    if todaySessions.isEmpty {
                        VStack(spacing: 4) {
                            Text("No sessions logged today yet.")
                                .font(.system(size: 13))
                                .foregroundStyle(AppTheme.textMuted)
                            Text("Hit Start Focus or tap + Manual Entry.")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.textMuted.opacity(0.8))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 26)
                        .background(AppTheme.card)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(AppTheme.border, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(todaySessions) { session in
                                SessionRowCard(
                                    session: session,
                                    subject: subjectMap[session.subjectId],
                                    showDate: false
                                ) {
                                    Haptics.impact(.light)
                                    editingSession = session
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: $showFinishSheet) {
            if let subj = currentSubject {
                FinishLogSheet(
                    subject: subj,
                    elapsedSec: max(1, Int(timerVM.currentStudyElapsed))
                ) { note in
                    let dur = max(1, Int(timerVM.currentStudyElapsed))
                    let now = Date()
                    let newSess = StudySession(
                        subjectId: subj.id,
                        startTime: now.addingTimeInterval(-TimeInterval(dur)),
                        endTime: now,
                        durationSec: dur,
                        note: note
                    )
                    storage.addSession(newSess)
                    timerVM.resetStopwatch()
                }
            }
        }
        .sheet(isPresented: $showManualEntrySheet) {
            SessionEditorSheet(
                storage: storage,
                defaultSubjectId: currentSubject?.id ?? timerVM.activeSubjectId,
                existingSession: nil
            )
        }
        .sheet(item: $editingSession) { sess in
            SessionEditorSheet(
                storage: storage,
                defaultSubjectId: sess.subjectId,
                existingSession: sess
            )
        }
        .sheet(isPresented: $showAddSubjectSheet) {
            SubjectEditorSheet(storage: storage) { created in
                timerVM.setActiveSubject(created.id)
            }
        }
        .sheet(isPresented: $showCalendarSheet) {
            DeadlinesSheet(
                storage: storage,
                defaultSubjectId: currentSubject?.id ?? timerVM.activeSubjectId
            )
        }
        .onAppear {
            if let first = activeSubjects.first, !activeSubjects.contains(where: { $0.id == timerVM.activeSubjectId }) {
                timerVM.setActiveSubject(first.id)
            }
        }
    }

    // MARK: - Subviews

    private var examCountdownBanner: some View {
        let next = storage.nextUpcomingExamOrDeadline
        let diff = next?.daysUntil ?? -1
        let boxColor: Color = {
            if next == nil { return AppTheme.blue }
            if diff <= 7 { return AppTheme.danger }
            if diff <= 21 { return AppTheme.amber }
            return AppTheme.blue
        }()
        let daysNum: String = {
            guard next != nil else { return "--" }
            return diff == 0 ? "TODAY" : "\(diff)"
        }()
        let daysLbl: String = {
            guard next != nil else { return "DAYS" }
            if diff == 0 { return "EXAM" }
            return diff == 1 ? "DAY" : "DAYS"
        }()
        let subj = next.flatMap { subjectMap[$0.subjectId] }
        let dateStr = next?.parsedDate?.formatted(.dateTime.month(.abbreviated).day()) ?? (next?.date ?? "")

        return Button {
            Haptics.impact(.light)
            showCalendarSheet = true
        } label: {
            HStack(spacing: 11) {
                VStack(spacing: 1) {
                    Text(daysNum)
                        .font(.system(size: 16, weight: .heavy))
                        .monospacedDigit()
                        .foregroundStyle(boxColor)
                    Text(daysLbl)
                        .font(.system(size: 9, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .frame(minWidth: 54)
                .padding(.vertical, 6)
                .padding(.horizontal, 6)
                .background(boxColor.opacity(0.15))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(boxColor.opacity(0.32), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    if let next {
                        Text("\(next.isExam ? "Next Exam" : "Next Deadline"): \(next.title)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .lineLimit(1)

                        HStack(spacing: 5) {
                            if let subj {
                                Circle()
                                    .fill(subj.color)
                                    .frame(width: 7, height: 7)
                                Text(subj.name)
                                    .font(.system(size: 11))
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .lineLimit(1)
                                Text("•")
                                    .font(.system(size: 11))
                                    .foregroundStyle(AppTheme.textMuted)
                            }
                            Text(dateStr)
                                .font(.system(size: 11))
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                    } else {
                        Text("No upcoming exams yet")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Text("Tap to open calendar & add exam dates")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textMuted)
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Image(systemName: "calendar")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Calendar")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(AppTheme.cardElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(AppTheme.border, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
            .background(AppTheme.card)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(next != nil ? boxColor.opacity(0.32) : AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var subjectPickerMenu: some View {
        Menu {
            ForEach(activeSubjects) { subj in
                Button {
                    timerVM.setActiveSubject(subj.id)
                    Haptics.impact(.light)
                } label: {
                    if subj.id == currentSubject?.id {
                        Label(subj.name, systemImage: "checkmark")
                    } else {
                        Text(subj.name)
                    }
                }
            }
            Divider()
            Button {
                showAddSubjectSheet = true
            } label: {
                Label("Add New Subject", systemImage: "plus.circle")
            }
        } label: {
            HStack(spacing: 11) {
                Circle()
                    .fill(currentSubject?.color ?? AppTheme.blue)
                    .frame(width: 11, height: 11)

                VStack(alignment: .leading, spacing: 2) {
                    Text(currentSubject?.name ?? "Select Subject")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)

                    Text((currentSubject?.note.isEmpty == false ? currentSubject?.note : nil) ?? "Tap to switch subject")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(AppTheme.textMuted)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(AppTheme.card)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private var timerCard: some View {
        let isBreak = timerVM.mode == .breakTime
        let isBreakDone = isBreak && timerVM.breakDone
        let isRunning = !isBreak && timerVM.studyRunning
        let elapsed = timerVM.currentStudyElapsed

        let accentColor: Color = {
            if isBreakDone { return AppTheme.green }
            if isBreak { return AppTheme.amber }
            if isRunning { return AppTheme.blue }
            return AppTheme.textMuted
        }()

        let borderColor: Color = {
            if isBreakDone { return AppTheme.green.opacity(0.55) }
            if isBreak { return AppTheme.amber.opacity(0.5) }
            if isRunning { return AppTheme.blue.opacity(0.45) }
            return AppTheme.border
        }()

        let badgeTitle: String = {
            if isBreakDone { return "\(timerVM.breakLabel.uppercased()) COMPLETE" }
            if isBreak { return timerVM.breakLabel.uppercased() }
            if isRunning { return "DEEP WORK ACTIVE" }
            if elapsed >= 1 { return "PAUSED" }
            return "READY TO FOCUS"
        }()

        let subtext: String = {
            if isBreakDone { return "Study stopwatch paused at \(TimeFormat.hms(elapsed))" }
            if isBreak { return "Study paused at \(TimeFormat.hms(elapsed)) • Tap Resume anytime" }
            if isRunning { return "Locked in — stopwatch counting up" }
            if elapsed >= 1 { return "Resume or finish & log this block" }
            return "Counts up freely — log whenever you finish"
        }()

        return VStack(spacing: 0) {
            // Mode Badge
            HStack(spacing: 7) {
                Circle()
                    .fill(accentColor)
                    .frame(width: 7, height: 7)
                Text(badgeTitle)
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(isBreak || isRunning || isBreakDone ? accentColor : AppTheme.textSecondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(accentColor.opacity(isBreak || isRunning || isBreakDone ? 0.14 : 0.08))
            .clipShape(Capsule())
            .padding(.bottom, 14)

            // Main Tabular Display
            Text(isBreak ? TimeFormat.ms(timerVM.currentBreakRemaining) : TimeFormat.hms(elapsed))
                .font(.system(size: 58, weight: .bold, design: .default))
                .monospacedDigit()
                .foregroundStyle(AppTheme.textPrimary)
                .minimumScaleFactor(0.75)
                .lineLimit(1)
                .padding(.bottom, 6)

            Text(subtext)
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textMuted)
                .multilineTextAlignment(.center)
                .padding(.bottom, 20)

            // Controls
            if isBreak {
                HStack(spacing: 10) {
                    Button {
                        timerVM.addTwoMinutesToBreak()
                    } label: {
                        Text("+2 min")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AppTheme.cardElevated)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .frame(width: 96)

                    Button {
                        timerVM.endBreakAndResumeStudy()
                    } label: {
                        Text("End Break & Resume")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Color(hex: "#052E16"))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(AppTheme.green)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            } else {
                HStack(spacing: 10) {
                    Button {
                        timerVM.toggleStartPause()
                    } label: {
                        Text(isRunning ? "Pause" : (elapsed >= 1 ? "Resume" : "Start Focus"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(isRunning ? Color(hex: "#93C5FD") : .white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(isRunning ? Color(hex: "#1E293B") : AppTheme.blue)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(isRunning ? AppTheme.blue.opacity(0.35) : .clear, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    Button {
                        timerVM.pauseStudyInternal()
                        Haptics.impact(.light)
                        showFinishSheet = true
                    } label: {
                        Text("Finish & Log")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Color(hex: "#052E16"))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(elapsed >= 1 ? AppTheme.green : AppTheme.green.opacity(0.32))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(elapsed < 1)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 22)
        .padding(.bottom, 18)
        .background(
            ZStack {
                AppTheme.card
                RadialGradient(
                    colors: [accentColor.opacity(isBreak || isRunning || isBreakDone ? 0.14 : 0.06), .clear],
                    center: .top,
                    startRadius: 10,
                    endRadius: 210
                )
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(borderColor, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func breakTriggerButton(title: String, subtitle: String, badge: String, accent: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.textMuted)
                }
                Spacer(minLength: 4)
                Text(badge)
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(accent.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .background(AppTheme.card)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(AppTheme.border, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
