import UIKit
import UserNotifications

final class Delegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return true
  }
  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .sound])
  }
}

struct Schedule: Equatable {
  let dutch: Bool
  let weekdays: [Int]
  let hour: Int
  let minute: Int
  let timer: Date?
  let snooze: Date?
  init(_ game: Game) {
    dutch = game.dutch
    weekdays =
      game.started && game.reminder
      ? (0..<7).filter { !game.rest.contains($0) }.map { ($0 + 1) % 7 + 1 } : []
    hour = game.hour
    minute = game.minute
    timer = game.timerNotices == false ? nil : game.timer
    snooze = game.snooze
  }
  func requests(now: Date = Date()) -> [UNNotificationRequest] {
    func request(_ id: String, _ text: String, _ trigger: UNNotificationTrigger)
      -> UNNotificationRequest
    {
      let content = UNMutableNotificationContent()
      content.title = "Milo"
      content.body = text
      content.sound = .default
      return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }
    var list = weekdays.map { weekday in
      request(
        "day-\(weekday)", dutch ? "Zin in je opruimronde?" : "Ready for your daily round?",
        UNCalendarNotificationTrigger(
          dateMatching: DateComponents(hour: hour, minute: minute, weekday: weekday), repeats: true)
      )
    }
    if let timer, timer > now {
      list.append(
        request(
          "timer",
          dutch ? "Tijd is om! Vink af wat gelukt is." : "Time’s up! Tick off what you finished.",
          UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, timer.timeIntervalSince(now)), repeats: false)))
    }
    if let snooze, snooze > now {
      list.append(
        request(
          "later", dutch ? "Nu tijd voor een rondje?" : "Got time for a round now?",
          UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, snooze.timeIntervalSince(now)), repeats: false)))
    }
    return list
  }
}

@MainActor final class Alerts: ObservableObject {
  @Published var blocked = false
  @Published var failed = false
  private var revision = 0
  private var latest = Schedule(Game())
  func update(_ schedule: Schedule, ask: Bool = false) async {
    latest = schedule
    let center = UNUserNotificationCenter.current()
    do {
      if ask { _ = try await center.requestAuthorization(options: [.alert, .sound]) }
      revision += 1
      let current = revision
      let settings = await center.notificationSettings()
      guard current == revision else { return }
      blocked = settings.authorizationStatus == .denied
      failed = false
      let requests = latest.requests()
      let ids = (1...7).map { "day-\($0)" } + ["timer", "later"]
      center.removePendingNotificationRequests(
        withIdentifiers: ids.filter { id in !requests.contains { $0.identifier == id } })
      guard !blocked && settings.authorizationStatus != .notDetermined else { return }
      for request in requests {
        guard current == revision else { return }
        try await center.add(request)
      }
    } catch { failed = true }
  }
}
