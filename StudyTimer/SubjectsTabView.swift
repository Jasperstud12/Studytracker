import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SubjectsTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Subject.sortOrder, order: .forward) private var subjects: [Subject]
    @Query(sort: \StudySession.endTime, order: .reverse) private var sessions: [StudySession]

    @Bindable var timerVM: TimerViewModel

    @State private var showAddSubjectSheet = false
    @State private var editingSubject: Subject? = nil

    @State private var isExporting = false
    @State private var isImporting = false
    @State private var exportDocument = StudyBackupDocument()
    @State private var showResetConfirm = false
    @State private var statusBanner: String? = nil

    private var activeSubjects: [Subject] {
        subjects.filter { !$0.archived }
    }

    private var archivedSubjects: [Subject] {
        subjects.filter { $0.archived }
    }

    private var totalsBySubject: [String: Int] {
        var map: [String: Int] = [:]
        for s in sessions {
            map[s.subjectId, default: 0] += s.durationSec
        }
        return map
    }

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    // Header
                    HStack {
                        Text("Subjects")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Button {
                            Haptics.impact(.light)
                            showAddSubjectSheet = true
                        } label: {
                            Text("+ New")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .background(AppTheme.blue)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                    .padding(.top, 4)

                    if let banner = statusBanner {
                        Text(banner)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(hex: "#6EE7B7"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(AppTheme.green.opacity(0.14))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(AppTheme.green.opacity(0.35), lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    // Active Subjects
                    ForEach(activeSubjects) { subject in
                        SubjectRowCard(
                            subject: subject,
                            totalSeconds: totalsBySubject[subject.id] ?? 0,
                            canArchive: activeSubjects.count > 1,
                            onEdit: {
                                editingSubject = subject
                            },
                            onToggleArchive: {
                                subject.archived.toggle()
                                try? modelContext.save()
                                Haptics.impact(.light)
                            }
                        )
                    }

                    // Archived Subjects
                    if !archivedSubjects.isEmpty {
                        Text("ARCHIVED")
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textMuted)
                            .padding(.top, 8)
                            .padding(.horizontal, 4)

                        ForEach(archivedSubjects) { subject in
                            SubjectRowCard(
                                subject: subject,
                                totalSeconds: totalsBySubject[subject.id] ?? 0,
                                canArchive: true,
                                onEdit: {
                                    editingSubject = subject
                                },
                                onToggleArchive: {
                                    subject.archived.toggle()
                                    try? modelContext.save()
                                    Haptics.impact(.light)
                                }
                            )
                        }
                    }

                    // Backup & Data Card
                    VStack(alignment: .leading, spacing: 10) {
                        Text("DATA & JSON BACKUP")
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textMuted)

                        HStack(spacing: 10) {
                            Button {
                                exportDocument = StudyBackupDocument(subjects: subjects, sessions: sessions)
                                isExporting = true
                            } label: {
                                Label("Export JSON", systemImage: "square.and.arrow.up")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(AppTheme.cardElevated)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(AppTheme.border, lineWidth: 1)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }

                            Button {
                                isImporting = true
                            } label: {
                                Label("Import JSON", systemImage: "square.and.arrow.down")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(AppTheme.cardElevated)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(AppTheme.border, lineWidth: 1)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }

                        Button {
                            showResetConfirm = true
                        } label: {
                            Text("Reset All Data")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color(hex: "#F87171"))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(AppTheme.danger.opacity(0.12))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(AppTheme.danger.opacity(0.28), lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .padding(16)
                    .background(AppTheme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(AppTheme.border, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.top, 8)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: $showAddSubjectSheet) {
            SubjectEditorSheet(nextSortOrder: subjects.count) { created in
                timerVM.setActiveSubject(created.id)
            }
        }
        .sheet(item: $editingSubject) { subj in
            SubjectEditorSheet(existingSubject: subj, nextSortOrder: subj.sortOrder)
        }
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentType: .json,
            defaultFilename: "study-timer-backup-\(TimeFormat.dayKey(Date()))"
        ) { result in
            switch result {
            case .success:
                Haptics.notify(.success)
                flashStatus("Backup exported successfully.")
            case .failure(let err):
                flashStatus("Export failed: \(err.localizedDescription)")
            }
        }
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .confirmationDialog(
            "Reset all study sessions and restore default subjects?",
            isPresented: $showResetConfirm,
            titleVisibility: .visible
        ) {
            Button("Reset All Data", role: .destructive) {
                resetAllData()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }

            let data = try Data(contentsOf: url)
            let payload = try JSONDecoder().decode(StudyBackupPayload.self, from: data)
            guard !payload.subjects.isEmpty else {
                flashStatus("Backup file has no subjects.")
                return
            }

            // Replace existing SwiftData records
            for existingSession in sessions {
                modelContext.delete(existingSession)
            }
            for existingSubject in subjects {
                modelContext.delete(existingSubject)
            }

            for (idx, dto) in payload.subjects.enumerated() {
                modelContext.insert(
                    Subject(
                        id: dto.id,
                        name: dto.name,
                        colorHex: dto.color,
                        note: dto.note,
                        archived: dto.archived,
                        sortOrder: dto.sortOrder ?? idx
                    )
                )
            }

            for dto in payload.sessions {
                modelContext.insert(
                    StudySession(
                        id: dto.id,
                        subjectId: dto.subjectId,
                        startTime: Date(timeIntervalSince1970: dto.startTime / 1000.0),
                        endTime: Date(timeIntervalSince1970: dto.endTime / 1000.0),
                        durationSec: dto.durationSec,
                        note: dto.note
                    )
                )
            }

            try modelContext.save()
            if let firstActive = payload.subjects.first(where: { !$0.archived }) ?? payload.subjects.first {
                timerVM.setActiveSubject(firstActive.id)
            }
            Haptics.notify(.success)
            flashStatus("Imported \(payload.subjects.count) subjects & \(payload.sessions.count) sessions.")
        } catch {
            Haptics.notify(.error)
            flashStatus("Import failed: \(error.localizedDescription)")
        }
    }

    private func resetAllData() {
        for s in sessions { modelContext.delete(s) }
        for subj in subjects { modelContext.delete(subj) }
        try? modelContext.save()
        DefaultSubjects.seedIfNeeded(context: modelContext)
        timerVM.resetStopwatch()
        timerVM.setActiveSubject(DefaultSubjects.all.first?.id ?? "mat-synth")
        Haptics.notify(.warning)
        flashStatus("All data reset to a clean slate.")
    }

    private func flashStatus(_ message: String) {
        statusBanner = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
            if statusBanner == message {
                statusBanner = nil
            }
        }
    }
}

private struct SubjectRowCard: View {
    @Environment(\.modelContext) private var modelContext
    @Bindable var subject: Subject
    let totalSeconds: Int
    let canArchive: Bool
    let onEdit: () -> Void
    let onToggleArchive: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Circle()
                    .fill(subject.color)
                    .frame(width: 12, height: 12)
                Text(subject.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Spacer()
                Text(TimeFormat.hoursDecimal(totalSeconds))
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.textPrimary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(AppTheme.cardElevated)
                    .overlay(Capsule().stroke(AppTheme.border, lineWidth: 1))
                    .clipShape(Capsule())
            }

            TextField("Add a pinned study note or goal...", text: $subject.note)
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color(hex: "#0D1018"))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(AppTheme.border, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .onSubmit {
                    try? modelContext.save()
                }

            HStack(spacing: 12) {
                Spacer()
                Button("Edit", action: onEdit)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                Button(subject.archived ? "Restore" : "Archive", action: onToggleArchive)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(subject.archived ? AppTheme.green : AppTheme.textMuted)
                    .disabled(!subject.archived && !canArchive)
                    .opacity((!subject.archived && !canArchive) ? 0.35 : 1.0)
            }
        }
        .padding(14)
        .background(AppTheme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
