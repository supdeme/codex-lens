import XCTest
@testable import CodexLensNotify

final class RemoteNotifierTests: XCTestCase {
    func testBarkRequestAcceptsPastedURL() throws {
        let config = PhonePushConfiguration(provider: "bark", barkURL: "https://api.day.app/abc123/hello/world")
        let req = try RemoteNotifier.request(title: "Codex 回答已完成", body: "time · cost", configuration: config)
        XCTAssertEqual(req.url?.absoluteString, "https://api.day.app/push")
        XCTAssertEqual(req.httpMethod, "POST")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(req.httpBody)) as? [String: Any])
        XCTAssertEqual(json["device_key"] as? String, "abc123")
        XCTAssertEqual(json["title"] as? String, "Codex 回答已完成")
        XCTAssertEqual(json["level"] as? String, "timeSensitive")
    }

    func testNtfyRequestUsesHeadersAndToken() throws {
        let config = PhonePushConfiguration(provider: "ntfy", ntfyURL: "https://ntfy.sh/my-topic", ntfyToken: "tk_test")
        let req = try RemoteNotifier.request(title: "Done", body: "Body", configuration: config)
        XCTAssertEqual(req.url?.absoluteString, "https://ntfy.sh/my-topic")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Title"), "Done")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Authorization"), "Bearer tk_test")
        XCTAssertEqual(String(data: try XCTUnwrap(req.httpBody), encoding: .utf8), "Body")
    }
}
