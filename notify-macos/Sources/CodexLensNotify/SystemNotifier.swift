import Foundation
import CodexLensCore
import UserNotifications

final class SystemNotifier: NSObject, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
    }

    func requestAuthorization(_ completion: ((Bool) -> Void)? = nil) {
        center.requestAuthorization(options: [.alert, .badge]) { granted, _ in
            DispatchQueue.main.async { completion?(granted) }
        }
    }

    func authorizationStatus(_ completion: @escaping (String) -> Void) {
        center.getNotificationSettings { settings in
            let label: String
            switch settings.authorizationStatus {
            case .authorized: label = "已允许"
            case .denied: label = "已拒绝，需要到系统设置中打开"
            case .notDetermined: label = "尚未询问"
            case .provisional: label = "临时允许"
            case .ephemeral: label = "临时允许"
            @unknown default: label = "状态未知"
            }
            DispatchQueue.main.async { completion(label) }
        }
    }

    func send(_ notice: CompletionNotice) {
        let content = UNMutableNotificationContent()
        content.title = "回答已完成"
        let short = notice.threadTitle.count > 42 ? String(notice.threadTitle.prefix(42)) + "…" : notice.threadTitle
        content.body = "\(short)\n用时 \(LensFormat.durationCN(notice.durationMs)) · \(LensFormat.cost(notice.costCNY)) · \(LensFormat.compactTokens(notice.tokens)) tokens"
        // The app plays the user's chosen sound itself; nil here avoids a second system chime.
        content.sound = nil
        content.userInfo = ["thread_id": notice.threadID, "turn_id": notice.turnID]
        center.add(UNNotificationRequest(identifier: "codex-lens-\(UUID().uuidString)", content: content, trigger: nil))
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }
}
