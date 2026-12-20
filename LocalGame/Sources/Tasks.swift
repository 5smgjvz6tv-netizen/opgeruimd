import SwiftUI

struct Tasks: View {
  @Binding var game: Game
  @State private var search = ""
  @State private var editor: Chore?
  func matches(_ c: Chore) -> Bool {
    search.isEmpty
      || [c.nl, c.en, c.roomNL, c.roomEN].contains { $0.localizedCaseInsensitiveContains(search) }
  }
  var body: some View {
    NavigationStack {
      List {
        Section(game.t("Thuis", "At home")) {
          ForEach(game.chores.filter(matches)) { task in
            HStack {
              Button {
                editor = task
              } label: {
                VStack(alignment: .leading) {
                  Text(game.title(task))
                  Text("\(task.minutes) min · " + game.t(task.roomNL, task.roomEN)).font(.caption)
                    .foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
              }.buttonStyle(.plain)
              if !game.round.contains(where: { $0.chore.id == task.id }) {
                Button(game.t("Vandaag", "Today")) {
                  game.round.append(Entry(chore: task, person: game.player, bonus: true))
                }.buttonStyle(.borderless)
              }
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
          ForEach(
            Chore.library.filter { task in
              matches(task) && !game.chores.contains { $0.id == task.id }
            }
          ) { task in
            Button {
              game.saveChore(task)
            } label: {
              HStack {
                Image(systemName: "plus.circle.fill")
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
