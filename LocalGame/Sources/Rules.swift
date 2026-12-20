import Foundation

struct Goal: Identifiable {
  let id: String
  let icon: String
  let count: Int
  let target: Int
  init(_ id: String, _ icon: String, _ count: Int, _ target: Int) {
    self.id = id
    self.icon = icon
    self.count = min(count, target)
    self.target = target
  }
}

extension Game {
  static let strings: [String: [String]] = {
    guard let url = Bundle.main.url(forResource: "Copy", withExtension: "json"),
      let data = try? Data(contentsOf: url),
      let copy = try? JSONDecoder().decode([String: [String]].self, from: data)
    else { return [:] }
    return copy
  }()
  func text(_ key: String) -> String { Self.strings[key]?[dutch ? 0 : 1] ?? key }
  var today: Date { Calendar.current.startOfDay(for: day ?? Date()) }
  func add(_ n: Int, to date: Date) -> Date {
    Calendar.current.date(byAdding: .day, value: n, to: date)!
  }
  var monday: Date { add(-weekday(today), to: today) }
  func entries(_ date: Date) -> [Entry] {
    stamp(date) == stamp(today) ? round : history[stamp(date)] ?? []
  }
  func completions(before date: Date, includeToday: Bool = false) -> [String: Date] {
    var last: [String: Date] = [:]
    let end = stamp(date)
    let formatter = DateFormatter()
    formatter.calendar = Calendar.current
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"
    for (key, items) in history where key < end {
      guard let when = formatter.date(from: key) else { continue }
      for item in items where item.done {
        last[item.chore.id] = max(last[item.chore.id] ?? when, when)
      }
    }
    if includeToday { for item in round where item.done { last[item.chore.id] = today } }
    return last
  }
  func dueDate(_ task: Chore, on date: Date, last: Date?) -> Date? {
    let cal = Calendar.current
    let start = cal.startOfDay(for: task.created ?? date)
    let later = task.postponed.map { cal.startOfDay(for: $0) }
    var next: Date
    if !task.weekdays.isEmpty {
      let base = max(start, add(-6, to: date))
      let dates = (0...20).map { add($0, to: base) }.filter { task.weekdays.contains(weekday($0)) }
      let latest = dates.last(where: { $0 <= date })
      guard
        let scheduled = dates.first(where: { candidate in
          if let latest, candidate < latest { return false }
          guard let last else { return true }
          let gap = (1...7).first { task.weekdays.contains(weekday(add(-$0, to: candidate))) } ?? 7
          return last < add(-max(1, gap / 2), to: candidate)
        })
      else { return nil }
      next = scheduled
    } else if task.interval == 0 {
      guard last == nil else { return nil }
      next = cal.startOfDay(for: task.due ?? start)
    } else {
      next = last.map { add(task.interval, to: $0) } ?? start
    }
    if let later, last == nil || last! < later { next = max(next, later) }
    return next
  }
  var dueDates: [String: Date] {
    let last = completions(before: today, includeToday: true)
    var result: [String: Date] = [:]
    for task in chores { result[task.id] = dueDate(task, on: today, last: last[task.id]) }
    return result
  }
  var adaptiveMinutes: Int? {
    guard history.count >= 4 else { return nil }
    let late = dueDates.values.filter { $0 < today }.count
    if late >= 3 && minutes < 30 { return min(minutes + 5, 30) }
    if late == 0 && streak >= 5 && minutes > 10 { return max(minutes - 5, 10) }
    return nil
  }
  var allDone: [Entry] { (history.values.flatMap { $0 } + round).filter { $0.credits(player) } }
  func week(_ offset: Int = 0) -> [Entry] {
    (0..<7).flatMap { entries(add($0 + 7 * offset, to: monday)) }.filter(\.done)
  }
  func level(_ person: Int) -> Int { Int((1 + sqrt(1 + 8 * Double(xp(person)) / 50)) / 2) }
  func rank(_ person: Int) -> String {
    let names = text("level.titles").split(separator: ",")
    return String(names[min(level(person), names.count) - 1])
  }
  var challenge: Goal {
    let items = week().filter { $0.credits(player) }
    let rings = (0...6).filter { offset in
      let tasks = entries(add(offset, to: monday))
      return !tasks.isEmpty && tasks.allSatisfy(\.done)
    }.count
    let index = Int(add(0, to: monday).addingTimeInterval(43200).timeIntervalSince1970 / 604800) % 6
    return [
      Goal("ch.ring", "circle.circle", rings, 5),
      Goal(
        "ch.bath", "shower",
        items.filter { ["badkamer", "toilet"].contains($0.chore.roomID) }.count, 3),
      Goal("ch.heavy", "dumbbell", items.filter { $0.chore.effort == 3 }.count, 3),
      Goal("ch.kitchen", "fork.knife", items.filter { $0.chore.roomID == "keuken" }.count, 5),
      Goal("ch.bonus", "star", items.filter { $0.bonus && $0.person == player }.count, 3),
      Goal("ch.hour", "hourglass", items.reduce(0) { $0 + $1.chore.minutes }, 60),
    ][max(0, index)]
  }
  var badges: [Goal] {
    let mine = allDone
    let active = (0..<7).filter { i in entries(add(-i, to: today)).contains { $0.credits(player) } }
      .count
    var goals = [
      Goal("b.first", "checkmark.circle", mine.count, 1), Goal("b.week", "flame", active, 7),
      Goal("b.heavy", "dumbbell", mine.filter { $0.chore.effort == 3 }.count, 5),
      Goal("b.laundry", "washer", mine.filter { $0.chore.roomID == "was" }.count, 10),
      Goal("b.self", "star", mine.filter { $0.bonus && $0.person == player }.count, 5),
      Goal(
        "b.hour", "hourglass",
        week().filter { $0.credits(player) }.reduce(0) { $0 + $1.chore.minutes }, 60),
      Goal("b.level5", "crown", level(player), 5),
    ]
    if people.count > 1 {
      goals += [
        Goal("b.team", "person.2", mine.filter { $0.helper != nil }.count, 5),
        Goal(
          "b.kudos", "hands.clap", mine.filter { $0.kudos != nil && $0.person == player }.count, 5),
      ]
    }
    return goals
  }
  mutating func clearSnooze() {
    snooze = nil
    snoozeReason = nil
    onArrival = nil
    quietUntil = nil
  }
  mutating func toggle(_ id: UUID) {
    guard let i = round.firstIndex(where: { $0.id == id }) else { return }
    round[i].done.toggle()
    round[i].request = nil
    round[i].finished = round[i].done ? Date() : nil
    if !round[i].done {
      round[i].helper = nil
      round[i].kudos = nil
    }
    if complete {
      timer = nil
      paused = nil
      clearSnooze()
    }
  }
  mutating func answer(_ id: UUID, accept: Bool) {
    guard let i = round.firstIndex(where: { $0.id == id && !$0.done && $0.request == player })
    else { return }
    if accept { round[i].person = player }
    round[i].request = nil
  }
  mutating func cheer(_ entry: Entry) {
    guard entry.done, entry.person != player, entry.kudos == nil else { return }
    if let i = round.firstIndex(where: { $0.id == entry.id }) {
      round[i].kudos = player
      return
    }
    for key in history.keys {
      if let i = history[key]?.firstIndex(where: { $0.id == entry.id }) {
        history[key]?[i].kudos = player
        return
      }
    }
  }
  mutating func log(_ task: Chore, at date: Date, minutes: Int, helper: Int?) {
    guard date <= Date(), minutes > 0 else { return }
    var list = entries(date)
    var actual = task
    actual.minutes = minutes
    var entry = Entry(chore: actual, person: player, done: true, bonus: true)
    entry.helper = helper == player ? nil : helper
    entry.finished = date
    if let i = list.firstIndex(where: { $0.chore.id == task.id }) {
      entry.id = list[i].id
      entry.bonus = list[i].bonus
      list[i] = entry
    } else {
      list.append(entry)
    }
    if !chores.contains(where: { $0.id == task.id }) { chores.append(task) }
    if stamp(date) == stamp(today) {
      round = list
    } else {
      history[stamp(date)] = list
      if (dueDates[task.id] ?? .distantFuture) > today {
        round.removeAll { $0.chore.id == task.id && !$0.done }
      }
    }
    if complete {
      timer = nil
      paused = nil
      clearSnooze()
    }
  }
}
