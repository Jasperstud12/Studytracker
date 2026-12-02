import Foundation
import Observation
import Combine

@Observable
final class TimerViewModel {
    enum Mode: String {
        case study
        case breakTime
    }

    var mode: Mode = .study
    var studyRunning: Bool = false
    var studyElapsed: TimeInterval = 0
    var studyLastStart: Date? = nil

    var breakLabel: String = ""
    var breakEndAt: Date? = nil
    var breakDone: Bool = false

    var activeSubjectId: String = DefaultSubjects.all.first?.id ?? "mat-synth"
    var now: Date = Date()

    private var timerCancellable: AnyCancellable?
    private let defaults = UserDefaults.standard

    private enum Keys {
        static let mode = "st_mode"
        static let studyRunning = "st_studyRunning"
        static let studyElapsed = "st_studyElapsed"
        static let studyLastStart = "st_studyLastStart"
        static let breakLabel = "st_breakLabel"
        static let breakEndAt = "st_breakEndAt"
        static let breakDone = "st_breakDone"
        static let activeSubjectId = "st_activeSubjectId"
    }

    init() {
        restore()
        startTicker()
    }

    var currentStudyElapsed: TimeInterval {
        if studyRunning, let start = studyLastStart {
            return studyElapsed + max(0, now.timeIntervalSince(start))
        }
        return studyElapsed
    }

    var currentBreakRemaining: TimeInterval {
        guard mode == .breakTime, !breakDone, let endAt = breakEndAt else {
            return 0
        }
        return max(0, endAt.timeIntervalSince(now))
    }

    func toggleStartPause() {
        guard mode == .study else { return }
        if studyRunning {
            pauseStudyInternal()
            Haptics.impact(.light)
        } else {
            studyRunning = true
            studyLastStart = Date()
            now = Date()
            Haptics.impact(.medium)
        }
        persist()
    }

    func pauseStudyInternal() {
        if studyRunning {
            if let start = studyLastStart {
                studyElapsed += max(0, Date().timeIntervalSince(start))
            }
            studyRunning = false
            studyLastStart = nil
            persist()
        }
    }

    func startBreak(minutes: Int, label: String) {
        pauseStudyInternal()
        mode = .breakTime
        breakLabel = label
        breakDone = false
        now = Date()
        breakEndAt = now.addingTimeInterval(TimeInterval(minutes * 60))
        Haptics.impact(.medium)
        persist()
    }

    func addTwoMinutesToBreak() {
        guard mode == .breakTime else { return }
        let base = breakDone ? Date() : (breakEndAt ?? Date())
        breakEndAt = base.addingTimeInterval(120)
        breakDone = false
        now = Date()
        Haptics.impact(.light)
        persist()
    }

    func endBreakAndResumeStudy() {
        mode = .study
        breakEndAt = nil
        breakDone = false
        if !studyRunning {
            studyRunning = true
            studyLastStart = Date()
        }
        now = Date()
        Haptics.impact(.medium)
        persist()
    }

    func resetStopwatch() {
        studyElapsed = 0
        studyRunning = false
        studyLastStart = nil
        mode = .study
        breakEndAt = nil
        breakDone = false
        persist()
    }

    func setActiveSubject(_ id: String) {
        activeSubjectId = id
        persist()
    }

    private func startTicker() {
        timerCancellable = Timer.publish(every: 0.25, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] currentDate in
                guard let self else { return }
                self.now = currentDate
                if self.mode == .breakTime, !self.breakDone, let endAt = self.breakEndAt {
                    if currentDate >= endAt {
                        self.breakDone = true
                        self.persist()
                        Haptics.playBreakChime()
                    }
                }
            }
    }

    private func persist() {
        defaults.set(mode.rawValue, forKey: Keys.mode)
        defaults.set(studyRunning, forKey: Keys.studyRunning)
        defaults.set(studyElapsed, forKey: Keys.studyElapsed)
        defaults.set(studyLastStart?.timeIntervalSince1970, forKey: Keys.studyLastStart)
        defaults.set(breakLabel, forKey: Keys.breakLabel)
        defaults.set(breakEndAt?.timeIntervalSince1970, forKey: Keys.breakEndAt)
        defaults.set(breakDone, forKey: Keys.breakDone)
        defaults.set(activeSubjectId, forKey: Keys.activeSubjectId)
    }

    private func restore() {
        if let rawMode = defaults.string(forKey: Keys.mode), let m = Mode(rawValue: rawMode) {
            mode = m
        }
        studyRunning = defaults.bool(forKey: Keys.studyRunning)
        studyElapsed = defaults.double(forKey: Keys.studyElapsed)
        if let ts = defaults.object(forKey: Keys.studyLastStart) as? Double {
            studyLastStart = Date(timeIntervalSince1970: ts)
        }
        breakLabel = defaults.string(forKey: Keys.breakLabel) ?? ""
        if let ts = defaults.object(forKey: Keys.breakEndAt) as? Double {
            breakEndAt = Date(timeIntervalSince1970: ts)
        }
        breakDone = defaults.bool(forKey: Keys.breakDone)
        if let savedSubj = defaults.string(forKey: Keys.activeSubjectId), !savedSubj.isEmpty {
            activeSubjectId = savedSubj
        }
    }
}
