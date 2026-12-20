import UserNotifications
import XCTest

@testable import LocalGame

final class LocalTests: XCTestCase {
  let now = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
  func sample() -> Game {
    var g = Game()
    g.people = ["Sam", "Alex"]
    g.chores = g.home.starter
    g.refresh(now)
    return g
  }
  func testLibrary() {
    XCTAssertEqual(Chore.library.count, 107)
    XCTAssertEqual(Set(Chore.library.map(\.id)).count, 107)
    XCTAssertTrue(Chore.library.allSatisfy { !$0.nl.isEmpty && !$0.en.isEmpty && $0.points > 0 })
  }
  func testHome() {
    var h = Home()
    h.extras = ["cat", "cleaner", "dishwasher"]
    XCTAssertTrue(h.starter.contains { $0.id == "p-bak" })
    XCTAssertFalse(h.starter.contains { $0.id.hasPrefix("v-zuig") })
    XCTAssertTrue(h.starter.contains { $0.id == "k-vaatwasser-uit" })
    h.floors = 4
    h.extras.remove("cleaner")
    XCTAssertEqual(h.starter.filter { $0.id.hasPrefix("v-zuig") }.count, 4)
  }
  func testFairRound() {
    var g = sample()
    XCTAssertEqual(Set(g.round.map(\.person)), [0, 1])
    let ids = g.round.map(\.id)
    g.refresh(now.addingTimeInterval(10))
    XCTAssertEqual(ids, g.round.map(\.id))
    XCTAssertEqual(Set(g.round.map { $0.chore.id }).count, g.round.count)
  }
  func testXPAndHistory() throws {
    var g = sample()
    g.round[0].done = true
    let first = g.round[0]
    XCTAssertEqual(g.xp(first.person), first.chore.points)
    g.refresh(now.addingTimeInterval(86400))
    XCTAssertEqual(g.xp(first.person), first.chore.points)
    XCTAssertEqual(g.history.count, 1)
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    try g.write(to: url)
    XCTAssertEqual(try JSONDecoder().decode(Game.self, from: Data(contentsOf: url)), g)
  }
  func testRestDayAndPostpone() {
    var g = sample()
    let item = g.round[0]
    g.postpone(item)
    g.fill()
    XCTAssertFalse(g.round.contains { $0.chore.id == item.chore.id })
    g.rest = [1]
    g.refresh(now.addingTimeInterval(86400))
    XCTAssertTrue(g.round.isEmpty)
  }
  func testOnceAndUndo() {
    var g = Game()
    g.people = ["Alex"]
    var chore = Chore.library[0]
    chore.interval = 0
    chore.weekdays = []
    g.chores = [chore]
    g.refresh(now)
    g.round[0].done = true
    XCTAssertTrue(g.complete)
    g.round[0].done = false
    XCTAssertEqual(g.xp(0), 0)
    g.round[0].done = true
    g.refresh(now.addingTimeInterval(86400))
    XCTAssertTrue(g.round.isEmpty)
  }
  func testRecurringReminderAndTimer() {
    var g = sample()
    g.rest = [5, 6]
    g.reminder = true
    g.timer = now.addingTimeInterval(900)
    g.snooze = now.addingTimeInterval(3600)
    let requests = Schedule(g).requests(now: now)
    let weekly = requests.compactMap { $0.trigger as? UNCalendarNotificationTrigger }
    XCTAssertEqual(weekly.map { $0.dateComponents.weekday! }, [2, 3, 4, 5, 6])
    XCTAssertTrue(
      weekly.allSatisfy {
        $0.repeats && $0.dateComponents.hour == 18 && $0.dateComponents.minute == 30
      })
    XCTAssertEqual(requests.count, 7)
    XCTAssertTrue(requests.allSatisfy { $0.content.title == "Milo" })
    g.reminder = false
    XCTAssertEqual(Schedule(g).requests(now: now.addingTimeInterval(901)).count, 1)
    XCTAssertTrue(Schedule(g).requests(now: now.addingTimeInterval(3601)).isEmpty)
    XCTAssertTrue(Schedule(Game()).requests().isEmpty)
  }
}
