import SwiftUI
import SwiftData
import Charts

struct StatsTabView: View {
    @Query(sort: \Subject.sortOrder, order: .forward) private var subjects: [Subject]
    @Query(sort: \StudySession.endTime, order: .reverse) private var sessions: [StudySession]

    @Bindable var timerVM: TimerViewModel

    @State private var selectedWeekIdx: Int = 7
    @State private var showManualEntrySheet = false
    @State private var editingSession: StudySession? = nil

    private struct WeekSegment: Identifiable {
        let id: String
        let subjectId: String
        let subjectName: String
        let colorHex: String
        let seconds: Int
        var hours: Double { Double(seconds) / 3600.0 }
    }

    private struct WeekBucket: Identifiable {
        let id: Int
        let label: String
        let rangeTitle: String
        let totalSeconds: Int
        let segments: [WeekSegment]
    }

    private struct Milestone {
        let hours: Double
        let rank: String
    }

    private let milestones: [Milestone] = [
        Milestone(hours: 10, rank: "Focus Initiate"),
        Milestone(hours: 50, rank: "Consistent Scholar"),
        Milestone(hours: 100, rank: "Centurion of Focus"),
        Milestone(hours: 250, rank: "Deep Work Specialist"),
        Milestone(hours: 500, rank: "Deep Work Master"),
        Milestone(hours: 1000, rank: "Grandmaster")
    ]

    private var subjectMap: [String: Subject] {
        Dictionary(uniqueKeysWithValues: subjects.map { ($0.id, $0) })
    }

    private var todaySessions: [StudySession] {
        let cal = Calendar.current
        return sessions.filter { cal.isDateInToday($0.endTime) }
    }

    private var thisWeekSessions: [StudySession] {
        let weekStart = TimeFormat.isoWeekStart(for: Date())
        return sessions.filter { $0.endTime >= weekStart }
    }

    private var weeklyBuckets: [WeekBucket] {
        let iso = Calendar.iso8601
        let curWeekStart = TimeFormat.isoWeekStart(for: Date(), calendar: iso)
        var buckets: [WeekBucket] = []

        for offset in stride(from: 7, through: 0, by: -1) {
            let idx = 7 - offset
            let ws = iso.date(byAdding: .day, value: -offset * 7, to: curWeekStart) ?? curWeekStart
            let we = iso.date(byAdding: .day, value: 7, to: ws) ?? ws

            var bySubj: [String: Int] = [:]
            var total = 0
            for s in sessions where s.endTime >= ws && s.endTime < we {
                bySubj[s.subjectId, default: 0] += s.durationSec
                total += s.durationSec
            }

            let segs = bySubj
                .sorted { $0.value > $1.value }
                .map { sid, sec in
                    let subj = subjectMap[sid]
                    return WeekSegment(
                        id: "\(idx)-\(sid)",
                        subjectId: sid,
                        subjectName: subj?.name ?? "Other",
                        colorHex: subj?.colorHex ?? "#3B82F6",
                        seconds: sec
                    )
                }

            buckets.append(
                WeekBucket(
                    id: idx,
                    label: offset == 0 ? "Now" : "W-\(offset)",
                    rangeTitle: offset == 0 ? "This Week" : "Week of \(ws.formatted(.dateTime.month(.abbreviated).day()))",
                    totalSeconds: total,
                    segments: segs
                )
            )
        }
        return buckets
    }

    private struct SubjectTotalRow: Identifiable {
        let id: String
        let subject: Subject
        let seconds: Int
        let ratio: Double
        let percent: Int
    }

    private var subjectTotals: [SubjectTotalRow] {
        var map: [String: Int] = [:]
        for s in sessions {
            map[s.subjectId, default: 0] += s.durationSec
        }
        let grand = max(1, grandTotalSeconds)
        return subjects
            .compactMap { subj -> SubjectTotalRow? in
                let sec = map[subj.id] ?? 0
                guard sec > 0 else { return nil }
                let ratio = Double(sec) / Double(grand)
                return SubjectTotalRow(
                    id: subj.id,
                    subject: subj,
                    seconds: sec,
                    ratio: ratio,
                    percent: Int((ratio * 100.0).rounded())
                )
            }
            .sorted { $0.seconds > $1.seconds }
    }

    private var grandTotalSeconds: Int {
        sessions.reduce(0) { $0 + $1.durationSec }
    }

    private var longestSession: StudySession? {
        sessions.max { $0.durationSec < $1.durationSec }
    }

    private var bestDayOfWeek: (name: String, seconds: Int)? {
        guard !sessions.isEmpty else { return nil }
        let cal = Calendar.current
        let names = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        var totals = Array(repeating: 0, count: 7)
        for s in sessions {
            let wd = cal.component(.weekday, from: s.endTime) - 1
            if wd >= 0 && wd < 7 {
                totals[wd] += s.durationSec
            }
        }
        guard let bestIdx = totals.indices.max(by: { totals[$0] < totals[$1] }), totals[bestIdx] > 0 else {
            return nil
        }
        return (names[bestIdx], totals[bestIdx])
    }

    private var daySecondsMap: [String: Int] {
        var map: [String: Int] = [:]
        for s in sessions {
            map[TimeFormat.dayKey(s.endTime), default: 0] += s.durationSec
        }
        return map
    }

    private var currentStreakDays: Int {
        let cal = Calendar.current
        var cursor = cal.startOfDay(for: Date())
        let map = daySecondsMap
        if (map[TimeFormat.dayKey(cursor)] ?? 0) == 0 {
            cursor = cal.date(byAdding: .day, value: -1, to: cursor) ?? cursor
        }
        var streak = 0
        while (map[TimeFormat.dayKey(cursor)] ?? 0) > 0 {
            streak += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    // Header
                    HStack {
                        Text("Stats")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Button {
                            Haptics.impact(.light)
                            showManualEntrySheet = true
                        } label: {
                            Text("+ Manual")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Color(hex: "#93C5FD"))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(AppTheme.blue.opacity(0.14))
                                .overlay(Capsule().stroke(AppTheme.blue.opacity(0.32), lineWidth: 1))
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.top, 4)

                    // Today & This Week KPIs
                    HStack(spacing: 10) {
                        kpiCard(
                            label: "TODAY",
                            value: TimeFormat.human(todaySessions.reduce(0) { $0 + $1.durationSec }),
                            sub: "\(todaySessions.count) session\(todaySessions.count == 1 ? "" : "s")",
                            accent: AppTheme.blue
                        )
                        kpiCard(
                            label: "THIS WEEK",
                            value: TimeFormat.human(thisWeekSessions.reduce(0) { $0 + $1.durationSec }),
                            sub: "Mon–Sun • \(thisWeekSessions.count) session\(thisWeekSessions.count == 1 ? "" : "s")",
                            accent: AppTheme.green
                        )
                    }

                    // 8-Week Stacked Bar Chart (Swift Charts)
                    weeklyChartCard

                    // Subject Time Distribution
                    subjectDistributionCard

                    // All-Time Milestone Vault
                    milestoneCard

                    // 2x2 Study Habits Grid
                    habitsGrid

                    // 12-Week Consistency Heatmap
                    heatmapCard

                    // Recent Sessions (Tap to Edit)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Recent Sessions")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(AppTheme.textPrimary)
                            Spacer()
                            Text("Tap any session to edit")
                                .font(.system(size: 11))
                                .foregroundStyle(AppTheme.textMuted)
                        }
                        .padding(.top, 4)

                        if sessions.isEmpty {
                            Text("No study sessions logged yet.")
                                .font(.system(size: 13))
                                .foregroundStyle(AppTheme.textMuted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 22)
                                .background(AppTheme.card)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(AppTheme.border, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        } else {
                            LazyVStack(spacing: 8) {
                                ForEach(Array(sessions.prefix(12))) { session in
                                    SessionRowCard(
                                        session: session,
                                        subject: subjectMap[session.subjectId],
                                        showDate: true
                                    ) {
                                        Haptics.impact(.light)
                                        editingSession = session
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
        .sheet(isPresented: $showManualEntrySheet) {
            SessionEditorSheet(
                subjects: subjects,
                defaultSubjectId: timerVM.activeSubjectId,
                existingSession: nil
            )
        }
        .sheet(item: $editingSession) { sess in
            SessionEditorSheet(
                subjects: subjects,
                defaultSubjectId: sess.subjectId,
                existingSession: sess
            )
        }
    }

    // MARK: - Cards

    private func kpiCard(label: String, value: String, sub: String, accent: Color = AppTheme.textPrimary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(AppTheme.textMuted)
            Text(value)
                .font(.system(size: 24, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub)
                .font(.system(size: 11))
                .foregroundStyle(AppTheme.textMuted)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(AppTheme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var weeklyChartCard: some View {
        let buckets = weeklyBuckets
        let maxHrs = max(1.0, buckets.map { Double($0.totalSeconds) / 3600.0 }.max() ?? 1.0)
        let activeBucket = buckets.indices.contains(selectedWeekIdx) ? buckets[selectedWeekIdx] : buckets.last

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("WEEKLY HOURS (LAST 8 WEEKS)")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(AppTheme.textMuted)
                Spacer()
                Text(String(format: "%.1fh max", maxHrs))
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.textMuted)
            }

            Chart {
                ForEach(buckets) { bucket in
                    if bucket.segments.isEmpty {
                        BarMark(
                            x: .value("Week", bucket.label),
                            y: .value("Hours", 0.0)
                        )
                        .foregroundStyle(AppTheme.border.opacity(0.4))
                    } else {
                        ForEach(bucket.segments) { seg in
                            BarMark(
                                x: .value("Week", bucket.label),
                                y: .value("Hours", seg.hours)
                            )
                            .foregroundStyle(Color(hex: seg.colorHex))
                            .cornerRadius(3)
                        }
                    }
                }
            }
            .chartYScale(domain: 0...(maxHrs * 1.15))
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6, dash: [3, 3]))
                        .foregroundStyle(AppTheme.border)
                    AxisValueLabel {
                        if let v = value.as(Double.self) {
                            Text(String(format: "%.0fh", v))
                                .font(.system(size: 10))
                                .foregroundStyle(AppTheme.textMuted)
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let label = value.as(String.self) {
                            let isSel = activeBucket?.label == label
                            Text(label)
                                .font(.system(size: 10, weight: isSel ? .bold : .medium))
                                .foregroundStyle(isSel ? AppTheme.blue : AppTheme.textMuted)
                        }
                    }
                }
            }
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Rectangle()
                        .fill(.clear)
                        .contentShape(Rectangle())
                        .onTapGesture { location in
                            guard let plotFrame = proxy.plotFrame else { return }
                            let origin = geo[plotFrame].origin
                            let xPos = location.x - origin.x
                            if let label: String = proxy.value(atX: xPos),
                               let idx = buckets.firstIndex(where: { $0.label == label }) {
                                selectedWeekIdx = idx
                                Haptics.impact(.light)
                            }
                        }
                }
            }
            .frame(height: 165)

            if let bucket = activeBucket {
                Divider().overlay(AppTheme.border)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(bucket.rangeTitle)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text(TimeFormat.hoursDecimal(bucket.totalSeconds))
                            .font(.system(size: 12, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.blue)
                    }

                    if bucket.segments.isEmpty {
                        Text("No sessions recorded this week")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.textMuted)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(bucket.segments) { seg in
                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(Color(hex: seg.colorHex))
                                            .frame(width: 7, height: 7)
                                        Text("\(seg.subjectName): \(TimeFormat.hoursDecimal(seg.seconds))")
                                            .font(.system(size: 11, weight: .medium))
                                            .monospacedDigit()
                                            .foregroundStyle(AppTheme.textSecondary)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(AppTheme.cardElevated)
                                    .overlay(Capsule().stroke(AppTheme.border, lineWidth: 1))
                                    .clipShape(Capsule())
                                }
                            }
                        }
                    }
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
    }

    private var subjectDistributionCard: some View {
        let rows = subjectTotals
        let grand = grandTotalSeconds

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("HOURS PER SUBJECT")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(AppTheme.textMuted)
                Spacer()
                Text("\(TimeFormat.hoursDecimal(grand)) total")
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.textMuted)
            }

            if grand == 0 {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color(hex: "#1A1F2E"))
                    .frame(height: 11)
                Text("Start a focus session or add a manual entry to see your subject split.")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textMuted)
                    .padding(.vertical, 4)
            } else {
                distributionBar(rows: rows)

                VStack(spacing: 10) {
                    ForEach(rows) { item in
                        distributionRow(item)
                    }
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
    }

    private func distributionBar(rows: [SubjectTotalRow]) -> some View {
        let spacing: CGFloat = 2
        let totalGap = CGFloat(max(0, rows.count - 1)) * spacing
        return GeometryReader { geo in
            let usableWidth = max(0, geo.size.width - totalGap)
            HStack(spacing: spacing) {
                ForEach(rows) { item in
                    let segWidth = max(4, usableWidth * CGFloat(item.ratio))
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(item.subject.color)
                        .frame(width: segWidth)
                }
            }
        }
        .frame(height: 11)
        .clipShape(Capsule())
    }

    private func distributionRow(_ item: SubjectTotalRow) -> some View {
        VStack(spacing: 5) {
            HStack {
                HStack(spacing: 8) {
                    Circle()
                        .fill(item.subject.color)
                        .frame(width: 9, height: 9)
                    Text(item.subject.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                }
                Spacer()
                Text("\(TimeFormat.hoursDecimal(item.seconds)) (\(item.percent)%)")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.textSecondary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(hex: "#1A1F2E"))
                    Capsule()
                        .fill(item.subject.color)
                        .frame(width: geo.size.width * CGFloat(item.ratio))
                }
            }
            .frame(height: 5)
        }
    }

    private var milestoneCard: some View {
        let totalHrs = Double(grandTotalSeconds) / 3600.0
        var prevH: Double = 0
        var nextM = milestones.last ?? Milestone(hours: 500, rank: "Deep Work Master")
        var currentRank = "Getting Started"
        for m in milestones {
            if totalHrs < m.hours {
                nextM = m
                break
            }
            prevH = m.hours
            currentRank = m.rank
        }
        let progress = min(1.0, max(0.0, (totalHrs - prevH) / max(1.0, nextM.hours - prevH)))

        return VStack(alignment: .leading, spacing: 8) {
            Text("ALL-TIME DEEP WORK VAULT")
                .font(.system(size: 11, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(AppTheme.textMuted)

            HStack(alignment: .firstTextBaseline) {
                Text(String(format: "%.1fh", totalHrs))
                    .font(.system(size: 26, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text("Next: \(Int(nextM.hours))h (\(nextM.rank))")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.green)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(hex: "#1A1F2E"))
                    Capsule()
                        .fill(LinearGradient(colors: [AppTheme.blue, AppTheme.green], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * CGFloat(progress))
                }
            }
            .frame(height: 10)

            HStack {
                Text(currentRank)
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.textMuted)
                Spacer()
                Text("\(Int((progress * 100).rounded()))%")
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.textMuted)
            }
        }
        .padding(16)
        .background(AppTheme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var habitsGrid: some View {
        let count = sessions.count
        let avgMins = count > 0 ? Int((Double(grandTotalSeconds) / Double(count) / 60.0).rounded()) : 0
        let longest = longestSession
        let longestSubjName = longest.flatMap { subjectMap[$0.subjectId]?.name } ?? "—"
        let bestDay = bestDayOfWeek

        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            kpiCard(
                label: "TOTAL SESSIONS",
                value: "\(count)",
                sub: "Logged all-time"
            )
            kpiCard(
                label: "AVG SESSION",
                value: "\(avgMins)m",
                sub: "Mean focus block"
            )
            kpiCard(
                label: "LONGEST SESSION",
                value: longest != nil ? TimeFormat.human(longest!.durationSec) : "0m",
                sub: longest != nil ? longestSubjName : "—"
            )
            kpiCard(
                label: "BEST DAY",
                value: bestDay?.name ?? "—",
                sub: bestDay != nil ? "\(TimeFormat.hoursDecimal(bestDay!.seconds)) total" : "Most productive"
            )
        }
    }

    private var heatmapCard: some View {
        let iso = Calendar.iso8601
        let curWeekMon = TimeFormat.isoWeekStart(for: Date(), calendar: iso)
        let startMon = iso.date(byAdding: .day, value: -11 * 7, to: curWeekMon) ?? curWeekMon
        let map = daySecondsMap

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("12-WEEK CONSISTENCY")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(AppTheme.textMuted)
                Spacer()
                Text("\(currentStreakDays)d streak")
                    .font(.system(size: 11, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.green)
            }

            HStack(spacing: 4) {
                ForEach(0..<12, id: \.self) { week in
                    VStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { day in
                            let date = iso.date(byAdding: .day, value: week * 7 + day, to: startMon) ?? startMon
                            let hrs = Double(map[TimeFormat.dayKey(date)] ?? 0) / 3600.0
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(heatColor(hours: hrs))
                                .aspectRatio(1, contentMode: .fit)
                        }
                    }
                }
            }

            HStack {
                Text("Mon–Sun (12 weeks)")
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.textMuted)
                Spacer()
                HStack(spacing: 4) {
                    ForEach([0.0, 0.5, 1.5, 2.5, 4.5], id: \.self) { sample in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(heatColor(hours: sample))
                            .frame(width: 10, height: 10)
                    }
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
    }

    private func heatColor(hours: Double) -> Color {
        if hours >= 4.0 { return AppTheme.green }
        if hours >= 2.2 { return AppTheme.green.opacity(0.76) }
        if hours >= 1.0 { return AppTheme.green.opacity(0.48) }
        if hours > 0 { return AppTheme.green.opacity(0.24) }
        return Color(hex: "#191E2B")
    }
}
