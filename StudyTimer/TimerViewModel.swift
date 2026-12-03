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

    private let storage: StorageManager
    private var timerCancellable: AnyCancellable?

    init(storage: StorageManager) {
        self.storage = storage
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

    func syncFromStorage() {
        restore()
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
        let snapshot = TimerSnapshot(
            mode: mode.rawValue,
            studyRunning: studyRunning,
            studyElapsed: studyElapsed,
            studyLastStart: studyLastStart?.timeIntervalSince1970,
            breakLabel: breakLabel,
            breakEndAt: breakEndAt?.timeIntervalSince1970,
            breakDone: breakDone,
            activeSubjectId: activeSubjectId
        )
        storage.saveTimerState(snapshot)
    }

    private func restore() {
        let snap = storage.timerState
        mode = Mode(rawValue: snap.mode) ?? .study
        studyRunning = snap.studyRunning
        studyElapsed = snap.studyElapsed
        studyLastStart = snap.studyLastStart.map { Date(timeIntervalSince1970: $0) }
        breakLabel = snap.breakLabel
        breakEndAt = snap.breakEndAt.map { Date(timeIntervalSince1970: $0) }
        breakDone = snap.breakDone
        if !snap.activeSubjectId.isEmpty {
            activeSubjectId = snap.activeSubjectId
        }
    }
}
