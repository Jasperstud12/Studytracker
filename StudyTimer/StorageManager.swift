import Foundation
import Observation

@Observable
final class StorageManager {
    static let fileName = "study_timer_data.json"

    var subjects: [Subject] = []
    var sessions: [StudySession] = []
    var timerState: TimerSnapshot = TimerSnapshot()

    let fileURL: URL

    init() {
        let docsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.fileURL = docsURL.appendingPathComponent(Self.fileName)
        loadFromDisk()
    }

    // MARK: - Disk Persistence (Atomic JSON in Documents/)

    func loadFromDisk() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            subjects = DefaultSubjects.makeDefaultList()
            sessions = []
            timerState = TimerSnapshot()
            persist()
            return
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let payload = try JSONDecoder().decode(StudyBackupPayload.self, from: data)
            if payload.subjects.isEmpty {
                subjects = DefaultSubjects.makeDefaultList()
            } else {
                subjects = payload.subjects.enumerated().map { idx, s in
                    var copy = s
                    if copy.sortOrder == 0 && idx > 0 { copy.sortOrder = idx }
                    return copy
                }.sorted { $0.sortOrder < $1.sortOrder }
            }
            sessions = payload.sessions.sorted { $0.endTime > $1.endTime }
            timerState = payload.timer ?? TimerSnapshot()
        } catch {
            // Fall back safely to defaults without deleting an unreadable file
            subjects = DefaultSubjects.makeDefaultList()
            sessions = []
            timerState = TimerSnapshot()
        }
    }

    func persist() {
        let formatter = ISO8601DateFormatter()
        let payload = StudyBackupPayload(
            exportedAt: formatter.string(from: Date()),
            subjects: subjects.enumerated().map { idx, s in
                var copy = s
                copy.sortOrder = idx
                return copy
            },
            sessions: sessions.sorted { $0.endTime > $1.endTime },
            timer: timerState
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        do {
            let data = try encoder.encode(payload)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            // Silently ignore transient I/O errors in release builds
        }
    }

    // MARK: - Session Mutations

    func addSession(_ session: StudySession) {
        sessions.insert(session, at: 0)
        sessions.sort { $0.endTime > $1.endTime }
        persist()
    }

    func updateSession(_ session: StudySession) {
        if let idx = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[idx] = session
            sessions.sort { $0.endTime > $1.endTime }
            persist()
        }
    }

    func deleteSession(id: String) {
        sessions.removeAll { $0.id == id }
        persist()
    }

    // MARK: - Subject Mutations

    func addSubject(_ subject: Subject) {
        var copy = subject
        copy.sortOrder = subjects.count
        subjects.append(copy)
        persist()
    }

    func updateSubject(_ subject: Subject) {
        if let idx = subjects.firstIndex(where: { $0.id == subject.id }) {
            subjects[idx] = subject
            persist()
        }
    }

    func updateSubjectNote(id: String, note: String) {
        if let idx = subjects.firstIndex(where: { $0.id == id }) {
            subjects[idx].note = note
            persist()
        }
    }

    func toggleArchiveSubject(id: String) {
        if let idx = subjects.firstIndex(where: { $0.id == id }) {
            subjects[idx].archived.toggle()
            persist()
        }
    }

    // MARK: - Timer State Persistence

    func saveTimerState(_ snapshot: TimerSnapshot) {
        timerState = snapshot
        persist()
    }

    // MARK: - Export / Import / Reset

    func makeBackupDocument() -> StudyBackupDocument {
        StudyBackupDocument(subjects: subjects, sessions: sessions, timer: timerState)
    }

    @discardableResult
    func importBackup(from data: Data) throws -> (subjectCount: Int, sessionCount: Int) {
        let payload = try JSONDecoder().decode(StudyBackupPayload.self, from: data)
        guard !payload.subjects.isEmpty else {
            throw NSError(
                domain: "StudyTimerBackup",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Backup file contains no subjects."]
            )
        }

        subjects = payload.subjects.enumerated().map { idx, s in
            var copy = s
            copy.sortOrder = idx
            return copy
        }
        sessions = payload.sessions.sorted { $0.endTime > $1.endTime }
        if let importedTimer = payload.timer {
            timerState = importedTimer
        } else if let firstActive = subjects.first(where: { !$0.archived }) ?? subjects.first {
            timerState.activeSubjectId = firstActive.id
        }

        persist()
        return (subjects.count, sessions.count)
    }

    func resetAllData() {
        subjects = DefaultSubjects.makeDefaultList()
        sessions = []
        timerState = TimerSnapshot()
        persist()
    }
}
