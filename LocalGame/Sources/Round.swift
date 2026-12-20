import AudioToolbox
import SwiftUI
import UserNotifications

struct LogChore: View {
  @Binding var game: Game
  @Environment(\.dismiss) var dismiss
  @State var selected: Chore?
  @State private var query = ""
  @State private var date = Date()
  @State private var helper: Int?
  @State private var minutes = 5
  @State private var recurring = false
  var body: some View {
    NavigationStack {
      Form {
        if let item = selected {
          Button(game.title(item)) { selected = nil }
        } else {
          TextField(game.t("Zoek of typ een klus", "Find or enter a chore"), text: $query)
          if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Button(game.t("Nieuwe klus", "New chore") + " · " + query) {
              selected = Chore(
                nl: query, en: query, roomNL: "Eigen taak", roomEN: "Custom", minutes: 5, effort: 2,
                interval: 0, weekdays: [])
            }
          }
          ForEach(
            game.chores.filter {
              query.isEmpty || game.title($0).localizedCaseInsensitiveContains(query)
            }
          ) { task in
            Button(game.title(task)) {
              selected = task
              minutes = task.minutes
            }
          }
        }
        if let task = selected {
          DatePicker(
            game.t("Wanneer", "When"), selection: $date, in: game.add(-60, to: game.today)...Date(),
            displayedComponents: .date)
          Stepper(
            "\(minutes) min · +\(Int((Double(minutes) * [0,0.75,1,1.5][task.effort]).rounded())) XP",
            value: $minutes, in: 1...240)
          if !game.chores.contains(where: { $0.id == task.id }) {
            Toggle(game.t("Elke week", "Repeat weekly"), isOn: $recurring)
          }
          if game.people.count > 1 {
            Picker(game.t("Samen met", "With"), selection: $helper) {
              Text(game.t("Alleen", "Just me")).tag(nil as Int?)
              ForEach(game.people.indices.filter { $0 != game.player }, id: \.self) { i in
                Text(game.people[i]).tag(Optional(i))
              }
            }
          }
          let existing = game.entries(date).first { $0.chore.id == task.id && $0.done }
          if existing != nil {
            Text(game.t("Deze taak is die dag al afgevinkt.", "Already checked off that day."))
          }
          Button(game.t("Opslaan", "Save")) {
            var logged = task
            if recurring && !game.chores.contains(where: { $0.id == logged.id }) {
              logged.interval = 7
            }
            game.log(logged, at: date, minutes: minutes, helper: helper)
            dismiss()
          }.disabled(existing != nil)
        }
      }.navigationTitle(game.t("Al gedaan", "Already done")).navigationBarTitleDisplayMode(.inline)
        .toolbar { Button(game.t("Sluiten", "Close")) { dismiss() } }
    }.onAppear { minutes = selected?.minutes ?? 5 }
  }
}

struct RoundClock: View {
  @Binding var game: Game
  @EnvironmentObject var alerts: Alerts
  func start(_ seconds: Int) {
    game.timer = Date().addingTimeInterval(Double(seconds))
    game.paused = nil
    game.clearSnooze()
    if game.timerNotices != false { Task { await alerts.update(Schedule(game), ask: true) } }
  }
  var body: some View {
    if game.timer != nil || game.paused != nil {
      TimelineView(.periodic(from: .now, by: 1)) { context in
        let seconds =
          game.paused ?? max(0, Int(ceil(game.timer?.timeIntervalSince(context.date) ?? 0)))
        HStack {
          Text(String(format: "%02d:%02d", seconds / 60, seconds % 60)).font(
            .title.bold().monospacedDigit())
          Spacer()
          Button {
            if game.paused == nil {
              game.paused = max(1, seconds)
              game.timer = nil
            } else {
              start(seconds)
            }
          } label: {
            Image(systemName: game.paused == nil ? "pause.fill" : "play.fill").frame(
              width: 40, height: 44)
          }
          Button(role: .destructive) {
            game.paused = nil
            game.timer = nil
          } label: {
            Image(systemName: "stop.fill").frame(width: 40, height: 44)
          }
        }.buttonStyle(.borderless)
        HStack {
          ForEach([5, 10, 15, 30], id: \.self) { extra in
            Button("+\(extra) min") { start(seconds + extra * 60) }.font(.subheadline).buttonStyle(
              .bordered)
          }
        }
      }
    } else if !game.complete && !game.mine.isEmpty {
      Button {
        start(game.minutes * 60)
      } label: {
        ActionLabel(game.t("Start ronde", "Start round") + " · \(game.minutes) min")
      }.buttonStyle(.plain)
    }
  }
}

struct Exchange: View {
  @Binding var game: Game
  let item: Entry
  var body: some View {
    Menu {
      if item.done {
        ForEach(game.people.indices.filter { $0 != item.person }, id: \.self) { id in
          Button(
            item.helper == id
              ? game.t("Toch alleen", "Just me") : game.t("Samen met ", "With ") + game.people[id]
          ) {
            if let i = game.round.firstIndex(where: { $0.id == item.id }) {
              game.round[i].helper = item.helper == id ? nil : id
            }
          }
        }
      } else {
        Menu(game.t("Verplaats", "Move to")) {
          ForEach([1, 2, 7], id: \.self) { days in
            Button(game.add(days, to: game.today).formatted(date: .abbreviated, time: .omitted)) {
              game.postpone(item, days: days)
            }
          }
          Button(game.t("Weekend", "Weekend")) {
            game.postpone(item, days: (11 - game.weekday(game.today)) % 7 + 1)
          }
        }
        if let person = item.request {
          Button(game.t("Trek verzoek in bij ", "Cancel request to ") + game.people[person]) {
            if let i = game.round.firstIndex(where: { $0.id == item.id }) {
              game.round[i].request = nil
            }
          }
        } else {
          ForEach(game.people.indices.filter { $0 != item.person }, id: \.self) { id in
            Button(game.t("Vraag hulp aan ", "Ask ") + game.people[id]) {
              if let i = game.round.firstIndex(where: { $0.id == item.id }) {
                game.round[i].request = id
              }
            }
            Button(game.t("Geef aan ", "Assign to ") + game.people[id]) {
              if let i = game.round.firstIndex(where: { $0.id == item.id }) {
                game.round[i].person = id
              }
            }
          }
        }
      }
    } label: {
      Image(systemName: "ellipsis.circle").frame(width: 38, height: 44)
    }.accessibilityLabel(game.t("Opties", "Options"))
  }
}

struct Snooze: View {
  @Binding var game: Game
  @State private var reason = ""
  @EnvironmentObject var alerts: Alerts
  @Environment(\.dismiss) var dismiss
  var body: some View {
    NavigationStack {
      Form {
        Section(game.t("Waarom later?", "Why later?")) {
          TextField(game.t("Eigen reden", "Your reason"), text: $reason)
          ForEach(["gym", "shop", "cook", "guests", "work", "tired"], id: \.self) { key in
            Button(game.text("snooze.r." + key)) { reason = game.text("snooze.r." + key) }
          }
        }
        Section(game.t("Nieuw seintje", "Remind me")) {
          ForEach([1, 2, 3], id: \.self) { hours in
            Button(
              hours == 3
                ? game.t("Bij thuiskomst of na 3 uur", "On arrival or in 3 hours")
                : game.t("Over \(hours) uur", "In \(hours)h")
            ) {
              game.snooze = Date().addingTimeInterval(Double(hours) * 3600)
              game.snoozeReason = reason
              game.onArrival = hours == 3
              Task { await alerts.update(Schedule(game), ask: true) }
              dismiss()
            }
          }
          Text(
            game.t(
              "Stel voor thuiskomst de automatisering in bij Instellingen.",
              "Set up the arrival automation in Settings.")
          ).font(.caption)
        }
      }.navigationTitle(game.t("Uitstellen", "Snooze")).toolbar {
        Button(game.t("Sluiten", "Close")) { dismiss() }
      }
    }
  }
}

extension Chore {
  var periodOrder: Int { ["morning", "afternoon", "evening"].firstIndex(of: period ?? "") ?? 3 }
}
extension Game {
  func periodLabel(_ id: String) -> String {
    switch id {
    case "morning": return t("Ochtend", "Morning")
    case "afternoon": return t("Middag", "Afternoon")
    case "evening": return t("Avond", "Evening")
    default: return t("Vrij", "Any time")
    }
  }
}
struct Routine: View {
  @Binding var game: Game
  let task: Chore
  @Environment(\.dismiss) var dismiss
  @State private var edit = false
  var body: some View {
    NavigationStack {
      List {
        Text(game.title(task)).font(.headline)
        ForEach([1, 3, 7], id: \.self) { days in
          Button(
            days == 1
              ? game.t("Dagelijks", "Every day")
              : game.t("Elke \(days) dagen", "Every \(days) days")
          ) {
            var next = task
            next.interval = days
            next.weekdays = []
            game.saveChore(next)
            dismiss()
          }
        }
        Button(game.t("Kies vaste dagen", "Pick weekdays")) { edit = true }
        Button(game.t("Zo laten", "Keep as is")) { dismiss() }
      }.navigationTitle(game.t("Milo leert je ritme", "Milo learns your routine"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $edit, onDismiss: { dismiss() }) { Editor(game: $game, task: task) }
    }.presentationDetents([.medium, .large])
  }
}
