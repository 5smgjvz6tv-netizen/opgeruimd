import Foundation

enum TransferError: Error { case invalid, incompatible, wrongFolder }

extension Game {
  func checked() throws -> Game {
    func person(_ index: Int?) -> Bool { index.map { people.indices.contains($0) } ?? true }
    func valid(_ task: Chore) -> Bool {
      (1...480).contains(task.minutes) && (1...3).contains(task.effort) && person(task.owner)
        && (0...3650).contains(task.interval) && task.weekdays.allSatisfy { (0...6).contains($0) }
        && !task.id.isEmpty && !task.nl.isEmpty && !task.en.isEmpty
    }
    guard home.placements?.values.allSatisfy({ $0.allSatisfy { (0...3).contains($0) } }) ?? true,
      (1...8).contains(people.count), person(player), (1...4).contains(home.floors),
      (1...240).contains(minutes), (0...23).contains(hour), (0...59).contains(minute),
      rest.allSatisfy({ (0...6).contains($0) }),
      palette?.values.allSatisfy({ (0...7).contains($0) }) ?? true,
      Set(chores.map(\.id)).count == chores.count, chores.allSatisfy(valid)
    else { throw TransferError.invalid }
    for items in Array(history.values) + [round] {
      guard Set(items.map(\.id)).count == items.count,
        Set(items.map { $0.chore.id }).count == items.count,
        items.allSatisfy({
          valid($0.chore) && person($0.person) && person($0.helper) && person($0.request)
            && person($0.kudos) && $0.helper != $0.person
        })
      else { throw TransferError.invalid }
    }
    return self
  }

  static func restore(_ data: Data) throws -> Game {
    guard data.count <= 25_000_000 else { throw TransferError.invalid }
    let decoder = JSONDecoder()
    if let game = try? decoder.decode(Game.self, from: data) { return try game.checked() }
    return try decoder.decode(WebExport.self, from: data).local().checked()
  }
}

private struct WebExport: Decodable {
  struct Profile: Decodable {
    let name: String
    let lang: String?
    let fallback_time: String?
    let user_id: String?
  }
  struct Layout: Decodable {
    let floors: [[String]]
    let homeType: String?
    let depth: String?
    let garden, balcony, dishwasher, cat, dog, plants, cooksOften, hasCleaner, workFromHome,
      youngKids: Bool?
  }
  struct Household: Decodable {
    let block_minutes: Int
    let rest_days: [Int]
    let home_layout: Layout?
  }
  struct TaskRow: Decodable {
    let id, title, recurrence: String
    let catalog_id, room, due_date, postponed_to, time_of_day: String?
    let minutes, effort: Int
    let interval_days: Int?
    let weekdays: [Int]?
    let archived: Bool
  }
  struct Item: Decodable {
    let task_id, date, status: String
    let minutes: Int
    let extra: Bool?
    let user_id, done_by, helper, done_at: String?
  }
  let profile: Profile
  let household: Household
  let tasks: [TaskRow]
  let rounds: [Item]
  func local() throws -> Game {
    var game = Game()
    game.people = [profile.name]
    if let lang = profile.lang, lang != "auto" { game.dutch = lang == "nl" }
    game.minutes = household.block_minutes
    game.rest = Set(household.rest_days)
    if let time = profile.fallback_time {
      let parts = time.split(separator: ":").compactMap { Int($0) }
      if parts.count >= 2 {
        game.hour = parts[0]
        game.minute = parts[1]
      }
    }
    if let layout = household.home_layout {
      game.home.floors = layout.floors.count
      game.home.depth = layout.depth
      game.home.house = layout.homeType == "house"
      game.home.placements = Dictionary(
        uniqueKeysWithValues: Home.rooms.map { room in
          (room, layout.floors.indices.filter { layout.floors[$0].contains(room) })
        })
      let flags: [String: Bool?] = [
        "garden": layout.garden, "balcony": layout.balcony, "dishwasher": layout.dishwasher,
        "cat": layout.cat, "dog": layout.dog, "plants": layout.plants, "cook": layout.cooksOften,
        "cleaner": layout.hasCleaner, "office": layout.workFromHome, "kids": layout.youngKids,
      ]
      game.home.extras = Set(flags.compactMap { $0.value == true ? $0.key : nil })
    }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"
    var lookup: [String: Chore] = [:]
    for row in tasks {
      let base = Chore.library.first { $0.id == row.catalog_id }
      let translated = row.title == base?.nl || row.title == base?.en
      let room = row.room ?? "overig"
      let task = Chore(
        id: base?.id ?? row.id, nl: translated ? base!.nl : row.title,
        en: translated ? base!.en : row.title,
        roomNL: Game.strings["room." + room]?[0] ?? room,
        roomEN: Game.strings["room." + room]?[1] ?? room,
        minutes: row.minutes, effort: row.effort,
        interval: row.recurrence == "once" ? 0 : row.interval_days ?? 7,
        weekdays: row.weekdays ?? [],
        postponed: row.postponed_to.flatMap { formatter.date(from: $0) },
        due: row.due_date.flatMap { formatter.date(from: $0) }, period: row.time_of_day, room: room)
      lookup[row.id] = task
      if !row.archived { game.chores.append(task) }
    }
    for item in rounds {
      if let uid = profile.user_id, item.status == "done", item.done_by != uid && item.helper != uid
      {
        continue
      }
      guard var chore = lookup[item.task_id], formatter.date(from: item.date) != nil else {
        continue
      }
      chore.minutes = item.minutes
      var entry = Entry(
        chore: chore, person: 0, done: item.status == "done", bonus: item.extra ?? false)
      entry.finished = item.done_at.flatMap { ISO8601DateFormatter().date(from: $0) }
      game.history[item.date, default: []].append(entry)
    }
    return game
  }
}
