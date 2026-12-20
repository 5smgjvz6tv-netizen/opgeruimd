import SwiftUI

let roomKeys = Home.rooms + ["boven", "beneden", "huisdier", "tuin", "balkon", "auto", "overig"]
extension Game {
  func dayName(_ i: Int) -> String {
    (dutch
      ? ["Ma", "Di", "Wo", "Do", "Vr", "Za", "Zo"] : ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"])[i]
  }
  func describe(_ task: Chore, _ due: Date?) -> String {
    let repeatText =
      !task.weekdays.isEmpty
      ? task.weekdays.sorted().map(dayName).joined(separator: " · ")
      : task.interval == 0
        ? t("Eenmalig", "Once")
        : task.interval == 1
          ? t("Dagelijks", "Daily")
          : t("Elke \(task.interval) dagen", "Every \(task.interval) days")
    guard let due else { return t("Klaar", "Done") }
    let days = Calendar.current.dateComponents([.day], from: due, to: today).day ?? 0
    let when =
      days > 0
      ? t("\(days) d te laat", "\(days)d overdue")
      : days == 0
        ? t("Vandaag", "Today")
        : due.formatted(
          .dateTime.day().month().locale(Locale(identifier: dutch ? "nl_NL" : "en_GB")))
    return repeatText + " · " + when
  }
}
struct Tasks: View {
  func inGroup(_ c: Chore, _ dates: [String: Date]) -> Bool {
    switch group {
    case 0...6: return c.weekdays.contains(group)
    case 7: return c.weekdays.isEmpty && c.interval > 0
    case 8: return c.weekdays.isEmpty && c.interval == 0
    case 9: return (dates[c.id] ?? .distantFuture) < game.today
    default: return true
    }
  }
  @Binding var game: Game
  @State private var search = ""
  @State private var filter = ""
  @State private var group = -1
  @State private var logged: Chore?
  @State private var chosen = Set<String>()
  @State private var editor: Chore?
  func matches(_ c: Chore) -> Bool {
    guard filter.isEmpty || c.roomID == filter else { return false }
    return search.isEmpty
      || [c.nl, c.en, c.roomNL, c.roomEN, game.text("room." + c.roomID)].contains {
        $0.localizedCaseInsensitiveContains(search)
      }
  }
  var body: some View {
    NavigationStack {
      List {
        let dates = game.dueDates
        Section {
          Picker(game.t("Kamer", "Room"), selection: $filter) {
            Text(game.t("Alle kamers", "All rooms")).tag("")
            ForEach(roomKeys, id: \.self) { Text(game.text("room." + $0)).tag($0) }
          }
          Picker(game.t("Planning", "Schedule"), selection: $group) {
            Text(game.t("Alles", "All")).tag(-1)
            Text(game.t("Te laat", "Overdue")).tag(9)
            Text(game.t("Eenmalig", "Once")).tag(8)
            Text(game.t("Terugkerend", "Recurring")).tag(7)
            ForEach(0..<7, id: \.self) { i in Text(game.dayName(i)).tag(i) }
          }
        }
        Section(game.t("Thuis", "At home")) {
          ForEach(game.chores.filter { matches($0) && inGroup($0, dates) }) { task in
            HStack {
              Button {
                editor = task
              } label: {
                VStack(alignment: .leading) {
                  Text(game.title(task))
                  Text(
                    "\(task.minutes) min · " + game.text("room." + task.roomID)
                      + " · +\(task.points) XP"
                  ).font(.caption)
                  Text(game.describe(task, dates[task.id])).font(.caption).foregroundStyle(
                    (dates[task.id] ?? .distantFuture) < game.today ? Color.orange : Color.secondary
                  )
                  if let owner = task.owner {
                    Text(game.people[owner]).font(.caption).foregroundStyle(game.color(owner))
                  }
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
              }.buttonStyle(.plain)
              if !game.round.contains(where: { $0.chore.id == task.id }) {
                Button(game.t("Vandaag", "Today")) {
                  game.round.append(Entry(chore: task, person: game.player, bonus: true))
                }.buttonStyle(.borderless)
              }
            }.swipeActions(edge: .leading) {
              Button(game.t("Al gedaan", "Already done")) { logged = task }.tint(pine)
            }.swipeActions {
              Button(role: .destructive) {
                game.chores.removeAll { $0.id == task.id }
                game.round.removeAll { !$0.done && $0.chore.id == task.id }
              } label: {
                Label(game.t("Verwijder", "Delete"), systemImage: "trash")
              }
            }
          }
        }
        Section(game.t("Bibliotheek", "Library")) {
          if !chosen.isEmpty {
            Button(game.t("Voeg selectie toe", "Add selection") + " (\(chosen.count))") {
              for task in Chore.library where chosen.contains(task.id) { game.saveChore(task) }
              chosen.removeAll()
            }
          }
          ForEach(
            Chore.library.filter { task in
              matches(task) && !game.chores.contains { $0.id == task.id }
            }
          ) { task in
            Button {
              if !chosen.insert(task.id).inserted { chosen.remove(task.id) }
            } label: {
              HStack {
                Image(
                  systemName: chosen.contains(task.id) ? "checkmark.circle.fill" : "plus.circle")
                Text(game.title(task)).foregroundStyle(.primary)
                Spacer()
                Text("\(task.minutes) min").font(.caption).foregroundStyle(.secondary)
              }
            }
          }
        }
      }
      .searchable(text: $search, prompt: game.t("Zoek een klus", "Search chores"))
      .navigationTitle(game.t("Taken", "Tasks"))
      .toolbar {
        Button {
          editor = Chore(
            nl: "", en: "", roomNL: "Eigen taak", roomEN: "Custom", minutes: 5, effort: 2,
            interval: 0, weekdays: [])
        } label: {
          Label(game.t("Nieuwe taak", "New task"), systemImage: "plus")
        }
      }
      .sheet(item: $logged) { task in LogChore(game: $game, selected: task) }
      .sheet(item: $editor) { task in Editor(game: $game, task: task) }
    }
  }
}

struct Editor: View {
  @Binding var game: Game
  @State var task: Chore
  @Environment(\.dismiss) var dismiss
  var body: some View {
    NavigationStack {
      Form {
        TextField(
          game.t("Taak", "Chore"),
          text: Binding(
            get: { game.title(task) },
            set: {
              task.nl = $0
              task.en = $0
            }))
        Picker(
          game.t("Kamer", "Room"),
          selection: Binding(
            get: { task.roomID },
            set: { key in
              task.room = key
              task.roomNL = Game.strings["room." + key]?[0] ?? key
              task.roomEN = Game.strings["room." + key]?[1] ?? key
            })
        ) {
          ForEach(roomKeys, id: \.self) { Text(game.text("room." + $0)).tag($0) }
        }
        Picker(game.t("Dagdeel", "Time of day"), selection: $task.period) {
          Text(game.periodLabel("")).tag(nil as String?)
          ForEach(["morning", "afternoon", "evening"], id: \.self) { key in
            Text(game.periodLabel(key)).tag(Optional(key))
          }
        }
        if task.interval == 0 && task.weekdays.isEmpty {
          DatePicker(
            game.t("Inplannen op", "Schedule for"),
            selection: Binding(get: { task.due ?? Date() }, set: { task.due = $0 }),
            displayedComponents: .date)
        }
        Stepper("\(task.minutes) min", value: $task.minutes, in: 1...240)
        Picker(game.t("Zwaarte", "Effort"), selection: $task.effort) {
          Text(game.t("Licht", "Light")).tag(1)
          Text(game.t("Normaal", "Medium")).tag(2)
          Text(game.t("Zwaar", "Heavy")).tag(3)
        }
        Picker(game.t("Wie", "Who"), selection: $task.owner) {
          Text(game.t("Automatisch", "Automatic")).tag(nil as Int?)
          ForEach(game.people.indices, id: \.self) { i in Text(game.people[i]).tag(Optional(i)) }
        }
        Stepper(
          task.interval == 0
            ? game.t("Eenmalig", "Once")
            : game.t("Interval in dagen", "Days between repeats") + " · \(task.interval)",
          value: $task.interval, in: 0...365
        )
        .onChange(of: task.interval) { _ in task.weekdays = [] }
        Section(game.t("Of kies vaste dagen", "Or choose weekdays")) {
          ForEach(0..<7, id: \.self) { i in
            Toggle(
              (game.dutch
                ? ["Ma", "Di", "Wo", "Do", "Vr", "Za", "Zo"]
                : ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"])[i],
              isOn: Binding(
                get: { task.weekdays.contains(i) },
                set: { value in
                  if value { task.weekdays.append(i) } else { task.weekdays.removeAll { $0 == i } }
                }))
          }
        }
      }.navigationTitle(game.t("Taak", "Chore"))
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button(game.t("Annuleer", "Cancel")) { dismiss() }
          }
          ToolbarItem(placement: .confirmationAction) {
            Button(game.t("Bewaar", "Save")) {
              game.saveChore(task)
              dismiss()
            }.disabled(game.title(task).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
          }
        }
    }
  }
}
