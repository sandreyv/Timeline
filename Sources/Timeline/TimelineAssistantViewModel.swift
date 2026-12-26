import Foundation
import Security
import TimelineCore

@MainActor
final class TimelineAssistantViewModel: ObservableObject {
    @Published var messages: [TimelineAssistantMessage]
    @Published var inputText = ""
    @Published var pendingProposals: [TimelineMutationProposal] = []
    @Published var isSending = false
    @Published var isCheckingConnection = false
    @Published var isSettingsPresented = false
    @Published var endpointURLString: String
    @Published var bridgeToken: String
    @Published var statusMessage: String?

    let timelineModel: TimelineViewModel
    private let historyStore: TimelineAssistantHistoryStore
    private let keychain: TimelineAssistantKeychain
    private var threadID: UUID
    private var didAttemptTokenLoad = false

    init(
        timelineModel: TimelineViewModel,
        historyStore: TimelineAssistantHistoryStore = TimelineAssistantHistoryStore(),
        keychain: TimelineAssistantKeychain = TimelineAssistantKeychain()
    ) {
        self.timelineModel = timelineModel
        self.historyStore = historyStore
        self.keychain = keychain

        let archive = historyStore.load()
        self.threadID = archive.threadID
        self.messages = archive.messages
        self.endpointURLString = UserDefaults.standard.string(forKey: Self.endpointDefaultsKey) ?? ""
        self.bridgeToken = ""
    }

    var isConfigured: Bool {
        validatedBaseURL(from: endpointURLString) != nil && !bridgeToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func send() {
        guard !isSending else { return }
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        loadSavedTokenIfNeeded()
        guard isConfigured else {
            statusMessage = "Add the Timeline assistant URL and token to connect Codex."
            isSettingsPresented = true
            return
        }

        isSending = true
        statusMessage = nil
        inputText = ""

        let priorHistory = Array(messages.suffix(14))
        let requestThreadID = threadID
        let userMessage = TimelineAssistantMessage(role: .user, text: text)
        messages.append(userMessage)
        saveHistory()

        Task {
            await sendToBridge(text: text, history: priorHistory, requestThreadID: requestThreadID)
        }
    }

    func saveSettings(endpointURL: String? = nil, token: String? = nil) {
        if let endpointURL {
            endpointURLString = endpointURL
        }
        if let token {
            bridgeToken = token
        }
        endpointURLString = endpointURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        bridgeToken = bridgeToken.trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(endpointURLString, forKey: Self.endpointDefaultsKey)
        do {
            try keychain.saveToken(bridgeToken)
            didAttemptTokenLoad = true
            statusMessage = "Assistant settings saved."
        } catch {
            statusMessage = "Could not save token: \(error.localizedDescription)"
        }
    }

    func checkConnection() {
        guard !isCheckingConnection else { return }
        loadSavedTokenIfNeeded()
        guard let client = makeClient() else {
            statusMessage = "Assistant URL is invalid. Use an http:// or https:// address."
            isSettingsPresented = true
            return
        }

        isCheckingConnection = true
        statusMessage = nil
        Task {
            do {
                try await client.health()
                statusMessage = "Assistant bridge is online."
            } catch {
                statusMessage = "Assistant bridge is unavailable: \(error.localizedDescription)"
            }
            isCheckingConnection = false
        }
    }

    func clearHistory() {
        messages = []
        pendingProposals = []
        threadID = UUID()
        statusMessage = nil
        saveHistory()
    }

    func apply(_ proposal: TimelineMutationProposal, selectedOperationIDs: Set<String>) -> Bool {
        do {
            try timelineModel.applyMutationProposal(proposal, selectedOperationIDs: selectedOperationIDs)
            pendingProposals.removeAll { $0.id == proposal.id }
            statusMessage = "Applied \(selectedOperationIDs.count) change\(selectedOperationIDs.count == 1 ? "" : "s")."
            return true
        } catch {
            statusMessage = "Could not apply proposal: \(error.localizedDescription)"
            return false
        }
    }

    func dismiss(_ proposal: TimelineMutationProposal) {
        pendingProposals.removeAll { $0.id == proposal.id }
    }

    func loadSavedTokenForEditing() {
        loadSavedTokenIfNeeded()
    }

    private func sendToBridge(
        text: String,
        history: [TimelineAssistantMessage],
        requestThreadID: UUID
    ) async {
        defer { isSending = false }

        guard let client = makeClient() else {
            statusMessage = "Assistant URL is invalid. Use an http:// or https:// address."
            return
        }

        let request = TimelineAssistantRequest(
            threadID: requestThreadID,
            message: text,
            history: history,
            snapshot: timelineModel.assistantSnapshot()
        )

        do {
            let response = try await client.chat(request)
            guard threadID == requestThreadID else { return }
            messages.append(response.message)
            pendingProposals.append(contentsOf: response.proposals)
            if !response.warnings.isEmpty {
                statusMessage = response.warnings.joined(separator: " ")
            }
            saveHistory()
        } catch {
            guard threadID == requestThreadID else { return }
            statusMessage = "Codex request failed: \(error.localizedDescription)"
        }
    }

    private func makeClient() -> TimelineAssistantClient? {
        guard let url = validatedBaseURL(from: endpointURLString) else {
            return nil
        }
        return TimelineAssistantClient(
            baseURL: url,
            token: bridgeToken.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    private func validatedBaseURL(from raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host,
              !host.isEmpty else {
            return nil
        }
        return url
    }

    private func loadSavedTokenIfNeeded() {
        guard bridgeToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !didAttemptTokenLoad else {
            return
        }
        didAttemptTokenLoad = true
        bridgeToken = (try? keychain.readToken()) ?? ""
    }

    private func saveHistory() {
        historyStore.save(TimelineAssistantThreadArchive(threadID: threadID, messages: messages))
    }

    private static let endpointDefaultsKey = "TimelineAssistant.EndpointURL"
}

struct TimelineAssistantClient {
    var baseURL: URL
    var token: String
    var session: URLSession = .shared

    func health() async throws {
        var request = URLRequest(url: endpoint("/health"))
        request.httpMethod = "GET"
        request.timeoutInterval = 12
        if !token.isEmpty {
            request.setValue(token, forHTTPHeaderField: "X-Timeline-Assistant-Token")
        }

        let (_, response) = try await session.data(for: request)
        try validate(response: response)
    }

    func chat(_ requestBody: TimelineAssistantRequest) async throws -> TimelineAssistantResponse {
        var request = URLRequest(url: endpoint("/v1/chat"))
        request.httpMethod = "POST"
        request.timeoutInterval = 180
        request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "X-Timeline-Assistant-Token")

        let encoder = TimelineStore.encoder
        request.httpBody = try encoder.encode(requestBody)

        let (data, response) = try await session.data(for: request)
        try validate(response: response)

        let bridgeResponse = try TimelineStore.decoder.decode(TimelineAssistantBridgeResponse.self, from: data)
        if let assistantResponse = bridgeResponse.response, bridgeResponse.ok {
            return assistantResponse
        }
        throw TimelineAssistantClientError.bridge(bridgeResponse.error ?? "Assistant bridge returned an empty response.")
    }

    private func endpoint(_ path: String) -> URL {
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        var basePath = components?.path ?? baseURL.path
        while basePath.hasSuffix("/") {
            basePath.removeLast()
        }
        for knownSuffix in ["/v1/chat", "/health"] where basePath.hasSuffix(knownSuffix) {
            basePath.removeLast(knownSuffix.count)
            break
        }
        let normalizedSegment = "/" + path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        components?.path = basePath + normalizedSegment
        return components?.url ?? baseURL.appendingPathComponent(path.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
    }

    private func validate(response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw TimelineAssistantClientError.transport("No HTTP response.")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw TimelineAssistantClientError.transport("HTTP \(http.statusCode).")
        }
    }
}

private struct TimelineAssistantBridgeResponse: Codable {
    var ok: Bool
    var response: TimelineAssistantResponse?
    var error: String?
}

enum TimelineAssistantClientError: Error, LocalizedError {
    case bridge(String)
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .bridge(let message), .transport(let message):
            return message
        }
    }
}

struct TimelineAssistantThreadArchive: Codable, Equatable {
    var threadID: UUID
    var messages: [TimelineAssistantMessage]
}

struct TimelineAssistantHistoryStore {
    let fileURL: URL

    init(fileURL: URL = TimelineAssistantHistoryStore.defaultFileURL()) {
        self.fileURL = fileURL
    }

    static func defaultFileURL(fileManager: FileManager = .default) -> URL {
        let supportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return supportURL
            .appendingPathComponent("Timeline", isDirectory: true)
            .appendingPathComponent("assistant_threads.json")
    }

    func load() -> TimelineAssistantThreadArchive {
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let archive = try? TimelineStore.decoder.decode(TimelineAssistantThreadArchive.self, from: data) else {
            return TimelineAssistantThreadArchive(threadID: UUID(), messages: [])
        }
        return archive
    }

    func save(_ archive: TimelineAssistantThreadArchive) {
        do {
            let directoryURL = fileURL.deletingLastPathComponent()
            if !FileManager.default.fileExists(atPath: directoryURL.path) {
                try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            }
            let data = try TimelineStore.encoder.encode(archive)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            // The assistant history must never block the local task manager.
        }
    }
}

struct TimelineAssistantKeychain {
    private let service = "TimelineAssistant"
    private let account = "bridge-token"

    func readToken() throws -> String? {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        query.removeAll()

        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw TimelineAssistantKeychainError.status(status)
        }
        guard let data = item as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    func saveToken(_ token: String) throws {
        let data = Data(token.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data
        ]

        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw TimelineAssistantKeychainError.status(addStatus)
            }
            return
        }

        guard status == errSecSuccess else {
            throw TimelineAssistantKeychainError.status(status)
        }
    }
}

enum TimelineAssistantKeychainError: Error, LocalizedError {
    case status(OSStatus)

    var errorDescription: String? {
        switch self {
        case .status(let status):
            return "Keychain status \(status)."
        }
    }
}
