import Foundation

struct Chore: Codable, Identifiable, Equatable {
  var id = UUID().uuidString
  var nl: String
  var en: String
  var roomNL: String
  var roomEN: String
  var minutes: Int
  var effort: Int
  var interval: Int
  var weekdays: [Int]
  var owner: Int?
  var postponed: Date?
  var points: Int { Int((Double(minutes) * [0, 0.75, 1, 1.5][effort]).rounded()) }
  static let library =
    (try? JSONDecoder().decode(
      [Chore].self,
      from: Data(contentsOf: Bundle.main.url(forResource: "Library", withExtension: "json")!)))
    ?? []
}

struct Entry: Codable, Identifiable, Equatable {
  var id = UUID()
  var chore: Chore
  var person: Int
  var done = false
  var bonus = false
}

struct Home: Codable, Equatable {
  var floors = 1
  var extras: Set<String> = []
  var starter: [Chore] {
    var ids = [
      "s-bed-opmaken", "k-vuilnis", extras.contains("dishwasher") ? "k-vaatwasser-uit" : "k-afwas",
      "w-opruimen", "s-bed",
    ]
    if !extras.contains("cleaner") {
      ids +=
        floors == 1
        ? ["v-zuig"]
        : Array(["v-zuig-beneden", "v-zuig-boven", "v-zuig-2", "v-zuig-3"].prefix(floors))
      ids += ["b-schoonmaken", "t-wc"]
      if extras.contains("dog") { ids.append("p-haren") }
    }
    if floors > 1 { ids += ["l-vouwen", "l-donker"] }
    let additions = [
      "cat": ["p-bak"], "dog": ["p-bakjes"], "plants": ["w-planten"], "garden": ["g-vegen"],
      "balcony": ["b-vegen"], "office": ["o-bureau"], "kids": ["c-speelgoed"],
      "cook": ["k-koelkast-check", "k-theedoeken"],
    ]
    for key in extras.sorted() { ids += additions[key] ?? [] }
    return ids.compactMap { id in Chore.library.first { $0.id == id } }
  }
}

struct Game: Codable, Equatable {
  var dutch = Locale.preferredLanguages.first?.hasPrefix("nl") == true
  var people: [String] = []
  var player = 0
  var home = Home()
  var minutes = 15
  var rest: Set<Int> = []
  var reminder = false
  var hour = 18
  var minute = 30
  var timer: Date?
  var snooze: Date?
  var chores: [Chore] = []
  var day: Date?
  var round: [Entry] = []
  var history: [String: [Entry]] = [:]
  var started: Bool { !people.isEmpty }
  var mine: [Entry] { round.filter { $0.person == player } }
  var done: [Entry] { mine.filter(\.done) }
  var complete: Bool { !mine.isEmpty && done.count == mine.count }
  func t(_ nl: String, _ en: String) -> String { dutch ? nl : en }
  func title(_ item: Chore) -> String { t(item.nl, item.en) }
  func weekday(_ date: Date) -> Int { (Calendar.current.component(.weekday, from: date) + 5) % 7 }
  func stamp(_ date: Date) -> String {
    let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
  }
  func xp(_ person: Int, since: Date? = nil) -> Int {
    let from = since.map(stamp) ?? ""
    return (history.filter { $0.key >= from }.values.flatMap { $0 } + round)
      .filter { $0.person == person && $0.done }.reduce(0) { $0 + $1.chore.points }
  }
  var streak: Int {
    var date = day ?? Date()
    var count = 0
    for offset in 0...(history.count * 7 + 7) {
      let entries = offset == 0 ? mine : (history[stamp(date)] ?? []).filter { $0.person == player }
      if !entries.isEmpty && entries.allSatisfy(\.done) {
        count += 1
      } else if offset > 0 && !rest.contains(weekday(date)) {
        break
      }
      date = Calendar.current.date(byAdding: .day, value: -1, to: date)!
    }
    return count
  }
  mutating func refresh(_ now: Date = Date()) {
    guard started else { return }
    if let timer, timer <= now { self.timer = nil }
    if let snooze, snooze <= now { self.snooze = nil }
    guard day.map(stamp) != stamp(now) else { return }
    if let day, !round.isEmpty { history[stamp(day)] = round }
    day = now
    round = history.removeValue(forKey: stamp(now)) ?? []
    fill()
  }
  mutating func fill() {
    guard let day, !rest.contains(weekday(day)), started else { return }
    let calendar = Calendar.current
    let date = calendar.startOfDay(for: day)
    var last: [String: String] = [:]
    for (key, entries) in history where key < stamp(day) {
      for entry in entries where entry.done {
        last[entry.chore.id] = max(last[entry.chore.id] ?? "", key)
      }
    }
    let week = calendar.date(byAdding: .day, value: -7, to: date)!
    var weights = people.indices.map { xp($0, since: week) }
    var used = people.indices.map { id in
      round.filter { $0.person == id }.reduce(0) { $0 + $1.chore.minutes }
    }
    let ordered = chores.enumerated().sorted {
      let a = last[$0.element.id] ?? ""
      let b = last[$1.element.id] ?? ""
      return a == b ? $0.offset < $1.offset : a < b
    }
    for (_, task) in ordered {
      if round.contains(where: { $0.chore.id == task.id }) { continue }
      if let later = task.postponed, calendar.startOfDay(for: later) > date { continue }
      if !task.weekdays.isEmpty {
        guard task.weekdays.contains(weekday(date)) else { continue }
      } else if let key = last[task.id] {
        guard task.interval > 0,
          key <= stamp(calendar.date(byAdding: .day, value: -task.interval, to: date)!)
        else { continue }
      }
      let candidates = people.indices.filter { id in
        (task.owner == nil || task.owner == id)
          && (used[id] == 0 || used[id] + task.minutes <= minutes + 2)
          && round.filter { $0.person == id }.count < 6
      }
      guard let person = candidates.min(by: { weights[$0] < weights[$1] }) else { continue }
      used[person] += task.minutes
      weights[person] += task.points
      round.append(Entry(chore: task, person: person))
    }
  }
  mutating func postpone(_ item: Entry) {
    guard let day, let i = chores.firstIndex(where: { $0.id == item.chore.id }) else { return }
    chores[i].postponed = Calendar.current.date(byAdding: .day, value: 1, to: day)
    round.removeAll { $0.id == item.id && !$0.done }
  }
  mutating func saveChore(_ task: Chore) {
    if let i = chores.firstIndex(where: { $0.id == task.id }) {
      chores[i] = task
    } else {
      chores.append(task)
    }
    for i in round.indices where round[i].chore.id == task.id && !round[i].done {
      round[i].chore = task
      if let owner = task.owner { round[i].person = owner }
    }
    fill()
  }
  mutating func rebuild() {
    round.removeAll { !$0.done }
    fill()
  }
  func write(to url: URL) throws {
    try JSONEncoder().encode(self).write(
      to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
  }
}
