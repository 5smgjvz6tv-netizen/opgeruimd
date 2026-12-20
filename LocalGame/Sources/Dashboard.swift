import SwiftUI
import UserNotifications

struct Dashboard: View {
  @Binding var game: Game
  @EnvironmentObject var alerts: Alerts
  @State private var reset = false
  @State private var tab = 0
  var body: some View {
    TabView(selection: $tab) {
      Today(game: $game, tab: $tab).tabItem {
        Label(game.t("Vandaag", "Today"), systemImage: "checkmark.circle.fill")
      }.tag(0)
      Tasks(game: $game).tabItem { Label(game.t("Taken", "Tasks"), systemImage: "checklist") }.tag(
        1)
      NavigationStack {
        List {
          Section(game.t("Samen op dit toestel", "On this device")) {
            ForEach(game.people.indices, id: \.self) { i in
              let xp = game.xp(i)
              let level = Int((1 + sqrt(1 + 8 * Double(xp) / 50)) / 2)
              VStack(alignment: .leading, spacing: 10) {
                HStack {
                  Text(game.people[i]).bold()
                  Spacer()
                  Text("\(xp) XP").foregroundStyle(pine)
                }
                ProgressView(
                  value: Double(xp - 25 * level * (level - 1)), total: Double(50 * level))
                Text("Level \(level)").font(.caption).foregroundStyle(.secondary)
              }.padding(.vertical, 6)
            }
          }
          Section(game.people[game.player]) {
            Label(
              game.t("Rondes op rij", "Round streak") + " · \(game.streak)",
              systemImage: "flame.fill")
            ForEach(game.history.keys.sorted(by: >), id: \.self) { day in
              let done = (game.history[day] ?? []).filter { $0.done && $0.person == game.player }
              if !done.isEmpty {
                DisclosureGroup(day + " · \(done.reduce(0){ $0 + $1.chore.points }) XP") {
                  ForEach(done) { item in Text(game.title(item.chore)) }
                }
              }
            }
          }
        }.navigationTitle(game.t("Voortgang", "Progress"))
      }.tabItem { Label(game.t("Voortgang", "Progress"), systemImage: "chart.bar.fill") }.tag(2)
      NavigationStack {
        Form {
          Section(game.t("Taal", "Language")) {
            Picker("Language", selection: $game.dutch) {
              Text("Nederlands").tag(true)
              Text("English").tag(false)
            }.pickerStyle(.segmented)
          }
          Rhythm(game: $game)
          Section {
            Button(game.t("Verdeel open taken opnieuw", "Replan unfinished tasks")) {
              game.rebuild()
              tab = 0
            }
            Text(
              game.t(
                "Je ritme geldt voor de volgende ronde. Verdeel opnieuw om het vandaag toe te passen.",
                "Your routine applies to the next round. Replan to apply it today.")
            ).font(.footnote).foregroundStyle(.secondary)
          }
          Section(game.t("Spelers", "Players")) {
            ForEach(game.people.indices, id: \.self) { i in
              TextField(
                game.t("Naam", "Name"),
                text: Binding(
                  get: { game.people.indices.contains(i) ? game.people[i] : "" },
                  set: { name in
                    if game.people.indices.contains(i)
                      && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    {
                      game.people[i] = name
                    }
                  }))
            }
            if game.people.count < 8 {
              Button(game.t("Speler toevoegen", "Add player")) {
                game.people.append(game.t("Speler ", "Player ") + String(game.people.count + 1))
                game.rebuild()
              }
            }
          }
          Section(game.t("Je gegevens", "Your data")) {
            Text(
              game.t(
                "Dit spel gebruikt geen server. Je huis en scores staan alleen in deze app op dit toestel. Verwijder je de app, dan kun je deze gegevens verliezen.",
                "This game uses no server. Your home and scores are stored in this app on this device. Deleting the app can erase this data."
              ))
            ShareLink(item: HouseholdApp.file) {
              Label(
                game.t("Exporteer het hele huishouden", "Export entire household"),
                systemImage: "square.and.arrow.up")
            }
            Button(game.t("Wis dit huishouden", "Erase this household"), role: .destructive) {
              reset = true
            }
            .confirmationDialog(
              game.t(
                "Alle spelers, taken en scores definitief wissen?",
                "Permanently erase all players, tasks and scores?"), isPresented: $reset,
              titleVisibility: .visible
            ) {
              Button(game.t("Alles wissen", "Erase everything"), role: .destructive) {
                let language = game.dutch
                game = Game(dutch: language)
                UNUserNotificationCenter.current().removeAllDeliveredNotifications()
              }
              Button(game.t("Annuleren", "Cancel"), role: .cancel) {}
            }
          }
        }.navigationTitle(game.t("Instellingen", "Settings"))
      }.tabItem { Label(game.t("Instellingen", "Settings"), systemImage: "gearshape.fill") }.tag(3)
    }.alert(game.t("Melding niet gepland", "Couldn’t schedule alert"), isPresented: $alerts.failed)
    { Button("OK") {} }
  }
}

struct Today: View {
  @Binding var game: Game
  @Binding var tab: Int
  @EnvironmentObject var alerts: Alerts
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  var body: some View {
    NavigationStack {
      List {
        if game.people.count > 1 {
          Picker(game.t("Speler", "Player"), selection: $game.player) {
            ForEach(game.people.indices, id: \.self) { i in Text(game.people[i]).tag(i) }
          }
        }
        Section {
          HStack(spacing: 18) {
            ZStack {
              Circle().stroke(pine.opacity(0.13), lineWidth: 12)
              Circle().trim(
                from: 0, to: CGFloat(game.done.count) / CGFloat(max(1, game.mine.count))
              )
              .stroke(pine, style: StrokeStyle(lineWidth: 12, lineCap: .round)).rotationEffect(
                .degrees(-90)
              )
              .animation(reduceMotion ? nil : .easeInOut, value: game.done.count)
              Text("\(game.done.count)/\(game.mine.count)").font(.title2.bold().monospacedDigit())
            }.frame(width: 92, height: 92).padding(7)
            VStack(alignment: .leading, spacing: 5) {
              Text(game.people[game.player]).font(.title2.bold())
              Text("\(game.done.reduce(0){$0+$1.chore.points}) XP").font(.headline).foregroundStyle(
                pine)
              Text(
                "\(game.mine.filter{!$0.done}.reduce(0){$0+$1.chore.minutes}) "
                  + game.t("min over", "min left")
              ).foregroundStyle(.secondary)
            }
          }.padding(.vertical, 6)
          HStack {
            art(game.complete ? "bas-cheer" : "bas-rubber").resizable().scaledToFit().frame(
              width: 72, height: 78)
            Text(coach).font(.subheadline.weight(.medium))
          }
          if let end = game.timer {
            TimelineView(.periodic(from: .now, by: 1)) { context in
              let seconds = max(0, Int(ceil(end.timeIntervalSince(context.date))))
              HStack {
                Text(String(format: "%02d:%02d", seconds / 60, seconds % 60)).font(
                  .title.bold().monospacedDigit())
                Spacer()
                Button("+5 min") { game.timer = max(Date(), end).addingTimeInterval(300) }
                Button(game.t("Stop", "Stop"), role: .destructive) { game.timer = nil }
              }.buttonStyle(.borderless)
            }
          } else if !game.complete && !game.mine.isEmpty {
            Button {
              game.timer = Date().addingTimeInterval(Double(game.minutes * 60))
              game.snooze = nil
              Task { await alerts.update(Schedule(game), ask: true) }
            } label: {
              ActionLabel(game.t("Start ronde", "Start round") + " · \(game.minutes) min")
            }.buttonStyle(.plain)
          }
          if alerts.blocked {
            Link(
              game.t(
                "Meldingen staan uit. Open Instellingen.", "Notifications are off. Open Settings."),
              destination: URL(string: UIApplication.openSettingsURLString)!)
          }
        }
        Section(game.t("Mijn ronde", "My round")) {
          ForEach(game.mine) { item in
            HStack(spacing: 12) {
              Button {
                guard let i = game.round.firstIndex(where: { $0.id == item.id }) else { return }
                game.round[i].done.toggle()
                if game.complete {
                  game.timer = nil
                  game.snooze = nil
                }
              } label: {
                HStack(spacing: 12) {
                  Image(systemName: item.done ? "checkmark.circle.fill" : "circle").font(.title2)
                    .foregroundStyle(pine)
                  VStack(alignment: .leading, spacing: 4) {
                    Text(game.title(item.chore)).foregroundStyle(.primary).strikethrough(item.done)
                    Text(
                      "\(item.chore.minutes) min · +\(item.chore.points) XP"
                        + (item.bonus ? " · Bonus" : "")
                    ).font(.caption).foregroundStyle(.secondary)
                  }
                  Spacer()
                }.contentShape(Rectangle())
              }.buttonStyle(.plain).accessibilityValue(
                item.done ? game.t("Klaar", "Done") : game.t("Open", "To do"))
              if !item.done {
                Menu {
                  Button(game.t("Uitstellen", "Postpone")) { game.postpone(item) }
                  ForEach(game.people.indices.filter { $0 != game.player }, id: \.self) { id in
                    Button(game.t("Geef aan ", "Assign to ") + game.people[id]) {
                      if let i = game.round.firstIndex(where: { $0.id == item.id }) {
                        game.round[i].person = id
                      }
                    }
                  }
                } label: {
                  Image(systemName: "ellipsis.circle").frame(width: 38, height: 44)
                }.accessibilityLabel(game.t("Opties", "Options"))
              }
            }
          }
          Button(game.t("Kies een extra klus", "Pick a bonus chore")) { tab = 1 }
          if game.complete {
            ShareLink(
              item: game.t("Ronde klaar! ", "Round complete! ")
                + game.done.map { game.title($0.chore) }.joined(separator: ", ")
                + " · \(game.done.reduce(0){$0+$1.chore.points}) XP"
            ) {
              Label(game.t("Deel je ronde", "Share your round"), systemImage: "square.and.arrow.up")
            }
          } else if let date = game.snooze {
            Button(
              game.t("Annuleer seintje om ", "Cancel reminder at ")
                + date.formatted(date: .omitted, time: .shortened)
            ) { game.snooze = nil }
          } else if game.timer == nil && !game.mine.isEmpty {
            Button(game.t("Herinner me over een uur", "Remind me in an hour")) {
              game.snooze = Date().addingTimeInterval(3600)
              Task { await alerts.update(Schedule(game), ask: true) }
            }
          }
        }
      }.navigationTitle(game.t("Vandaag", "Today"))
    }
  }
  var coach: String {
    if game.complete { return game.t("Ronde klaar! Goed gedaan.", "Round complete! Nice work.") }
    if game.mine.isEmpty {
      return game.rest.contains(game.weekday(Date()))
        ? game.t("Rustdag. Geniet ervan!", "Rest day. Enjoy it!")
        : game.t("Niets meer gepland.", "Nothing else planned.")
    }
    return game.done.isEmpty
      ? game.t("Zullen we samen beginnen?", "Ready to get started?")
      : game.t("Lekker bezig! Nog eentje?", "Nice work! One more?")
  }
}
