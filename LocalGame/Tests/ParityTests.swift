import XCTest

@testable import LocalGame

final class ParityTests: XCTestCase {
  func sample() -> Game {
    var g = Game()
    g.people = ["Sam", "Alex"]
    g.chores = Array(Chore.library.prefix(2))
    g.refresh()
    g.round = g.chores.enumerated().map { Entry(chore: $1, person: $0) }
    return g
  }
  func testSharedCreditAndUndo() {
    var g = sample()
    for _ in 0..<2 { g.log(g.chores[0], at: Date(), minutes: 10, helper: 1) }
    XCTAssertEqual(g.allDone.count, 1)
    XCTAssertEqual(g.xp(0), g.xp(1))
    XCTAssertEqual(g.badges.first?.count, 1)
    g.player = 1
    g.cheer(g.round[0])
    XCTAssertEqual(g.round[0].kudos, 1)
    g.toggle(g.round[0].id)
    XCTAssertNil(g.round[0].kudos)
    XCTAssertEqual(g.xp(1), 0)
  }
  func testExchange() {
    var g = sample()
    g.round[0].request = 1
    let id = g.round[0].id
    g.answer(id, accept: true)
    XCTAssertEqual(g.round[0].person, 0)
    g.player = 1
    g.answer(id, accept: true)
    XCTAssertEqual(g.round[0].person, 1)
    XCTAssertNil(g.round[0].request)
  }
  func testEarlyWeeklyCompletion() {
    let g = sample()
    var c = g.chores[0]
    c.created = g.add(-10, to: g.today)
    c.weekdays = [g.weekday(g.today)]
    XCTAssertEqual(g.dueDate(c, on: g.today, last: g.add(-2, to: g.today)), g.add(7, to: g.today))
    XCTAssertEqual(g.dueDate(c, on: g.today, last: g.add(-5, to: g.today)), g.today)
  }
  func testFloorSelection() {
    var home = Home()
    home.floors = 4
    home.toggle("keuken", at: 3)
    home.floors = 1
    XCTAssertEqual(home.levels("keuken"), [0])
    home.floors = 4
    XCTAssertEqual(home.levels("keuken"), [0, 3])
  }
  func testLocalRestore() throws {
    var g = sample()
    XCTAssertEqual(try Game.restore(JSONEncoder().encode(g)), g)
    g.round[0].person = 9
    XCTAssertThrowsError(try Game.restore(JSONEncoder().encode(g)))
    g = sample()
    g.chores.append(g.chores[0])
    XCTAssertThrowsError(try Game.restore(JSONEncoder().encode(g)))
  }
  func testWebImport() throws {
    let source =
      #"{"profile":{"name":"Sam","lang":"en","user_id":"a","fallback_time":"12:30"},"household":{"block_minutes":20,"rest_days":[1],"home_layout":{"floors":[["keuken"],["slaapkamer"]],"cat":true}},"tasks":[{"id":"x","title":"Mop","recurrence":"once","minutes":10,"effort":2,"archived":false}],"rounds":[{"task_id":"x","date":"2025-01-02","status":"done","minutes":10,"done_by":"b","helper":"a"},{"task_id":"x","date":"2025-01-01","status":"done","minutes":10,"done_by":"b"}]}"#
    let g = try Game.restore(Data(source.utf8))
    XCTAssertEqual(g.xp(0), 10)
    XCTAssertEqual(g.home.levels("slaapkamer"), [1])
    XCTAssertEqual(g.hour, 12)
    XCTAssertFalse(g.reminder)
  }
  func testTwoDevices() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    var a = sample()
    let device = UUID()
    let initial = try FolderIO.access(folder, local: SharedHome(a), device: device, create: true)
    var b = try initial.applying(to: Game())
    b.player = 1
    b.reminder = true
    a.toggle(a.round[0].id)
    b.toggle(b.round[1].id)
    func update(_ g: Game, _ id: UUID) throws -> SharedHome {
      try FolderIO.access(
        folder,
        local: SharedHome(
          g, household: initial.household, previous: initial, now: Date().addingTimeInterval(1)),
        device: id, create: false)
    }
    _ = try update(a, device)
    let merged = try update(b, UUID())
    let result = try merged.applying(to: b)
    XCTAssertTrue(result.round.allSatisfy(\.done))
    XCTAssertTrue(result.reminder)
    XCTAssertEqual(result.player, 1)
    XCTAssertThrowsError(
      try FolderIO.access(folder, local: SharedHome(a), device: UUID(), create: false))
    XCTAssertThrowsError(
      try FolderIO.access(folder, local: SharedHome(a), device: UUID(), create: true))
  }
  func testDeletedTaskDoesNotReturn() throws {
    var g = sample()
    var old = SharedHome(g)
    g.chores.removeFirst()
    g.round.removeFirst()
    let updated = SharedHome(
      g, household: old.household, previous: old, now: Date().addingTimeInterval(2))
    try old.merge(updated)
    XCTAssertEqual(old.chores.count, 1)
    XCTAssertEqual(old.entries.count, 1)
  }
}
