import SwiftUI

let pine = Color(red: 0.13, green: 0.42, blue: 0.27)
let page = Color(uiColor: .systemGroupedBackground)
func art(_ name: String) -> Image {
  guard let path = Bundle.main.path(forResource: name, ofType: "webp"),
    let image = UIImage(contentsOfFile: path)
  else {
    return Image(systemName: "house.fill")
  }
  return Image(uiImage: image)
}

@main
struct HouseholdApp: App {
  @UIApplicationDelegateAdaptor(Delegate.self) var delegate
  @Environment(\.scenePhase) var phase
  @StateObject private var folderSync = FolderSync()
  @StateObject private var alerts = Alerts()
  @State private var game = Game()
  @State private var loaded = false
  @State private var issue = false
  static let file = URL.applicationSupportDirectory.appending(path: "household.json")
  var body: some Scene {
    WindowGroup {
      Group {
        if !loaded {
          ProgressView()
        } else if !game.started {
          Welcome(game: $game)
        } else {
          Dashboard(game: $game)
        }
      }
      .environmentObject(alerts).environmentObject(folderSync)
      .environment(\.locale, Locale(identifier: game.dutch ? "nl_NL" : "en_GB"))
      .tint(pine)
      .onAppear { if !loaded { load() } }
      .onChange(of: phase) { value in
        if loaded && value == .active {
          game.refresh()
          sync()
          syncFolder()
        }
      }
      .onChange(of: game) { value in
        guard loaded else { return }
        do { try value.write(to: Self.file) } catch { issue = true }
      }
      .onChange(of: Schedule(game)) { _ in if loaded { sync() } }
      .onReceive(Timer.publish(every: 15, on: .main, in: .common).autoconnect()) { now in
        if loaded {
          game.refresh(now)
          syncFolder()
        }
      }
      .alert(game.t("Opslag niet beschikbaar", "Storage unavailable"), isPresented: $issue) {
        Button(game.t("Opnieuw proberen", "Retry")) {
          if !loaded { load() } else { do { try game.write(to: Self.file) } catch { issue = true } }
        }
      } message: {
        Text(
          game.t(
            "Controleer je vrije ruimte en ontgrendel je iPhone.",
            "Check available storage and unlock your iPhone."))
      }
    }
  }
  func syncFolder() {
    if phase == .active && game.started && folderSync.linked {
      Task { await folderSync.sync($game) }
    }
  }
  func load() {
    do {
      try FileManager.default.createDirectory(
        at: Self.file.deletingLastPathComponent(), withIntermediateDirectories: true)
      if FileManager.default.fileExists(atPath: Self.file.path) {
        game = try JSONDecoder().decode(Game.self, from: Data(contentsOf: Self.file))
      }
      game.refresh()
      loaded = true
      sync()
    } catch { issue = true }
  }
  func sync() {
    let receipt = Self.file.deletingLastPathComponent().appendingPathComponent("arrival")
    if let key = try? String(contentsOf: receipt, encoding: .utf8) {
      if key == game.stamp(Date()) && game.onArrival == true { game.clearSnooze() }
      try? FileManager.default.removeItem(at: receipt)
    }
    Task { await alerts.update(Schedule(game)) }
  }
}

struct ActionLabel: View {
  let title: String
  init(_ title: String) { self.title = title }
  var body: some View {
    Text(title).font(.headline).frame(maxWidth: .infinity).padding(.vertical, 16)
      .foregroundStyle(.white).background(pine, in: Capsule())
  }
}

struct Welcome: View {
  @Binding var game: Game
  @State private var step = 0
  @State private var practice = false
  @State private var web = false
  @State private var restoring = false
  @State private var names = [""]
  @FocusState private var focused: Bool
  @EnvironmentObject var alerts: Alerts
  var trimmed: [String] { names.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } }
  var body: some View {
    VStack(spacing: 10) {
      HStack {
        if step > 0 {
          Button {
            step -= 1
          } label: {
            Image(systemName: "chevron.left").font(.title2).frame(width: 44, height: 44)
          }
          .accessibilityLabel(game.t("Terug", "Back"))
          ProgressView(value: Double(step), total: 4).frame(maxWidth: 90)
        }
        Spacer()
        Picker("Language", selection: $game.dutch) {
          Text("NL").tag(true)
          Text("EN").tag(false)
        }
        .pickerStyle(.segmented).frame(width: 132)
      }.padding(.horizontal)
      if step == 0 {
        ScrollView {
          VStack(spacing: 16) {
            art("bas-wave").resizable().scaledToFit().frame(height: 190)
            Text(game.t("Hoi, ik ben Milo!", "Hi, I’m Milo!")).font(.largeTitle.bold())
            Text(
              game.t(
                "Samen maken we van opruimen een spel.", "Let’s turn chores into a daily game.")
            ).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 24) {
              Label(game.t("Een ronde van 15 minuten", "A 15-minute round"), systemImage: "timer")
              Label(
                game.t("Verdien XP met elke klus", "Earn XP for every chore"),
                systemImage: "star.fill")
              Label(
                game.t("Alleen of samen op deze iPhone", "Solo or together on this iPhone"),
                systemImage: "person.2.fill")
            }.font(.headline).symbolRenderingMode(.hierarchical).padding(24)
              .frame(maxWidth: .infinity, alignment: .leading).background(
                .background, in: RoundedRectangle(cornerRadius: 24)
              ).padding(.top)
          }.padding()
        }
        Button(game.t("Meedoen of herstellen", "Join or restore")) { restoring = true }
          .sheet(isPresented: $restoring) {
            NavigationStack {
              Form { Transfer(game: $game) }.navigationTitle(game.t("Huishouden", "Household"))
            }
          }
        Button(game.t("Bestaand webaccount", "Existing web account")) { web = true }
          .sheet(isPresented: $web) { WebAccount() }
        Text(
          game.t(
            "Geen account nodig. Je speelt standaard lokaal.",
            "No account needed. Your game is local by default.")
        ).font(.footnote).foregroundStyle(.secondary)
      } else if step == 1 {
        VStack(spacing: 24) {
          Spacer()
          Text(game.t("Hoe heet je?", "What’s your name?")).font(.largeTitle.bold())
          TextField(game.t("Je voornaam", "First name"), text: $names[0])
            .font(.title2).multilineTextAlignment(.center).padding().background(
              .background, in: Capsule()
            ).focused($focused)
            .submitLabel(.next).onSubmit { if !trimmed[0].isEmpty { step = 2 } }
          Spacer()
        }.padding().onAppear { focused = true }
      } else if step == 2 {
        Form {
          Section(game.t("Wie spelen er mee?", "Who’s playing?")) {
            Text(trimmed[0]).bold()
            ForEach(1..<names.count, id: \.self) { i in
              TextField(
                game.t("Naam", "Name"),
                text: Binding(
                  get: { names.indices.contains(i) ? names[i] : "" },
                  set: { if names.indices.contains(i) { names[i] = $0 } }))
            }
            if names.count < 8 {
              Button(game.t("Huisgenoot toevoegen", "Add a housemate")) { names.append("") }
            }
            if names.count > 1 {
              Button(game.t("Laatste weghalen", "Remove last"), role: .destructive) {
                names.removeLast()
              }
            }
          }
          Section {
            Text(
              game.t(
                "Iedereen krijgt een eigen lijst en score. Wissel van speler op deze iPhone.",
                "Each player gets their own list and score. Switch players on this iPhone."))
          }
        }
      } else if step == 3 {
        Form { HomeOptions(game: $game) }
      } else {
        Form {
          Rhythm(game: $game)
          let suggested = game.home.recommended(names.count, game.rest.count)
          Button(game.t("Milo adviseert ", "Milo suggests ") + String(suggested) + " min") {
            game.minutes = suggested
          }
          Button(game.t("Probeer een oefenronde", "Try a practice round")) { practice = true }
            .sheet(isPresented: $practice) { Practice(game: game) }
          Section(game.t("Je eerste taken", "Your starter tasks")) {
            ForEach(game.home.starter) { task in Text(game.title(task)) }
          }
        }
      }
      Button {
        focused = false
        if step < 4 {
          step += 1
        } else {
          game.people = trimmed
          game.chores = game.home.starter
          game.refresh()
          if game.reminder { Task { await alerts.update(Schedule(game), ask: true) } }
        }
      } label: {
        ActionLabel(
          step == 0
            ? game.t("Plan mijn eerste ronde", "Plan my first round")
            : step == 4 ? game.t("Naar mijn ronde", "See my round") : game.t("Volgende", "Next"))
      }.padding(.horizontal).padding(.bottom, 8).disabled(step > 0 && trimmed.contains("")).opacity(
        step > 0 && trimmed.contains("") ? 0.45 : 1)
    }.background(page)
  }
}

struct HomeOptions: View {
  @Binding var game: Game
  let choices = [
    ("garden", "Tuin", "Garden"), ("balcony", "Balkon", "Balcony"),
    ("dishwasher", "Vaatwasser", "Dishwasher"), ("cook", "Ik kook vaak", "I cook often"),
    ("cat", "Kat", "Cat"), ("dog", "Hond", "Dog"), ("plants", "Kamerplanten", "Houseplants"),
    ("office", "Thuiswerken", "Working from home"), ("kids", "Kleine kinderen", "Young children"),
    ("cleaner", "Schoonmaakhulp", "I have a cleaner"),
  ]
  var body: some View {
    Section(game.t("Jouw huis", "Your home")) {
      Picker(
        game.t("Woning", "Home"),
        selection: Binding(
          get: { game.home.house ?? (game.home.floors > 1) },
          set: { value in
            game.home.house = value
            game.home.floors = value ? max(2, game.home.floors) : 1
            if value {
              game.home.extras.insert("garden")
            } else {
              game.home.extras.remove("garden")
              game.home.extras.insert("balcony")
            }
          })
      ) {
        Text(game.t("Appartement", "Flat")).tag(false)
        Text(game.t("Woonhuis", "House")).tag(true)
      }.pickerStyle(.segmented)
      VStack(spacing: 0) {
        art("roof").resizable().scaledToFit()
        ForEach(1..<game.home.floors, id: \.self) { _ in art("storey").resizable().scaledToFit() }
        art("ground").resizable().scaledToFit()
      }.frame(width: 140).frame(maxWidth: .infinity).accessibilityHidden(true)
      Stepper(
        game.t("Woonlagen", "Floors") + " · \(game.home.floors)", value: $game.home.floors,
        in: 1...4)
      ForEach(0..<game.home.floors, id: \.self) { floor in
        DisclosureGroup(
          floor == 0
            ? game.t("Begane grond", "Ground floor")
            : game.t("Verdieping ", "Floor ") + String(floor)
        ) {
          ForEach(Home.rooms, id: \.self) { room in
            Toggle(
              game.text("room." + room),
              isOn: Binding(
                get: { game.home.levels(room).contains(floor) },
                set: { _ in game.home.toggle(room, at: floor) }))
          }
        }
        Text(
          Home.rooms.filter { game.home.levels($0).contains(floor) }.map { game.text("room." + $0) }
            .joined(separator: " · ")
        ).font(.caption).foregroundStyle(.secondary)
      }
      Picker(
        game.t("Hoe grondig?", "How thorough?"),
        selection: Binding(get: { game.home.depth ?? "normal" }, set: { game.home.depth = $0 })
      ) {
        Text(game.t("Basis", "Basics")).tag("basic")
        Text(game.t("Normaal", "Regular")).tag("normal")
        Text(game.t("Grondig", "Thorough")).tag("thorough")
      }
    }
    Section(game.t("Past bij jouw huis", "About your home")) {
      ForEach(choices, id: \.0) { choice in
        Toggle(
          game.t(choice.1, choice.2),
          isOn: Binding(
            get: { game.home.extras.contains(choice.0) },
            set: { value in
              if value {
                game.home.extras.insert(choice.0)
              } else {
                game.home.extras.remove(choice.0)
              }
            }))
      }
    }
  }
}

struct Rhythm: View {
  @Binding var game: Game
  @EnvironmentObject var alerts: Alerts
  var body: some View {
    Section(game.t("Jouw ritme", "Your routine")) {
      Stepper(
        game.t("Ronde", "Round") + " · \(game.minutes) min", value: $game.minutes, in: 5...60,
        step: 5)
      Text(game.t("Rustdagen", "Rest days")).foregroundStyle(.secondary)
      HStack {
        ForEach(0..<7, id: \.self) { i in
          Button {
            if game.rest.contains(i) {
              game.rest.remove(i)
            } else if game.rest.count < 6 {
              game.rest.insert(i)
            }
          } label: {
            Text(
              (game.dutch
                ? ["Ma", "Di", "Wo", "Do", "Vr", "Za", "Zo"]
                : ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"])[i]
            )
            .font(.footnote.bold()).frame(maxWidth: .infinity, minHeight: 38)
            .foregroundStyle(game.rest.contains(i) ? Color.white : Color.primary)
            .background(game.rest.contains(i) ? pine : page, in: Capsule())
          }.buttonStyle(.plain).accessibilityAddTraits(game.rest.contains(i) ? .isSelected : [])
        }
      }
      Toggle(game.t("Dagelijkse herinnering", "Daily reminder"), isOn: $game.reminder)
        .onChange(of: game.reminder) { value in
          if value { Task { await alerts.update(Schedule(game), ask: true) } }
        }
      if game.reminder {
        DatePicker(
          game.t("Tijd", "Time"),
          selection: Binding(
            get: {
              Calendar.current.date(
                bySettingHour: game.hour, minute: game.minute, second: 0, of: Date()) ?? Date()
            },
            set: {
              game.hour = Calendar.current.component(.hour, from: $0)
              game.minute = Calendar.current.component(.minute, from: $0)
            }), displayedComponents: .hourAndMinute)
      }
      if alerts.blocked {
        Link(
          game.t("Sta meldingen toe in Instellingen", "Allow notifications in Settings"),
          destination: URL(string: UIApplication.openSettingsURLString)!)
      }
    }
  }
}
