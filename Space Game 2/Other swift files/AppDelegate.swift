import UIKit
import UserNotifications

@main
final class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        guard notification.request.identifier == BoostReminder.identifier else { return [] }
        return await MainActor.run {
            let progress = GameProgress.load()
            let now = progress.gameDate()
            return progress.canBoost(at: now) ? [.banner, .list, .sound] : []
        }
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = GameViewController()
        self.window = window
        window.makeKeyAndVisible()
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        (window?.rootViewController as? GameViewController)?.resume()
    }
}

enum BoostReminder {
    static let identifier = "Speed Boost"
    private static let legacyIdentifier = "Speed Boost.Dev"

    static func schedule(for progress: GameProgress) {
        let center = UNUserNotificationCenter.current()
        let now = Date()
        center.removePendingNotificationRequests(withIdentifiers: [legacyIdentifier])
        center.removeDeliveredNotifications(withIdentifiers: [legacyIdentifier])
        if !progress.canBoost(at: progress.gameDate(at: now)) {
            center.removeDeliveredNotifications(withIdentifiers: [identifier])
        }
        guard let next = progress.nextBoostReminder(after: now) else {
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            return
        }
        center.scheduleNotification(identifier, title: "You have an available speed boost!", after: next.timeIntervalSince(now))
    }
}

extension UNUserNotificationCenter {
    func scheduleNotification(_ identifier: String, title: String, after interval: TimeInterval) {
        guard interval > 0 else { return }

        let content = UNMutableNotificationContent()
        content.title = title
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }
}
