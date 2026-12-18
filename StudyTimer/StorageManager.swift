import Foundation
import Observation

@Observable
final class StorageManager {
    static let fileName = "study_timer_data.json"

    var subjects: [Subject] = []
    var sessions: [StudySession] = []
    var deletedSessionIds: [String] = []
    var timerState: TimerSnapshot = TimerSnapshot()

    let fileURL: URL
    var onDataChanged: (() -> Void)?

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
            deletedSessionIds = []
            timerState = TimerSnapshot()
            persist(notifySync: false)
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
            deletedSessionIds = payload.deletedSessionIds ?? []
            timerState = payload.timer ?? TimerSnapshot()
        } catch {
            subjects = DefaultSubjects.makeDefaultList()
            sessions = []
            deletedSessionIds = []
            timerState = TimerSnapshot()
        }
    }

    func persist(notifySync: Bool = false) {
        let formatter = ISO8601DateFormatter()
        let payload = StudyBackupPayload(
            exportedAt: formatter.string(from: Date()),
            subjects: subjects.enumerated().map { idx, s in
                var copy = s
                copy.sortOrder = idx
                return copy
            },
            sessions: sessions.sorted { $0.endTime > $1.endTime },
            deletedSessionIds: Array(deletedSessionIds.suffix(500)),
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

        if notifySync {
            onDataChanged?()
        }
    }

    // MARK: - Session Mutations

    func addSession(_ session: StudySession) {
        var copy = session
        copy.updatedAt = Date().timeIntervalSince1970 * 1000.0
        sessions.insert(copy, at: 0)
        sessions.sort { $0.endTime > $1.endTime }
        persist(notifySync: true)
    }

    func updateSession(_ session: StudySession) {
        if let idx = sessions.firstIndex(where: { $0.id == session.id }) {
            var copy = session
            copy.updatedAt = Date().timeIntervalSince1970 * 1000.0
            sessions[idx] = copy
            sessions.sort { $0.endTime > $1.endTime }
            persist(notifySync: true)
        }
    }

    func deleteSession(id: String) {
        sessions.removeAll { $0.id == id }
        if !deletedSessionIds.contains(id) {
            deletedSessionIds.append(id)
            if deletedSessionIds.count > 500 {
                deletedSessionIds = Array(deletedSessionIds.suffix(500))
            }
        }
        persist(notifySync: true)
    }

    // MARK: - Subject Mutations

    func addSubject(_ subject: Subject) {
        var copy = subject
        copy.sortOrder = subjects.count
        copy.updatedAt = Date().timeIntervalSince1970 * 1000.0
        subjects.append(copy)
        persist(notifySync: true)
    }

    func updateSubject(_ subject: Subject) {
        if let idx = subjects.firstIndex(where: { $0.id == subject.id }) {
            var copy = subject
            copy.updatedAt = Date().timeIntervalSince1970 * 1000.0
            subjects[idx] = copy
            persist(notifySync: true)
        }
    }

    func updateSubjectNote(id: String, note: String) {
        if let idx = subjects.firstIndex(where: { $0.id == id }) {
            subjects[idx].note = note
            subjects[idx].updatedAt = Date().timeIntervalSince1970 * 1000.0
            persist(notifySync: true)
        }
    }

    func toggleArchiveSubject(id: String) {
        if let idx = subjects.firstIndex(where: { $0.id == id }) {
            subjects[idx].archived.toggle()
            subjects[idx].updatedAt = Date().timeIntervalSince1970 * 1000.0
            persist(notifySync: true)
        }
    }

    // MARK: - Timer State Persistence

    func saveTimerState(_ snapshot: TimerSnapshot) {
        timerState = snapshot
        persist(notifySync: false)
    }

    // MARK: - Cloud Sync Helpers

    func makeSyncPayloadData() -> Data {
        let formatter = ISO8601DateFormatter()
        let payload = StudyBackupPayload(
            exportedAt: formatter.string(from: Date()),
            subjects: subjects.enumerated().map { idx, s in
                var copy = s
                copy.sortOrder = idx
                return copy
            },
            sessions: sessions.sorted { $0.endTime > $1.endTime },
            deletedSessionIds: Array(deletedSessionIds.suffix(500)),
            timer: nil
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? encoder.encode(payload)) ?? Data()
    }

    func mergeRemotePayload(_ remote: StudyBackupPayload) {
        let deletedSet = Set(deletedSessionIds).union(remote.deletedSessionIds ?? [])

        // Merge subjects by id (newest updatedAt wins)
        var subjMap: [String: Subject] = [:]
        for s in subjects { subjMap[s.id] = s }
        for rs in remote.subjects {
            if let local = subjMap[rs.id] {
                if rs.updatedAt >= local.updatedAt {
                    subjMap[rs.id] = rs
                }
            } else {
                subjMap[rs.id] = rs
            }
        }
        let mergedSubjects = subjMap.values.sorted { $0.sortOrder < $1.sortOrder }

        // Merge sessions by id, respecting deletions
        var sessMap: [String: StudySession] = [:]
        for s in sessions where !deletedSet.contains(s.id) {
            sessMap[s.id] = s
        }
        for rs in remote.sessions where !deletedSet.contains(rs.id) {
            if let local = sessMap[rs.id] {
                if rs.updatedAt >= local.updatedAt {
                    sessMap[rs.id] = rs
                }
            } else {
                sessMap[rs.id] = rs
            }
        }
        let mergedSessions = sessMap.values.sorted { $0.endTime > $1.endTime }

        subjects = mergedSubjects.isEmpty ? DefaultSubjects.makeDefaultList() : mergedSubjects
        sessions = mergedSessions
        deletedSessionIds = Array(deletedSet.prefix(500))
        if !subjects.contains(where: { $0.id == timerState.activeSubjectId && !$0.archived }),
           let first = subjects.first(where: { !$0.archived }) ?? subjects.first {
            timerState.activeSubjectId = first.id
        }
        persist(notifySync: false)
    }

    // MARK: - Export / Import / Reset

    func makeBackupDocument() -> StudyBackupDocument {
        StudyBackupDocument(
            subjects: subjects,
            sessions: sessions,
            deletedSessionIds: deletedSessionIds,
            timer: timerState
        )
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
        deletedSessionIds = payload.deletedSessionIds ?? []
        if let importedTimer = payload.timer {
            timerState = importedTimer
        } else if let firstActive = subjects.first(where: { !$0.archived }) ?? subjects.first {
            timerState.activeSubjectId = firstActive.id
        }

        persist(notifySync: true)
        return (subjects.count, sessions.count)
    }

    func resetAllData() {
        let oldIds = sessions.map { $0.id }
        subjects = DefaultSubjects.makeDefaultList()
        sessions = []
        deletedSessionIds = Array(Set(deletedSessionIds + oldIds).prefix(500))
        timerState = TimerSnapshot()
        persist(notifySync: true)
    }
}
