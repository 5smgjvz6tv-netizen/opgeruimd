import AudioToolbox
import SwiftUI
import UserNotifications

struct Dashboard: View {
  @EnvironmentObject var folderSync: FolderSync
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
                Text("Level \(level) · " + game.rank(i)).font(.caption).foregroundStyle(.secondary)
              }.padding(.vertical, 6)
            }
          }
          ProgressSections(game: $game)
          Section(game.people[game.player]) {
            Label(
              game.t("Rondes op rij", "Round streak") + " · \(game.streak)",
              systemImage: "flame.fill")
            ForEach(game.history.keys.sorted(by: >), id: \.self) { day in
              let done = (game.history[day] ?? []).filter { $0.credits(game.player) }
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
          FeatureSettings(game: $game)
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
              ProfileColor(game: $game, id: i)
            }
            if game.people.count < 8 {
              Button(game.t("Speler toevoegen", "Add player")) {
                game.people.append(game.t("Speler ", "Player ") + String(game.people.count + 1))
                game.rebuild()
              }
            }
          }
          Transfer(game: $game)
          Section(game.t("Je gegevens", "Your data")) {
            Text(
              game.t(
                "Je speelt lokaal. Alleen als je een map koppelt, deelt de app je huishouden via die map. Verwijder je de app, dan kun je deze gegevens verliezen.",
                "You play locally. Your household is shared only if you connect a folder. Deleting the app can erase this data."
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
                "Alle lokale spelgegevens wissen? Gedeelde bestanden blijven bestaan.",
                "Erase all local game data? Shared files will remain."), isPresented: $reset,
              titleVisibility: .visible
            ) {
              Button(game.t("Alles wissen", "Erase everything"), role: .destructive) {
                let language = game.dutch
                folderSync.leave()
                UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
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
  @State private var share = false
  @State private var logging = false
  @State private var later = false
  @State private var learned: Chore?
  @State private var levelUp = false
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
              Text(game.people[game.player]).font(.title2.bold()).foregroundStyle(
                game.color(game.player))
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
          RoundClock(game: $game)
          if alerts.blocked {
            Link(
              game.t(
                "Meldingen staan uit. Open Instellingen.", "Notifications are off. Open Settings."),
              destination: URL(string: UIApplication.openSettingsURLString)!)
          }
        }
        Section(game.t("Mijn ronde", "My round")) {
          ForEach(game.mine.sorted { ($0.chore.periodOrder) < ($1.chore.periodOrder) }) { item in
            HStack(spacing: 12) {
              Button {
                let previous = game.level(game.player)
                game.toggle(item.id)
                if !item.done {
                  if game.haptics != false {
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                  }
                  if game.sound != false { AudioServicesPlaySystemSound(1104) }
                  if game.level(game.player) > previous {
                    levelUp = true
                  } else if let i = game.chores.firstIndex(where: {
                    $0.id == item.chore.id && $0.learned != true && $0.interval > 0
                      && $0.weekdays.isEmpty
                  }) {
                    game.chores[i].learned = true
                    learned = game.chores[i]
                  }
                }
              } label: {
                HStack(spacing: 12) {
                  Image(systemName: item.done ? "checkmark.circle.fill" : "circle").font(.title2)
                    .foregroundStyle(pine)
                  VStack(alignment: .leading, spacing: 4) {
                    if let period = item.chore.period {
                      Text(game.periodLabel(period)).font(.caption).foregroundStyle(pine)
                    }
                    if let helper = item.helper { Text("+ " + game.people[helper]).font(.caption) }
                    if let recipient = item.request {
                      Text("→ " + game.people[recipient]).font(.caption)
                    }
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
              if !item.done || game.people.count > 1 { Exchange(game: $game, item: item) }
            }
          }
          Button(game.t("Al gedaan", "Already done")) { logging = true }
          Button(game.t("Kies een extra klus", "Pick a bonus chore")) { tab = 1 }
          if game.complete {
            Button(game.t("Deel trofeekaart", "Share trophy card")) { share = true }
            ShareLink(
              item: game.t("Ronde klaar! ", "Round complete! ")
                + game.done.map { game.title($0.chore) }.joined(separator: ", ")
                + " · \(game.done.reduce(0){$0+$1.chore.points}) XP"
            ) {
              Label(game.t("Deel je ronde", "Share your round"), systemImage: "square.and.arrow.up")
            }
          } else if let date = game.snooze {
            if let reason = game.snoozeReason { Text(reason) }
            Button(
              game.t("Annuleer seintje om ", "Cancel reminder at ")
                + date.formatted(date: .omitted, time: .shortened)
            ) { game.clearSnooze() }
          } else if game.timer == nil && !game.mine.isEmpty {
            Button(game.t("Herinner me later", "Remind me later")) { later = true }
          }
        }
        ForEach(game.round.filter { $0.request == game.player && !$0.done }) { request in
          Section(game.people[request.person] + game.t(" vraagt hulp", " needs a hand")) {
            Text(game.title(request.chore))
            HStack {
              Button(game.t("Neem over", "Take over")) { game.answer(request.id, accept: true) }
              Spacer()
              Button(game.t("Nu niet", "Not now")) { game.answer(request.id, accept: false) }
            }.buttonStyle(.borderless)
          }
        }
        if let n = game.adaptiveMinutes {
          Button(game.t("Milo stelt voor: ", "Milo suggests ") + String(n) + " min") {
            game.minutes = n
          }
        }
        GoalRow(game: game, goal: game.challenge)
      }.navigationTitle(game.t("Vandaag", "Today"))
        .sheet(isPresented: $logging) { LogChore(game: $game) }
        .sheet(isPresented: $share) { ShareCard(game: game) }
        .sheet(isPresented: $later) { Snooze(game: $game) }
        .sheet(item: $learned) { task in Routine(game: $game, task: task) }
        .alert(
          "Level \(game.level(game.player)) · " + game.rank(game.player), isPresented: $levelUp
        ) { Button("OK") {} }
    }
  }
  var coach: String {
    if game.mine.isEmpty {
      return game.rest.contains(game.weekday(game.today))
        ? game.t("Rustdag. Geniet ervan!", "Rest day. Enjoy it!")
        : game.t("Niets meer gepland.", "Nothing else planned.")
    }
    let next = game.mine.first { !$0.done }
    let bonus = game.done.filter(\.bonus).count
    let n = String(game.done.count % 3 + 1)
    let key =
      game.complete
      ? (bonus > 0 ? "finishExtra1" : "finish" + n)
      : next?.bonus == true ? "bonus" + n : game.done.isEmpty ? "start" : "mid" + n
    return game.text("bas." + key)
      .replacingOccurrences(of: "{task}", with: next.map { game.title($0.chore) } ?? "")
      .replacingOccurrences(of: "{xp}", with: String(game.done.reduce(0) { $0 + $1.chore.points }))
      .replacingOccurrences(of: "{extra}", with: String(bonus))
      .replacingOccurrences(of: "{name}", with: game.people[game.player])
  }
}
