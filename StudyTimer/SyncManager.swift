import Foundation
import Observation

@MainActor
@Observable
final class SyncManager {
    enum Status: Equatable {
        case off
        case idle
        case syncing
        case synced(String)
        case error(String)

        var label: String {
            switch self {
            case .off: return "Local"
            case .idle: return "Connected"
            case .syncing: return "Syncing..."
            case .synced(let t): return "Synced \(t)"
            case .error(let msg): return msg
            }
        }
    }

    private struct Credentials: Codable {
        var token: String
        var gistId: String
    }

    private struct GistResponse: Codable {
        let id: String
        let files: [String: GistFile]?
    }

    private struct GistFile: Codable {
        let content: String?
        let truncated: Bool?
        let raw_url: String?
    }

    static let gistFileName = "study_timer_data.json"
    static let gistDescription = "StudyTimer Cloud Sync"

    var token: String = ""
    var gistId: String = ""
    var status: Status = .off

    var isConnected: Bool { !token.isEmpty }

    private let storage: StorageManager
    private let credsURL: URL
    private var syncInFlight = false
    private var debounceTask: Task<Void, Never>?

    init(storage: StorageManager) {
        self.storage = storage
        let docsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.credsURL = docsURL.appendingPathComponent(".study_timer_sync.json")
        loadCredentials()

        self.storage.onDataChanged = { [weak self] in
            Task { @MainActor [weak self] in
                self?.scheduleAutoSync()
            }
        }
    }

    func connect(token rawToken: String) async {
        let cleaned = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        token = cleaned
        saveCredentials()
        await syncNow(pushAfterMerge: true)
    }

    func disconnect() {
        debounceTask?.cancel()
        token = ""
        gistId = ""
        status = .off
        try? FileManager.default.removeItem(at: credsURL)
    }

    func scheduleAutoSync() {
        guard isConnected else { return }
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            guard !Task.isCancelled else { return }
            await self?.syncNow(pushAfterMerge: true)
        }
    }

    func syncNow(pushAfterMerge: Bool = true) async {
        guard isConnected, !syncInFlight else { return }
        syncInFlight = true
        status = .syncing
        defer { syncInFlight = false }

        do {
            let gist = try await findOrCreateGist()
            if let file = gist.files?[Self.gistFileName] {
                let rawContent: String?
                if file.truncated == true, let rawURLString = file.raw_url, let rawURL = URL(string: rawURLString) {
                    let (rawData, _) = try await URLSession.shared.data(from: rawURL)
                    rawContent = String(data: rawData, encoding: .utf8)
                } else {
                    rawContent = file.content
                }

                if let text = rawContent,
                   !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   let data = text.data(using: .utf8),
                   let remotePayload = try? JSONDecoder().decode(StudyBackupPayload.self, from: data) {
                    storage.mergeRemotePayload(remotePayload)
                }
            }

            if pushAfterMerge {
                try await uploadToGist(id: gist.id)
            }

            let timeLabel = Date().formatted(.dateTime.hour().minute())
            status = .synced(timeLabel)
        } catch {
            status = .error("Sync error")
        }
    }

    // MARK: - GitHub Gist REST API

    private func makeRequest(url: URL, method: String = "GET", body: Data? = nil) -> URLRequest {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = body
        req.timeoutInterval = 20
        return req
    }

    private func findOrCreateGist() async throws -> GistResponse {
        if !gistId.isEmpty, let url = URL(string: "https://api.github.com/gists/\(gistId)") {
            let (data, resp) = try await URLSession.shared.data(for: makeRequest(url: url))
            if let http = resp as? HTTPURLResponse {
                if (200...299).contains(http.statusCode) {
                    return try JSONDecoder().decode(GistResponse.self, from: data)
                }
                if http.statusCode == 401 || http.statusCode == 403 {
                    throw URLError(.userAuthenticationRequired)
                }
            }
        }

        // Search existing gists for study_timer_data.json
        guard let listURL = URL(string: "https://api.github.com/gists?per_page=100") else {
            throw URLError(.badURL)
        }
        let (listData, listResp) = try await URLSession.shared.data(for: makeRequest(url: listURL))
        guard let listHTTP = listResp as? HTTPURLResponse, (200...299).contains(listHTTP.statusCode) else {
            throw URLError(.userAuthenticationRequired)
        }
        let gists = try JSONDecoder().decode([GistResponse].self, from: listData)
        if let existing = gists.first(where: { $0.files?[Self.gistFileName] != nil }),
           let fullURL = URL(string: "https://api.github.com/gists/\(existing.id)") {
            gistId = existing.id
            saveCredentials()
            let (fullData, fullResp) = try await URLSession.shared.data(for: makeRequest(url: fullURL))
            guard let fullHTTP = fullResp as? HTTPURLResponse, (200...299).contains(fullHTTP.statusCode) else {
                throw URLError(.badServerResponse)
            }
            return try JSONDecoder().decode(GistResponse.self, from: fullData)
        }

        // Create a new private Gist
        guard let createURL = URL(string: "https://api.github.com/gists") else {
            throw URLError(.badURL)
        }
        let jsonText = String(data: storage.makeSyncPayloadData(), encoding: .utf8) ?? "{}"
        let payload: [String: Any] = [
            "description": Self.gistDescription,
            "public": false,
            "files": [
                Self.gistFileName: ["content": jsonText]
            ]
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        let (createData, createResp) = try await URLSession.shared.data(for: makeRequest(url: createURL, method: "POST", body: body))
        guard let createHTTP = createResp as? HTTPURLResponse, (200...299).contains(createHTTP.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let created = try JSONDecoder().decode(GistResponse.self, from: createData)
        gistId = created.id
        saveCredentials()
        return created
    }

    private func uploadToGist(id: String) async throws {
        guard let url = URL(string: "https://api.github.com/gists/\(id)") else {
            throw URLError(.badURL)
        }
        let jsonText = String(data: storage.makeSyncPayloadData(), encoding: .utf8) ?? "{}"
        let payload: [String: Any] = [
            "description": Self.gistDescription,
            "files": [
                Self.gistFileName: ["content": jsonText]
            ]
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        let (_, resp) = try await URLSession.shared.data(for: makeRequest(url: url, method: "PATCH", body: body))
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
    }

    // MARK: - Local Credential Storage (in Documents/)

    private func loadCredentials() {
        guard let data = try? Data(contentsOf: credsURL),
              let creds = try? JSONDecoder().decode(Credentials.self, from: data) else {
            status = .off
            return
        }
        token = creds.token
        gistId = creds.gistId
        status = token.isEmpty ? .off : .idle
    }

    private func saveCredentials() {
        let creds = Credentials(token: token, gistId: gistId)
        if let data = try? JSONEncoder().encode(creds) {
            try? data.write(to: credsURL, options: .atomic)
        }
    }
}
