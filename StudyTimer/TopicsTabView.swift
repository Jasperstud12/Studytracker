import SwiftUI

struct TopicsTabView: View {
    @Bindable var storage: StorageManager

    enum FilterMode: String, CaseIterable {
        case all = "All"
        case todo = "To Study"
        case done = "Done"
    }

    @State private var filter: FilterMode = .all
    @State private var managingSubject: Subject? = nil

    private var activeSubjects: [Subject] {
        storage.subjects.filter { !$0.archived }
    }

    private var totalTopicsCount: Int {
        activeSubjects.reduce(0) { $0 + $1.topics.count }
    }

    private var completedTopicsCount: Int {
        activeSubjects.reduce(0) { $0 + $1.topics.filter(\.completed).count }
    }

    private var overallPercent: Int {
        guard totalTopicsCount > 0 else { return 0 }
        return Int((Double(completedTopicsCount) / Double(totalTopicsCount) * 100.0).rounded())
    }

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    // Header
                    HStack {
                        Text("Topics")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                        Spacer()
                        Text(totalTopicsCount > 0 ? "\(completedTopicsCount)/\(totalTopicsCount) (\(overallPercent)%)" : "0 topics")
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(AppTheme.green)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(AppTheme.green.opacity(0.12))
                            .clipShape(Capsule())
                    }
                    .padding(.top, 4)

                    // Filter Segmented Control
                    Picker("Filter", selection: $filter) {
                        ForEach(FilterMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    // Full Subject Overview Cards
                    ForEach(activeSubjects) { subject in
                        subjectOverviewCard(subject)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
        }
        .sheet(item: $managingSubject) { subj in
            TopicsSheet(storage: storage, subjectId: subj.id)
        }
    }

    private func subjectOverviewCard(_ subject: Subject) -> some View {
        let allTopics = subject.topics
        let doneCount = allTopics.filter(\.completed).count
        let ratio = allTopics.isEmpty ? 0.0 : Double(doneCount) / Double(allTopics.count)
        let filteredTopics = allTopics.filter { topic in
            switch filter {
            case .all: return true
            case .todo: return !topic.completed
            case .done: return topic.completed
            }
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(subject.color)
                    .frame(width: 11, height: 11)
                Text(subject.name)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                Spacer()
                Text("\(doneCount)/\(allTopics.count)")
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(!allTopics.isEmpty && doneCount == allTopics.count ? AppTheme.green : AppTheme.textSecondary)

                Button {
                    Haptics.impact(.light)
                    managingSubject = subject
                } label: {
                    Text("+ Add")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color(hex: "#93C5FD"))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(AppTheme.blue.opacity(0.14))
                        .overlay(Capsule().stroke(AppTheme.blue.opacity(0.32), lineWidth: 1))
                        .clipShape(Capsule())
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(hex: "#1A1F2E"))
                    Capsule()
                        .fill(subject.color)
                        .frame(width: geo.size.width * CGFloat(ratio))
                }
            }
            .frame(height: 5)

            if filteredTopics.isEmpty {
                Text(allTopics.isEmpty ? "No topics yet — tap + Add." : "No topics match this filter.")
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.textMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 7) {
                    ForEach(filteredTopics) { topic in
                        overviewTopicRow(subject: subject, topic: topic)
                    }
                }
            }
        }
        .padding(14)
        .background(AppTheme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func overviewTopicRow(subject: Subject, topic: StudyTopic) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                storage.toggleTopic(subjectId: subject.id, topicId: topic.id)
                Haptics.impact(.light)
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(topic.completed ? AppTheme.green : Color.clear)
                        .frame(width: 21, height: 21)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(topic.completed ? AppTheme.green : Color(hex: "#374151"), lineWidth: 2)
                        )
                    if topic.completed {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#052E16"))
                    }
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 1)

            Button {
                managingSubject = subject
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        if !topic.week.isEmpty {
                            Text(topic.week)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color(hex: "#93C5FD"))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(AppTheme.blue.opacity(0.15))
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        }
                        Text(topic.title)
                            .font(.system(size: 13, weight: .semibold))
                            .strikethrough(topic.completed)
                            .foregroundStyle(topic.completed ? AppTheme.textSecondary : AppTheme.textPrimary)
                            .multilineTextAlignment(.leading)
                    }
                    if !topic.note.isEmpty {
                        Text(topic.note)
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.textSecondary)
                            .multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(Color(hex: "#0D1018"))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .opacity(topic.completed ? 0.76 : 1.0)
    }
}
