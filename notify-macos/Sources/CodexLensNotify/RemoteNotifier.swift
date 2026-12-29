import Foundation
import CodexLensCore

enum RemotePushError: LocalizedError {
    case notConfigured
    case invalidEndpoint
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "还没有填写推送地址"
        case .invalidEndpoint: return "推送地址格式不正确"
        case let .http(code, body): return "推送服务返回 HTTP \(code)\(body.isEmpty ? "" : "：\(body.prefix(100))")”"
        }
    }
}

struct PhonePushConfiguration {
    let provider: String
    let barkURL: String
    let ntfyURL: String
    let ntfyToken: String

    init(provider: String, barkURL: String = "", ntfyURL: String = "", ntfyToken: String = "") {
        self.provider = provider
        self.barkURL = barkURL
        self.ntfyURL = ntfyURL
        self.ntfyToken = ntfyToken
    }

    init(settings: AppSettings) {
        provider = settings.remoteProvider
        barkURL = settings.barkURL
        ntfyURL = settings.ntfyURL
        ntfyToken = settings.ntfyToken
    }
}

final class RemoteNotifier {
    private let session: URLSession

    init(session: URLSession = .shared) { self.session = session }

    static func title(for notice: CompletionNotice) -> String { "Codex 回答已完成" }

    static func body(for notice: CompletionNotice) -> String {
        let title = notice.threadTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let shortTitle = title.count > 42 ? String(title.prefix(42)) + "…" : title
        return "\(shortTitle)\n用时 \(LensFormat.durationCN(notice.durationMs)) · \(LensFormat.cost(notice.costCNY)) · \(LensFormat.compactTokens(notice.tokens)) tokens"
    }

    func send(_ notice: CompletionNotice, configuration: PhonePushConfiguration, completion: @escaping (Result<Void, Error>) -> Void) {
        let request: URLRequest
        do {
            request = try Self.request(title: Self.title(for: notice), body: Self.body(for: notice), configuration: configuration)
        } catch {
            completion(.failure(error)); return
        }
        session.dataTask(with: request) { data, response, error in
            let finish: (Result<Void, Error>) -> Void = { result in DispatchQueue.main.async { completion(result) } }
            if let error { finish(.failure(error)); return }
            guard let http = response as? HTTPURLResponse else { finish(.failure(RemotePushError.invalidEndpoint)); return }
            let responseBody = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            if (200..<300).contains(http.statusCode) { finish(.success(())) }
            else { finish(.failure(RemotePushError.http(http.statusCode, responseBody))) }
        }.resume()
    }

    func sendTest(configuration: PhonePushConfiguration, completion: @escaping (Result<Void, Error>) -> Void) {
        let webhook = CompletionNotice(threadID: "test", threadTitle: "Codex Lens 推送测试", turnID: "test", costCNY: 0.0824, tokens: 12436, durationMs: 102000, completedAt: Date())
        send(webhook, configuration: configuration, completion: completion)
    }

    static func request(title: String, body: String, configuration: PhonePushConfiguration) throws -> URLRequest {
        if configuration.provider == "ntfy" {
            return try ntfyRequest(title: title, body: body, rawURL: configuration.ntfyURL, token: configuration.ntfyToken)
        }
        return try barkRequest(title: title, body: body, raw: configuration.barkURL)
    }

    // Accepts either a pasted Bark URL (https://api.day.app/<key>/...) or just the device key.
    private static func barkRequest(title: String, body: String, raw: String) throws -> URLRequest {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { throw RemotePushError.notConfigured }
        var base = URL(string: "https://api.day.app")!
        var key = value
        if let parsed = URL(string: value), let scheme = parsed.scheme, let host = parsed.host {
            let pieces = parsed.path.split(separator: "/").map(String.init)
            guard let first = pieces.first, !first.isEmpty else { throw RemotePushError.invalidEndpoint }
            key = first
            var components = URLComponents(); components.scheme = scheme; components.host = host; components.port = parsed.port
            guard let root = components.url else { throw RemotePushError.invalidEndpoint }
            base = root
        }
        guard let url = URL(string: base.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/push") else { throw RemotePushError.invalidEndpoint }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 12
        request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "device_key": key,
            "title": title,
            "body": body,
            "sound": "alarm",
            "group": "Codex Lens",
            "badge": 1,
            "level": "timeSensitive"
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        return request
    }

    private static func ntfyRequest(title: String, body: String, rawURL: String, token: String) throws -> URLRequest {
        let value = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { throw RemotePushError.notConfigured }
        guard let url = URL(string: value), let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http", url.host != nil else { throw RemotePushError.invalidEndpoint }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 12
        request.httpBody = Data(body.utf8)
        request.setValue(title, forHTTPHeaderField: "Title")
        request.setValue("high", forHTTPHeaderField: "Priority")
        request.setValue("bell", forHTTPHeaderField: "Tags")
        request.setValue("text/plain; charset=utf-8", forHTTPHeaderField: "Content-Type")
        let token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if !token.isEmpty { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        return request
    }
}
