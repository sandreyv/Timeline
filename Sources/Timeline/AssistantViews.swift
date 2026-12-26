import SwiftUI
import TimelineCore

struct TimelineAssistantPanel: View {
    @ObservedObject var assistant: TimelineAssistantViewModel
    let onClose: () -> Void
    @State private var reviewingProposal: TimelineMutationProposal?

    var body: some View {
        VStack(spacing: 0) {
            header

            Rectangle()
                .fill(TimelineTheme.hairline.opacity(0.26))
                .frame(height: 1)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if assistant.messages.isEmpty {
                            AssistantEmptyState()
                        }

                        ForEach(assistant.messages) { message in
                            AssistantMessageBubble(message: message)
                                .id(message.id)
                        }

                        if !assistant.pendingProposals.isEmpty {
                            proposalSection
                        }

                        if let status = assistant.statusMessage {
                            AssistantStatusView(text: status)
                        }
                    }
                    .padding(16)
                }
                .onChange(of: assistant.messages.count) { _ in
                    if let lastID = assistant.messages.last?.id {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }

            Rectangle()
                .fill(TimelineTheme.hairline.opacity(0.26))
                .frame(height: 1)

            composer
        }
        .background {
            LinearGradient(
                colors: [TimelineTheme.inspector, TimelineTheme.window.opacity(0.86)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .sheet(isPresented: $assistant.isSettingsPresented) {
            TimelineAssistantSettingsSheet(assistant: assistant)
                .frame(width: 460)
                .padding(22)
        }
        .onAppear {
            assistant.loadSavedTokenForEditing()
        }
        .sheet(item: $reviewingProposal) { proposal in
            TimelineProposalReviewSheet(
                assistant: assistant,
                proposal: proposal,
                onClose: { reviewingProposal = nil }
            )
            .frame(width: 620, height: 620)
            .padding(22)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(TimelineTheme.accent)
                .frame(width: 22, height: 22)
                .background(TimelineTheme.glassControl.opacity(0.62))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(TimelineTheme.hairline.opacity(0.16), lineWidth: 1)
                }

            VStack(alignment: .leading, spacing: 1) {
                Text("Codex")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(TimelineTheme.textPrimary)
                Text(assistant.isConfigured ? "Ready" : "Timeline assistant")
                    .font(.system(size: 10, weight: .regular))
                    .foregroundStyle(TimelineTheme.textTertiary)
            }

            Spacer()

            HStack(spacing: 3) {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                }
                .buttonStyle(AssistantIconButtonStyle())
                .help("Hide Codex panel")

                Button {
                    assistant.checkConnection()
                } label: {
                    Image(systemName: assistant.isCheckingConnection ? "arrow.triangle.2.circlepath" : "wave.3.right")
                }
                .buttonStyle(AssistantIconButtonStyle())
                .help("Check assistant bridge connection")
                .disabled(assistant.isCheckingConnection || assistant.endpointURLString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button {
                    assistant.isSettingsPresented = true
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(AssistantIconButtonStyle())
            }
            .padding(3)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.30), lineWidth: 1)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var proposalSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Suggested changes")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(TimelineTheme.textTertiary)
                .tracking(0.6)

            ForEach(assistant.pendingProposals) { proposal in
                VStack(alignment: .leading, spacing: 8) {
                    Text(proposal.title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(TimelineTheme.textPrimary)
                        .lineLimit(2)

                    if !proposal.summary.isEmpty {
                        Text(proposal.summary)
                            .font(.system(size: 11.5))
                            .foregroundStyle(TimelineTheme.textSecondary)
                            .lineLimit(3)
                    }

                    Text("\(proposal.operations.count) operation\(proposal.operations.count == 1 ? "" : "s")")
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(TimelineTheme.textTertiary)

                    HStack {
                        Button("Review") {
                            reviewingProposal = proposal
                        }
                        .buttonStyle(TimelineCapsuleButtonStyle(isSelected: true, tint: TimelineTheme.accent))

                        Button("Dismiss") {
                            assistant.dismiss(proposal)
                        }
                        .buttonStyle(TimelineCapsuleButtonStyle())
                    }
                }
                .padding(11)
                .background(Color.white.opacity(0.54))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(TimelineTheme.hairline.opacity(0.18), lineWidth: 1)
                }
            }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Ask Codex to decompose this timeline...", text: $assistant.inputText, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .lineLimit(2...5)
                .padding(10)
                .background(Color.white.opacity(0.66))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(TimelineTheme.hairline.opacity(0.22), lineWidth: 1)
                }

            HStack {
                Button {
                    assistant.clearHistory()
                } label: {
                    Label("Clear", systemImage: "trash")
                }
                .buttonStyle(TimelineCapsuleButtonStyle())
                .disabled(assistant.messages.isEmpty && assistant.pendingProposals.isEmpty)

                Spacer()

                Button {
                    assistant.send()
                } label: {
                    Label(assistant.isSending ? "Thinking" : "Send", systemImage: assistant.isSending ? "ellipsis" : "paperplane.fill")
                }
                .buttonStyle(TimelineCapsuleButtonStyle(isSelected: true, tint: TimelineTheme.accent))
                .disabled(assistant.isSending || assistant.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.return, modifiers: .command)
            }
        }
        .padding(16)
        .background(TimelineTheme.inspector.opacity(0.34))
    }
}

private struct AssistantEmptyState: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Ask about this timeline.")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(TimelineTheme.textPrimary)
            Text("Codex sees the current scope and can suggest changes for your review.")
                .font(.system(size: 11.5))
                .foregroundStyle(TimelineTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .background(Color.white.opacity(0.46))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(TimelineTheme.hairline.opacity(0.16), lineWidth: 1)
        }
    }
}

private struct AssistantMessageBubble: View {
    let message: TimelineAssistantMessage

    var body: some View {
        HStack {
            if message.role == .user {
                Spacer(minLength: 28)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(message.role == .user ? "You" : "Codex")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(message.role == .user ? Color.white.opacity(0.76) : TimelineTheme.textTertiary)

                Text(message.text)
                    .font(.system(size: 13))
                    .foregroundStyle(message.role == .user ? Color.white : TimelineTheme.textPrimary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(message.role == .user ? TimelineTheme.accent.opacity(0.92) : Color.white.opacity(0.52))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(message.role == .user ? Color.clear : TimelineTheme.hairline.opacity(0.18), lineWidth: 1)
            }

            if message.role != .user {
                Spacer(minLength: 28)
            }
        }
    }
}

private struct AssistantStatusView: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
                .foregroundStyle(TimelineTheme.amber)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(TimelineTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .background(TimelineTheme.amber.opacity(0.075))
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

private struct TimelineAssistantSettingsSheet: View {
    @ObservedObject var assistant: TimelineAssistantViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var draftEndpoint = ""
    @State private var draftToken = ""

    private var hasValidInputs: Bool {
        !draftEndpoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !draftToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Assistant Settings")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(TimelineTheme.textPrimary)

            VStack(alignment: .leading, spacing: 8) {
                Text("Bridge URL")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TimelineTheme.textSecondary)
                TextField("https://timeline-assistant.example.com", text: $draftEndpoint)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Token")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TimelineTheme.textSecondary)
                SecureField("X-Timeline-Assistant-Token", text: $draftToken)
            }

            HStack {
                Button("Test") {
                    assistant.saveSettings(endpointURL: draftEndpoint, token: draftToken)
                    assistant.checkConnection()
                }
                .disabled(!hasValidInputs)

                Spacer()

                Button("Cancel") { dismiss() }
                Button("Save") {
                    assistant.saveSettings(endpointURL: draftEndpoint, token: draftToken)
                    dismiss()
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!hasValidInputs)
            }
        }
        .textFieldStyle(.roundedBorder)
        .onAppear {
            assistant.loadSavedTokenForEditing()
            draftEndpoint = assistant.endpointURLString
            draftToken = assistant.bridgeToken
        }
    }
}

private struct TimelineProposalReviewSheet: View {
    @ObservedObject var assistant: TimelineAssistantViewModel
    let proposal: TimelineMutationProposal
    let onClose: () -> Void

    @State private var selectedIDs: Set<String>

    init(assistant: TimelineAssistantViewModel, proposal: TimelineMutationProposal, onClose: @escaping () -> Void) {
        self.assistant = assistant
        self.proposal = proposal
        self.onClose = onClose
        _selectedIDs = State(initialValue: Set(proposal.operations.map(\.id)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(proposal.title)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(TimelineTheme.textPrimary)
                    if !proposal.summary.isEmpty {
                        Text(proposal.summary)
                            .font(.callout)
                            .foregroundStyle(TimelineTheme.textSecondary)
                    }
                }
                Spacer()
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(proposal.operations) { operation in
                        Button {
                            toggle(operation.id)
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: selectedIDs.contains(operation.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(selectedIDs.contains(operation.id) ? TimelineTheme.green : TimelineTheme.faint)
                                    .padding(.top, 2)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(operation.reviewTitle)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(TimelineTheme.textPrimary)
                                    Text(operation.reviewSubtitle)
                                        .font(.system(size: 12))
                                        .foregroundStyle(TimelineTheme.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                Spacer()
                            }
                            .padding(11)
                            .background(Color.white.opacity(selectedIDs.contains(operation.id) ? 0.76 : 0.46))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(TimelineTheme.hairline.opacity(0.28), lineWidth: 1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }

            HStack {
                Button("Select All") {
                    selectedIDs = Set(proposal.operations.map(\.id))
                }
                Button("None") {
                    selectedIDs = []
                }
                Spacer()
                Button("Cancel") { onClose() }
                Button("Apply") {
                    if assistant.apply(proposal, selectedOperationIDs: selectedIDs) {
                        onClose()
                    }
                }
                .buttonStyle(TimelineCapsuleButtonStyle(isSelected: true, tint: TimelineTheme.accent))
                .disabled(selectedIDs.isEmpty)
            }
        }
    }

    private func toggle(_ id: String) {
        if selectedIDs.contains(id) {
            selectedIDs.remove(id)
        } else {
            selectedIDs.insert(id)
        }
    }
}

private struct AssistantIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(TimelineTheme.textSecondary)
            .frame(width: 25, height: 25)
            .background(Color.white.opacity(configuration.isPressed ? 0.36 : 0.0))
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(Color.white.opacity(configuration.isPressed ? 0.30 : 0.0), lineWidth: 1)
            }
    }
}

private extension TimelineMutationOperation {
    var reviewTitle: String {
        switch kind {
        case .createArea:
            return "Create area: \(name ?? title ?? "Untitled area")"
        case .createProject:
            return "Create project: \(title ?? name ?? "Untitled project")"
        case .createTask:
            return parentTaskID == nil && parentTaskTempID == nil
                ? "Create task: \(title ?? name ?? "Untitled task")"
                : "Create subtask: \(title ?? name ?? "Untitled subtask")"
        case .updateTask:
            return "Update task: \(title ?? name ?? targetID?.uuidString ?? "task")"
        }
    }

    var reviewSubtitle: String {
        var parts: [String] = []
        if let notes, !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parts.append(notes)
        }
        if let startDate {
            parts.append("Start \(startDate.shortTimelineText)")
        }
        if let dueDate {
            parts.append("Due \(dueDate.shortTimelineText)")
        }
        if let tags, !tags.isEmpty {
            parts.append(tags.map { "#\($0)" }.joined(separator: " "))
        }
        if parts.isEmpty {
            return kind.rawValue
        }
        return parts.joined(separator: " · ")
    }
}
