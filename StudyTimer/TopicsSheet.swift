import SwiftUI

struct TopicsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var storage: StorageManager
    let subjectId: String

    @State private var titleInput: String = ""
    @State private var weekInput: String = ""
    @State private var noteInput: String = ""
    @State private var editingTopicId: String? = nil

    private var subject: Subject? {
        storage.subjects.first(where: { $0.id == subjectId })
    }

    private var topics: [StudyTopic] {
        subject?.topics ?? []
    }

    private var completedCount: Int {
        topics.filter { $0.completed }.count
    }

    private var completionRatio: Double {
        guard !topics.isEmpty else { return 0 }
        return Double(completedCount) / Double(topics.count)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        // Progress Header
                        if let subj = subject {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    HStack(spacing: 8) {
                                        Circle()
                                            .fill(subj.color)
                                            .frame(width: 11, height: 11)
                                        Text(subj.name)
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundStyle(AppTheme.textPrimary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Text("\(completedCount)/\(topics.count) (\(Int((completionRatio * 100).rounded()))%)")
                                        .font(.system(size: 12, weight: .bold))
                                        .monospacedDigit()
                                        .foregroundStyle(AppTheme.green)
                                }

                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color(hex: "#1A1F2E"))
                                        Capsule()
                                            .fill(subj.color)
                                            .frame(width: geo.size.width * CGFloat(completionRatio))
                                    }
                                }
                                .frame(height: 7)
                            }
                            .padding(14)
                            .background(AppTheme.card)
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(AppTheme.border, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }

                        // Quick Add / Edit Topic Form
                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                TextField("Subsubject / lecture (e.g. 7. BEM theory)", text: $titleInput)
                                    .font(.system(size: 13))
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 10)
                                    .background(Color(hex: "#0D1018"))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(AppTheme.border, lineWidth: 1)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                TextField("Week", text: $weekInput)
                                    .font(.system(size: 13))
                                    .foregroundStyle(AppTheme.textPrimary)
                                    .frame(width: 74)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 10)
                                    .background(Color(hex: "#0D1018"))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(AppTheme.border, lineWidth: 1)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }

                            TextField("Optional note (e.g. hard exercise not done)", text: $noteInput)
                                .font(.system(size: 13))
                                .foregroundStyle(AppTheme.textPrimary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 10)
                                .background(Color(hex: "#0D1018"))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(AppTheme.border, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                            HStack(spacing: 8) {
                                if editingTopicId != nil {
                                    Button("Cancel Edit") {
                                        resetForm()
                                    }
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(AppTheme.cardElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }

                                Button(action: saveTopic) {
                                    Text(editingTopicId == nil ? "+ Add Topic" : "Save Topic")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(titleInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? AppTheme.blue.opacity(0.35) : AppTheme.blue)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                                .disabled(titleInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            }
                        }
                        .padding(12)
                        .background(AppTheme.card)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(AppTheme.border, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                        // Topics Checklist
                        if topics.isEmpty {
                            Text("No subsubjects/topics yet.\nAdd your weekly lectures or chapters above!")
                                .font(.system(size: 13))
                                .multilineTextAlignment(.center)
                                .foregroundStyle(AppTheme.textMuted)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                                .background(AppTheme.card)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(AppTheme.border, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        } else {
                            LazyVStack(spacing: 8) {
                                ForEach(topics) { topic in
                                    topicRow(topic)
                                }
                            }
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Topics Checklist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(AppTheme.blue)
                        .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func topicRow(_ topic: StudyTopic) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                storage.toggleTopic(subjectId: subjectId, topicId: topic.id)
                Haptics.impact(.light)
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(topic.completed ? AppTheme.green : Color.clear)
                        .frame(width: 22, height: 22)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(topic.completed ? AppTheme.green : Color(hex: "#374151"), lineWidth: 2)
                        )
                    if topic.completed {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color(hex: "#052E16"))
                    }
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 1)

            Button {
                editingTopicId = topic.id
                titleInput = topic.title
                weekInput = topic.week
                noteInput = topic.note
                Haptics.impact(.light)
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        if !topic.week.isEmpty {
                            Text(topic.week)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color(hex: "#93C5FD"))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(AppTheme.blue.opacity(0.15))
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        Text(topic.title)
                            .font(.system(size: 14, weight: .semibold))
                            .strikethrough(topic.completed)
                            .foregroundStyle(topic.completed ? AppTheme.textSecondary : AppTheme.textPrimary)
                            .multilineTextAlignment(.leading)
                    }

                    if !topic.note.isEmpty {
                        Text(topic.note)
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.textSecondary)
                            .multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            Button {
                if editingTopicId == topic.id { resetForm() }
                storage.deleteTopic(subjectId: subjectId, topicId: topic.id)
                Haptics.impact(.light)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 13))
                    .foregroundStyle(AppTheme.textMuted)
                    .padding(6)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppTheme.card)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(AppTheme.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .opacity(topic.completed ? 0.78 : 1.0)
    }

    private func saveTopic() {
        let trimmed = titleInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let w = weekInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let n = noteInput.trimmingCharacters(in: .whitespacesAndNewlines)

        if let editId = editingTopicId, let existing = topics.first(where: { $0.id == editId }) {
            var updated = existing
            updated.title = trimmed
            updated.week = w
            updated.note = n
            storage.updateTopic(subjectId: subjectId, topic: updated)
        } else {
            storage.addTopic(subjectId: subjectId, title: trimmed, week: w, note: n)
        }
        Haptics.notify(.success)
        resetForm()
    }

    private func resetForm() {
        editingTopicId = nil
        titleInput = ""
        weekInput = ""
        noteInput = ""
    }
}
