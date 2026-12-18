import SwiftUI
import UniformTypeIdentifiers

struct SubjectsTabView: View {
    @Bindable var storage: StorageManager
    @Bindable var timerVM: TimerViewModel
    @Bindable var syncManager: SyncManager

    @State private var showAddSubjectSheet = false
    @State private var editingSubject: Subject? = nil
    @State private var topicsSubject: Subject? = nil
    @State private var tokenInput: String = ""

    @State private var isExporting = false
    @State private var isImporting = false
    @State private var exportDocument = StudyBackupDocument()
    @State private var showResetConfirm = false
    @State private var statusBanner: String? = nil

    private var subjects: [Subject] { storage.subjects }
    private var sessions: [StudySession] { storage.sessions }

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
                            onSaveNote: { newNote in
                                storage.updateSubjectNote(id: subject.id, note: newNote)
                            },
                            onOpenTopics: {
                                Haptics.impact(.light)
                                topicsSubject = subject
                            },
                            onEdit: {
                                editingSubject = subject
                            },
                            onToggleArchive: {
                                storage.toggleArchiveSubject(id: subject.id)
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
                                onSaveNote: { newNote in
                                    storage.updateSubjectNote(id: subject.id, note: newNote)
                                },
                                onOpenTopics: {
                                    Haptics.impact(.light)
                                    topicsSubject = subject
                                },
                                onEdit: {
                                    editingSubject = subject
                                },
                                onToggleArchive: {
                                    storage.toggleArchiveSubject(id: subject.id)
                                    Haptics.impact(.light)
                                }
                            )
                        }
                    }

                    // Cloud Sync Card (Private GitHub Gist)
                    cloudSyncCard

                    // Backup & Data Card
                    VStack(alignment: .leading, spacing: 10) {
                        Text("DATA & JSON BACKUP")
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(0.8)
                            .foregroundStyle(AppTheme.textMuted)

                        Text("Live data auto-saved to Files → StudyTimer → \(StorageManager.fileName)")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textMuted)

                        HStack(spacing: 10) {
                            Button {
                                exportDocument = storage.makeBackupDocument()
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
            SubjectEditorSheet(storage: storage) { created in
                timerVM.setActiveSubject(created.id)
            }
        }
        .sheet(item: $editingSubject) { subj in
            SubjectEditorSheet(storage: storage, existingSubject: subj)
        }
        .sheet(item: $topicsSubject) { subj in
            TopicsSheet(storage: storage, subjectId: subj.id)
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
        .onAppear {
            if tokenInput.isEmpty && !syncManager.token.isEmpty {
                tokenInput = syncManager.token
            }
        }
    }

    private var syncStatusColor: Color {
        switch syncManager.status {
        case .synced: return AppTheme.green
        case .syncing: return AppTheme.blue
        case .error: return AppTheme.danger
        default: return AppTheme.textMuted
        }
    }

    private var cloudSyncCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("CLOUD SYNC (GITHUB GIST)")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(AppTheme.textMuted)
                Spacer()
                Text(syncManager.status.label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(syncStatusColor)
            }

            Text("Auto-syncs sessions & subjects with your PC browser using a private GitHub Gist. Paste a GitHub token with gist permission once.")
                .font(.system(size: 11))
                .foregroundStyle(AppTheme.textSecondary)

            SecureField("ghp_... or github_pat_...", text: $tokenInput)
                .font(.system(size: 13))
                .foregroundStyle(AppTheme.textPrimary)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color(hex: "#0D1018"))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(AppTheme.border, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            if syncManager.isConnected && !syncManager.gistId.isEmpty {
                Text("Private Gist ID: \(syncManager.gistId)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(AppTheme.textMuted)
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                Button {
                    Task {
                        await syncManager.connect(token: tokenInput)
                        Haptics.notify(.success)
                        flashStatus(syncManager.status.label)
                    }
                } label: {
                    Text(syncManager.isConnected ? "Update Token" : "Connect & Sync")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(tokenInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? AppTheme.blue.opacity(0.35) : AppTheme.blue)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .disabled(tokenInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if syncManager.isConnected {
                    Button {
                        Task {
                            await syncManager.syncNow(pushAfterMerge: true)
                            Haptics.impact(.light)
                            flashStatus(syncManager.status.label)
                        }
                    } label: {
                        Text("Sync Now")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(AppTheme.cardElevated)
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                }
            }

            if syncManager.isConnected {
                Button {
                    syncManager.disconnect()
                    tokenInput = ""
                    Haptics.impact(.light)
                    flashStatus("Cloud sync disconnected.")
                } label: {
                    Text("Disconnect Cloud Sync")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(hex: "#F87171"))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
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

    private func handleImport(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }

            let data = try Data(contentsOf: url)
            let counts = try storage.importBackup(from: data)
            timerVM.syncFromStorage()
            Haptics.notify(.success)
            flashStatus("Imported \(counts.subjectCount) subjects & \(counts.sessionCount) sessions.")
        } catch {
            Haptics.notify(.error)
            flashStatus("Import failed: \(error.localizedDescription)")
        }
    }

    private func resetAllData() {
        storage.resetAllData()
        timerVM.syncFromStorage()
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
    let subject: Subject
    let totalSeconds: Int
    let canArchive: Bool
    let onSaveNote: (String) -> Void
    let onOpenTopics: () -> Void
    let onEdit: () -> Void
    let onToggleArchive: () -> Void

    @State private var noteText: String = ""

    private var topicsDone: Int {
        subject.topics.filter { $0.completed }.count
    }

    private var topicsRatio: Double {
        guard !subject.topics.isEmpty else { return 0 }
        return Double(topicsDone) / Double(subject.topics.count)
    }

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

            TextField("Add a pinned study note or goal...", text: $noteText)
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
                .onAppear {
                    noteText = subject.note
                }
                .onChange(of: subject.note) { _, newValue in
                    if noteText != newValue {
                        noteText = newValue
                    }
                }
                .onSubmit {
                    onSaveNote(noteText.trimmingCharacters(in: .whitespacesAndNewlines))
                }

            Button(action: onOpenTopics) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("Topics Checklist")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Text(subject.topics.isEmpty ? "Add topics" : "\(topicsDone)/\(subject.topics.count) (\(Int((topicsRatio * 100).rounded()))%)")
                                .font(.system(size: 11, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(!subject.topics.isEmpty && topicsDone == subject.topics.count ? AppTheme.green : AppTheme.textSecondary)
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color(hex: "#1A1F2E"))
                                Capsule()
                                    .fill(subject.color)
                                    .frame(width: geo.size.width * CGFloat(topicsRatio))
                            }
                        }
                        .frame(height: 5)
                    }

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AppTheme.textMuted)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color(hex: "#0D1018"))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(AppTheme.border, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)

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
