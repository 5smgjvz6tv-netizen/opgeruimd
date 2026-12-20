import AppIntents
import SafariServices
import SwiftUI
import UserNotifications

struct ArrivalIntent: AppIntent {
  static var title: LocalizedStringResource = "Arrive home"
  static var description = IntentDescription(
    "Get a reminder for unfinished chores when you arrive.")
  @MainActor func perform() async throws -> some IntentResult {
    let path = HouseholdApp.file
    guard FileManager.default.fileExists(atPath: path.path) else { return .result() }
    var game = try JSONDecoder().decode(Game.self, from: Data(contentsOf: path))
    game.refresh()
    guard game.started, game.arrivalEnabled == true || game.onArrival == true,
      game.mine.contains(where: { !$0.done }), game.onArrival == true || game.snooze == nil,
      (game.quietUntil ?? .distantPast) <= Date()
    else { return .result() }
    let center = UNUserNotificationCenter.current()
    let content = UNMutableNotificationContent()
    content.title = "Milo"
    content.body = game.t(
      "Welkom thuis! Tijd voor je ronde?", "Welcome home! Ready for your round?")
    content.sound = .default
    try await center.add(UNNotificationRequest(identifier: "home", content: content, trigger: nil))
    center.removePendingNotificationRequests(withIdentifiers: ["later"])
    // Keep an arrival receipt separate so a shortcut never overwrites an open game.
    try Data(game.stamp(game.today).utf8).write(
      to: path.deletingLastPathComponent().appendingPathComponent("arrival"), options: .atomic)
    return .result()
  }
}

struct HomeEditor: View {
  @Binding var game: Game
  @State var draft: Game
  @Environment(\.dismiss) var dismiss
  var body: some View {
    Form {
      HomeOptions(game: $draft)
      Section {
        Text(
          game.t(
            "Nieuwe basistaken worden toegevoegd. Verwijder bestaande taken zelf onder Taken.",
            "New starter tasks will be added. Remove existing tasks under Tasks."))
        Button(game.t("Bewaar indeling", "Save layout")) {
          game.home = draft.home
          for task in game.home.starter where !game.chores.contains(where: { $0.id == task.id }) {
            game.saveChore(task)
          }
          dismiss()
        }
      }
    }.navigationTitle(game.t("Mijn huis", "My home"))
  }
}

struct ProfileColor: View {
  @Binding var game: Game
  let id: Int
  var body: some View {
    HStack {
      ForEach(profileColors.indices, id: \.self) { i in
        Button {
          if game.palette == nil { game.palette = [:] }
          game.palette?[id] = i
        } label: {
          Circle().fill(profileColors[i]).overlay {
            if game.palette?[id] ?? id == i {
              Image(systemName: "checkmark").foregroundStyle(.white)
            }
          }.frame(maxWidth: 34, maxHeight: 34)
        }.buttonStyle(.borderless).accessibilityLabel(game.t("Kleur ", "Colour ") + String(i + 1))
      }
    }.frame(height: 38)
  }
}

struct FeatureSettings: View {
  @Binding var game: Game
  @EnvironmentObject var alerts: Alerts
  @State private var tour = false
  @State private var web = false
  func setting(_ key: WritableKeyPath<Game, Bool?>, _ fallback: Bool = true) -> Binding<Bool> {
    Binding(get: { game[keyPath: key] ?? fallback }, set: { game[keyPath: key] = $0 })
  }
  var body: some View {
    Section(game.t("Mijn huis", "My home")) {
      NavigationLink(game.t("Kamers en starterstaken", "Rooms and starter chores")) {
        HomeEditor(game: $game, draft: game)
      }
      Button(game.t("Speel de uitleg", "Replay tutorial")) { tour = true }
    }
    Section(game.t("Feedback en meldingen", "Feedback and alerts")) {
      Toggle(game.t("Geluid bij afvinken", "Check-off sound"), isOn: setting(\.sound))
      Toggle(game.t("Trillen", "Haptics"), isOn: setting(\.haptics))
      Toggle(game.t("Timer afgelopen", "Timer finished"), isOn: setting(\.timerNotices))
      Toggle(game.t("Bij thuiskomst", "On arrival"), isOn: setting(\.arrivalEnabled, false))
        .onChange(of: game.arrivalEnabled) { value in
          if value == true { Task { await alerts.update(Schedule(game), ask: true) } }
        }
      DisclosureGroup(game.t("Thuiskomst instellen", "Set up arrival")) {
        Text(
          game.t(
            "Open Opdrachten → Automatisering → + → Aankomst. Kies thuis en voeg de actie ‘Arrive home’ toe. Kies ‘Voer onmiddellijk uit’ als die optie beschikbaar is. Je adres blijft in Opdrachten.",
            "Open Shortcuts → Automation → + → Arrive. Choose your home and add the ‘Arrive home’ action. Choose Run Immediately if available. Your address stays in Shortcuts."
          ))
      }
      Button(game.t("Testmelding over 5 seconden", "Test alert in 5 seconds")) {
        Task {
          let center = UNUserNotificationCenter.current()
          do {
            guard try await center.requestAuthorization(options: [.alert, .sound]) else {
              alerts.blocked = true
              return
            }
            let message = UNMutableNotificationContent()
            message.title = "Milo"
            message.body = game.t("Je meldingen werken!", "Notifications are working!")
            message.sound = .default
            try await center.add(
              UNNotificationRequest(
                identifier: "test", content: message,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)))
          } catch { alerts.failed = true }
        }
      }
    }
    Section(game.t("Hulp en privacy", "Help and privacy")) {
      NavigationLink(game.t("Privacy en voorwaarden", "Privacy and terms")) {
        List {
          Text(
            game.t(
              "Dit spel bewaart namen, spelvoortgang, kamers en taken op je toestel. Deel je een bestand, dan ziet de ontvanger ook de gegevens van huisgenoten. Deel alleen met hun toestemming. Je kunt je lokale huishouden wissen in Instellingen.",
              "This game stores names, progress, rooms and tasks on your device. Shared files include housemates’ data. Ask their permission before sharing. You can erase this local household in Settings."
            ))
          Text(
            game.t(
              "Gebruik de app alleen voor je eigen huishouden. Bewaar reservekopieën zorgvuldig. Meldingen hangen af van je toestelinstellingen.",
              "Use the app for your own household. Keep backups private. Notifications depend on your device settings."
            ))
          Link(
            game.t("Privacy van de webapp", "Web app privacy"),
            destination: URL(string: "https://opgeruimd.vercel.app/privacy.html")!)
        }
      }
      Link(
        game.t("Mail support", "Email support"),
        destination: URL(string: "mailto:titus.debruijn@icloud.com")!)
      Button(game.t("Open apart webaccount", "Open separate web account")) { web = true }
      Text(
        game.t(
          "Voor inloggen, uitnodigingscodes en beheer van je webaccount. Webgegevens blijven gescheiden van dit lokale spel.",
          "For sign-in, invitation codes and web account management. Web data stays separate from this local game."
        )
      ).font(.footnote)
    }.sheet(isPresented: $tour) { Practice(game: game) }.sheet(isPresented: $web) { WebAccount() }
  }
}

struct WebAccount: UIViewControllerRepresentable {
  func makeUIViewController(context: Context) -> SFSafariViewController {
    SFSafariViewController(url: URL(string: "https://opgeruimd.vercel.app/")!)
  }
  func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

struct Practice: View {
  let game: Game
  @Environment(\.dismiss) var dismiss
  @State private var done = Set<String>()
  @State private var started: Date?
  var body: some View {
    let chores = Array(game.home.starter.prefix(3))
    NavigationStack {
      List {
        art(done.count == chores.count ? "bas-cheer" : "bas-wave").resizable().scaledToFit().frame(
          height: 120
        ).frame(maxWidth: .infinity)
        Text(
          game.t(
            "Oefen zonder je score te veranderen. Start de timer en vink af.",
            "Try a round without changing your score. Start the timer and tick off tasks."))
        if let started {
          if done.count == chores.count {
            Text(game.text("bas.finish")).bold()
          } else {
            Text(started, style: .timer).font(.title.monospacedDigit())
          }
          ForEach(chores) { chore in
            Button {
              if !done.insert(chore.id).inserted { done.remove(chore.id) }
            } label: {
              Label(
                game.title(chore) + " · +\(chore.points) XP",
                systemImage: done.contains(chore.id) ? "checkmark.circle.fill" : "circle")
            }
          }
        } else {
          Button(game.t("Start oefenronde", "Start practice")) {
            started = Date().addingTimeInterval(900)
          }
        }
      }.navigationTitle(game.t("Oefenronde", "Practice round")).toolbar {
        Button(game.t("Sluit", "Close")) { dismiss() }
      }
    }
  }
}
