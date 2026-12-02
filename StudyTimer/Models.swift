import Foundation
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

@Model
final class Subject {
    var id: String
    var name: String
    var colorHex: String
    var note: String
    var archived: Bool
    var sortOrder: Int

    init(
        id: String = UUID().uuidString,
        name: String,
        colorHex: String,
        note: String = "",
        archived: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.note = note
        self.archived = archived
        self.sortOrder = sortOrder
    }

    var color: Color {
        Color(hex: colorHex)
    }
}

@Model
final class StudySession {
    var id: String
    var subjectId: String
    var startTime: Date
    var endTime: Date
    var durationSec: Int
    var note: String

    init(
        id: String = UUID().uuidString,
        subjectId: String,
        startTime: Date,
        endTime: Date,
        durationSec: Int,
        note: String = ""
    ) {
        self.id = id
        self.subjectId = subjectId
        self.startTime = startTime
        self.endTime = endTime
        self.durationSec = max(1, durationSec)
        self.note = note
    }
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

    static func seedIfNeeded(context: ModelContext) {
        let descriptor = FetchDescriptor<Subject>()
        let existingCount = (try? context.fetchCount(descriptor)) ?? 0
        guard existingCount == 0 else { return }

        for (index, item) in all.enumerated() {
            context.insert(
                Subject(
                    id: item.id,
                    name: item.name,
                    colorHex: item.colorHex,
                    note: item.note,
                    archived: false,
                    sortOrder: index
                )
            )
        }
        try? context.save()
    }
}

// MARK: - JSON Backup & Restore (Compatible with Web Prototype & Native App)

struct BackupSubjectDTO: Codable {
    let id: String
    let name: String
    let color: String
    let note: String
    let archived: Bool
    let sortOrder: Int?
}

struct BackupSessionDTO: Codable {
    let id: String
    let subjectId: String
    let startTime: Double
    let endTime: Double
    let durationSec: Int
    let note: String
}

struct StudyBackupPayload: Codable {
    let exportedAt: String
    let subjects: [BackupSubjectDTO]
    let sessions: [BackupSessionDTO]
}

struct StudyBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(subjects: [Subject], sessions: [StudySession]) {
        let formatter = ISO8601DateFormatter()
        let payload = StudyBackupPayload(
            exportedAt: formatter.string(from: Date()),
            subjects: subjects.enumerated().map { idx, s in
                BackupSubjectDTO(
                    id: s.id,
                    name: s.name,
                    color: s.colorHex,
                    note: s.note,
                    archived: s.archived,
                    sortOrder: idx
                )
            },
            sessions: sessions.map { sess in
                BackupSessionDTO(
                    id: sess.id,
                    subjectId: sess.subjectId,
                    startTime: sess.startTime.timeIntervalSince1970 * 1000.0,
                    endTime: sess.endTime.timeIntervalSince1970 * 1000.0,
                    durationSec: sess.durationSec,
                    note: sess.note
                )
            }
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
