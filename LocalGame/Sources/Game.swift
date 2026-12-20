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
  var due: Date?
  var created: Date?
  var period: String?
  var room: String?
  var learned: Bool?
  var roomID: String { room ?? Chore.library.first { $0.id == id }?.room ?? "overig" }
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
  var helper: Int?
  var request: Int?
  var kudos: Int?
  var finished: Date?
  func credits(_ id: Int) -> Bool { done && (person == id || helper == id) }
}

struct Home: Codable, Equatable {
  var floors = 1
  var extras: Set<String> = []
  var placements: [String: [Int]]?
  var depth: String?
  var house: Bool?
  static let rooms = [
    "keuken", "woonkamer", "hal", "toilet", "slaapkamer", "badkamer", "was", "zolder", "werkkamer",
    "kinderkamer",
  ]
  func levels(_ room: String) -> Set<Int> {
    if let chosen = placements?[room] { return Set(chosen.map { min($0, floors - 1) }) }
    switch room {
    case "keuken", "woonkamer", "hal", "toilet": return [0]
    case "slaapkamer", "badkamer": return [min(1, floors - 1)]
    case "was": return floors > 1 ? [floors - 1] : []
    case "zolder": return floors >= 3 ? [floors - 1] : []
    case "werkkamer": return floors == 4 ? [2] : []
    default: return []
    }
  }
  mutating func toggle(_ room: String, at floor: Int) {
    var set = levels(room)
    if !set.insert(floor).inserted { set.remove(floor) }
    if placements == nil { placements = [:] }
    placements?[room] = set.sorted()
  }
  func recommended(_ count: Int, _ rest: Int) -> Int {
    let rooms = Self.rooms.map { levels($0).count }.reduce(0, +)
    var work = 17 + Double(floors - 1) * 7.5 + Double(max(0, rooms - 4)) * 2
    let costs = [
      "dishwasher": -3.0, "cook": 4, "cat": 4, "dog": 6, "kids": 7, "office": 3, "plants": 1.5,
      "garden": 3, "balcony": 1.5,
    ]
    for key in extras { work += costs[key] ?? 0 }
    if house == false { work -= 3 }
    if extras.contains("cleaner") { work *= 0.6 }
    work *= depth == "basic" ? 0.72 : depth == "thorough" ? 1.22 : 1
    let average = work * 7 / Double(max(1, count) * max(1, 7 - rest))
    return [5, 10, 15, 20, 30].min { abs(Double($0) - average) < abs(Double($1) - average) } ?? 15
  }
  var starter: [Chore] {
    func has(_ room: String) -> Bool { !levels(room).isEmpty }
    let cleaner = extras.contains("cleaner")
    var ids: [String] = []
    if has("slaapkamer") { ids += ["s-bed-opmaken"] }
    if has("keuken") {
      ids += ["k-vuilnis", extras.contains("dishwasher") ? "k-vaatwasser-uit" : "k-afwas"]
    }
    if has("woonkamer") { ids += ["w-opruimen"] }
    if !cleaner {
      ids +=
        floors == 1
        ? ["v-zuig"]
        : Array(["v-zuig-beneden", "v-zuig-boven", "v-zuig-2", "v-zuig-3"].prefix(floors))
      if extras.contains("dog") { ids += ["p-haren"] }
    }
    if has("was") { ids += ["l-vouwen"] }
    if has("keuken") && extras.contains("cook") { ids += ["k-koelkast-check", "k-theedoeken"] }
    if has("werkkamer") || extras.contains("office") { ids += ["o-bureau"] }
    if has("kinderkamer") || extras.contains("kids") { ids += ["c-speelgoed"] }
    for (key, id) in [
      ("cat", "p-bak"), ("dog", "p-bakjes"), ("plants", "w-planten"), ("garden", "g-vegen"),
      ("balcony", "b-vegen"),
    ] where extras.contains(key) { ids.append(id) }
    if depth != "basic" {
      if has("badkamer") && !cleaner { ids.append("b-schoonmaken") }
      if has("toilet") && !cleaner { ids.append("t-wc") }
      if has("slaapkamer") { ids.append("s-bed") }
      if has("was") { ids.append("l-donker") }
      if house ?? (floors > 1 || extras.contains("garden")) { ids.append("g-container") }
    }
    if depth == "thorough" {
      if has("keuken") { ids.append("k-koelkast") }
      if has("woonkamer") && !cleaner { ids.append("w-ramen") }
      if has("was") { ids.append("l-wasmachine") }
    }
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
  // Optional fields keep pre-upgrade local saves readable.
  var palette: [Int: Int]?
  var sound: Bool?
  var haptics: Bool?
  var timerNotices: Bool?
  var paused: Int?
  var snoozeReason: String?
  var onArrival: Bool?
  var arrivalEnabled: Bool?
  var quietUntil: Date?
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
      .filter { $0.credits(person) }.reduce(0) { $0 + $1.chore.points }
  }
  var streak: Int {
    var date = day ?? Date()
    var count = 0
    for offset in 0...(history.count * 7 + 7) {
      let entries = offset == 0 ? mine : (history[stamp(date)] ?? []).filter { $0.person == player }
      if !entries.isEmpty && entries.allSatisfy(\.done) {
        count += 1
      } else if offset > 0 && !entries.isEmpty && !rest.contains(weekday(date)) {
        break
      }
      date = Calendar.current.date(byAdding: .day, value: -1, to: date)!
    }
    return count
  }
  mutating func refresh(_ now: Date = Date()) {
    guard started else { return }
    if let timer, timer <= now { self.timer = nil }
    if let snooze, snooze <= now { clearSnooze() }
    for i in chores.indices where chores[i].created == nil { chores[i].created = day ?? now }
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
    let last = completions(before: date)
    let week = calendar.date(byAdding: .day, value: -7, to: date)!
    var weights = people.indices.map { xp($0, since: week) }
    var used = people.indices.map { id in
      round.filter { $0.person == id }.reduce(0) { $0 + $1.chore.minutes }
    }
    for item in round where !item.done { weights[item.person] += item.chore.points }
    let ordered = chores.enumerated().compactMap { index, task -> (Int, Chore, Date)? in
      guard let due = dueDate(task, on: date, last: last[task.id]), due <= date else { return nil }
      return (index, task, due)
    }.sorted { $0.2 == $1.2 ? $0.0 < $1.0 : $0.2 < $1.2 }
    for (_, task, _) in ordered {
      if round.contains(where: { $0.chore.id == task.id }) { continue }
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
  mutating func postpone(_ item: Entry, days: Int = 1) {
    guard let day, let i = chores.firstIndex(where: { $0.id == item.chore.id }) else { return }
    chores[i].postponed = Calendar.current.date(byAdding: .day, value: days, to: day)
    round.removeAll { $0.id == item.id && !$0.done }
  }
  mutating func saveChore(_ source: Chore) {
    var task = source
    task.created = task.created ?? day ?? Date()
    if let i = chores.firstIndex(where: { $0.id == task.id }) {
      chores[i] = task
    } else {
      chores.append(task)
    }
    for i in round.indices where round[i].chore.id == task.id && !round[i].done {
      round[i].chore = task
      if let owner = task.owner { round[i].person = owner }
    }
    if (dueDates[task.id] ?? .distantFuture) > today {
      round.removeAll { $0.chore.id == task.id && !$0.done && !$0.bonus }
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
