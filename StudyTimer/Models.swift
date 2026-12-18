import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct StudyTopic: Identifiable, Codable, Equatable {
    var id: String
    var title: String
    var week: String
    var note: String
    var completed: Bool
    var updatedAt: Double

    init(
        id: String = "tp_\(Int(Date().timeIntervalSince1970 * 1000))_\(UUID().uuidString.prefix(4))",
        title: String,
        week: String = "",
        note: String = "",
        completed: Bool = false,
        updatedAt: Double = Date().timeIntervalSince1970 * 1000.0
    ) {
        self.id = id
        self.title = title
        self.week = week
        self.note = note
        self.completed = completed
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, title, week, note, completed, updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        week = try c.decodeIfPresent(String.self, forKey: .week) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        completed = try c.decodeIfPresent(Bool.self, forKey: .completed) ?? false
        updatedAt = try c.decodeIfPresent(Double.self, forKey: .updatedAt) ?? 0
    }
}

struct DeadlineEvent: Identifiable, Codable, Equatable {
    var id: String
    var title: String
    var subjectId: String
    var date: String // YYYY-MM-DD (timezone-safe)
    var kind: String // "exam" | "deadline"
    var note: String
    var updatedAt: Double

    init(
        id: String = "dl_\(Int(Date().timeIntervalSince1970 * 1000))_\(UUID().uuidString.prefix(4))",
        title: String,
        subjectId: String = "",
        date: String,
        kind: String = "exam",
        note: String = "",
        updatedAt: Double = Date().timeIntervalSince1970 * 1000.0
    ) {
        self.id = id
        self.title = title
        self.subjectId = subjectId
        self.date = date
        self.kind = kind
        self.note = note
        self.updatedAt = updatedAt
    }

    var isExam: Bool { kind == "exam" }

    var parsedDate: Date? {
        let parts = date.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var comps = DateComponents()
        comps.year = parts[0]
        comps.month = parts[1]
        comps.day = parts[2]
        return Calendar.current.date(from: comps)
    }

    var daysUntil: Int? {
        guard let target = parsedDate else { return nil }
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let targetStart = cal.startOfDay(for: target)
        return cal.dateComponents([.day], from: today, to: targetStart).day
    }

    enum CodingKeys: String, CodingKey {
        case id, title, subjectId, date, kind, note, updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        subjectId = try c.decodeIfPresent(String.self, forKey: .subjectId) ?? ""
        date = try c.decode(String.self, forKey: .date)
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "exam"
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        updatedAt = try c.decodeIfPresent(Double.self, forKey: .updatedAt) ?? 0
    }
}

struct Subject: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var colorHex: String
    var note: String
    var archived: Bool
    var sortOrder: Int
    var updatedAt: Double
    var topics: [StudyTopic]

    init(
        id: String = UUID().uuidString,
        name: String,
        colorHex: String,
        note: String = "",
        archived: Bool = false,
        sortOrder: Int = 0,
        updatedAt: Double = Date().timeIntervalSince1970 * 1000.0,
        topics: [StudyTopic] = []
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.note = note
        self.archived = archived
        self.sortOrder = sortOrder
        self.updatedAt = updatedAt
        self.topics = topics
    }

    var color: Color {
        Color(hex: colorHex)
    }

    enum CodingKeys: String, CodingKey {
        case id, name, colorHex, color, note, archived, sortOrder, updatedAt, topics
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex)
            ?? c.decodeIfPresent(String.self, forKey: .color)
            ?? "#3B82F6"
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        archived = try c.decodeIfPresent(Bool.self, forKey: .archived) ?? false
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
        updatedAt = try c.decodeIfPresent(Double.self, forKey: .updatedAt) ?? 0
        topics = try c.decodeIfPresent([StudyTopic].self, forKey: .topics) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(colorHex, forKey: .color)
        try c.encode(note, forKey: .note)
        try c.encode(archived, forKey: .archived)
        try c.encode(sortOrder, forKey: .sortOrder)
        try c.encode(updatedAt, forKey: .updatedAt)
        try c.encode(topics, forKey: .topics)
    }
}

struct StudySession: Identifiable, Codable, Equatable {
    var id: String
    var subjectId: String
    var startTime: Date
    var endTime: Date
    var durationSec: Int
    var note: String
    var updatedAt: Double

    init(
        id: String = UUID().uuidString,
        subjectId: String,
        startTime: Date,
        endTime: Date,
        durationSec: Int,
        note: String = "",
        updatedAt: Double = Date().timeIntervalSince1970 * 1000.0
    ) {
        self.id = id
        self.subjectId = subjectId
        self.startTime = startTime
        self.endTime = endTime
        self.durationSec = max(1, durationSec)
        self.note = note
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, subjectId, startTime, endTime, durationSec, note, updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        subjectId = try c.decode(String.self, forKey: .subjectId)
        let startMs = try c.decode(Double.self, forKey: .startTime)
        let endMs = try c.decode(Double.self, forKey: .endTime)
        startTime = Date(timeIntervalSince1970: startMs / 1000.0)
        endTime = Date(timeIntervalSince1970: endMs / 1000.0)
        durationSec = max(1, try c.decode(Int.self, forKey: .durationSec))
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        updatedAt = try c.decodeIfPresent(Double.self, forKey: .updatedAt) ?? endMs
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(subjectId, forKey: .subjectId)
        try c.encode(startTime.timeIntervalSince1970 * 1000.0, forKey: .startTime)
        try c.encode(endTime.timeIntervalSince1970 * 1000.0, forKey: .endTime)
        try c.encode(durationSec, forKey: .durationSec)
        try c.encode(note, forKey: .note)
        try c.encode(updatedAt, forKey: .updatedAt)
    }
}

struct TimerSnapshot: Codable, Equatable {
    var mode: String = "study"
    var studyRunning: Bool = false
    var studyElapsed: TimeInterval = 0
    var studyLastStart: Double? = nil
    var breakLabel: String = ""
    var breakEndAt: Double? = nil
    var breakDone: Bool = false
    var activeSubjectId: String = DefaultSubjects.all.first?.id ?? "mat-synth"
}

enum DefaultSubjects {
    struct Seed {
        let id: String
        let name: String
        let colorHex: String
        let note: String
    }

    static let all: [Seed] = [
        Seed(id: "mat-synth", name: "Material Synthesis", colorHex: "#3B82F6", note: "Lab protocols & crystal growth notes"),
        Seed(id: "comp-lab", name: "Computational Thinking Lab", colorHex: "#A855F7", note: "Weekly algorithms & Python assignments"),
        Seed(id: "wind-eng", name: "Wind Energy", colorHex: "#06B6D4", note: "Blade aerodynamics & BEM theory"),
        Seed(id: "fluid-img", name: "Imaging in Fluid Dynamics", colorHex: "#10B981", note: "PIV processing & optical diagnostics"),
        Seed(id: "german-a2", name: "German A2", colorHex: "#F59E0B", note: "Daily vocab & grammar drills"),
        Seed(id: "side-proj", name: "Side Projects", colorHex: "#EC4899", note: "SwiftUI app & personal tooling")
    ]

    static func makeDefaultList() -> [Subject] {
        all.enumerated().map { idx, item in
            Subject(
                id: item.id,
                name: item.name,
                colorHex: item.colorHex,
                note: item.note,
                archived: false,
                sortOrder: idx,
                updatedAt: 0,
                topics: []
            )
        }
    }
}

// MARK: - JSON Database & Backup Schema (Compatible with Web Prototype & Native App)

struct StudyBackupPayload: Codable {
    let exportedAt: String?
    let subjects: [Subject]
    let sessions: [StudySession]
    let deletedSessionIds: [String]?
    let deadlines: [DeadlineEvent]?
    let deletedDeadlineIds: [String]?
    let timer: TimerSnapshot?
}

struct StudyBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(
        subjects: [Subject],
        sessions: [StudySession],
        deletedSessionIds: [String] = [],
        deadlines: [DeadlineEvent] = [],
        deletedDeadlineIds: [String] = [],
        timer: TimerSnapshot? = nil
    ) {
        let formatter = ISO8601DateFormatter()
        let payload = StudyBackupPayload(
            exportedAt: formatter.string(from: Date()),
            subjects: subjects.enumerated().map { idx, s in
                var copy = s
                copy.sortOrder = idx
                return copy
            },
            sessions: sessions,
            deletedSessionIds: deletedSessionIds,
            deadlines: deadlines,
            deletedDeadlineIds: deletedDeadlineIds,
            timer: timer
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.data = (try? encoder.encode(payload)) ?? Data()
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
