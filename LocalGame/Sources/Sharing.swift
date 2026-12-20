import SwiftUI
import UniformTypeIdentifiers

// One document per device. Versions travel with each record, including deletions.
// The active player, language, notifications, timers and snoozes never leave the device.
struct SharedHome: Codable, Equatable {
  struct Setup: Codable, Equatable {
    var home: Home
    var people: [String]
    var palette: [Int: Int]?
    var minutes: Int
    var rest: Set<Int>
  }
  let household: UUID
  var setup: Setup
  var order: [String]
  var chores: [String: Chore]
  var entries: [String: Entry]
  var changed: [String: Date]

  init(_ game: Game, household: UUID = UUID(), previous: SharedHome? = nil, now: Date = Date()) {
    self.household = household
    setup = Setup(
      home: game.home, people: game.people, palette: game.palette, minutes: game.minutes,
      rest: game.rest)
    order = game.chores.map(\.id)
    chores = Dictionary(uniqueKeysWithValues: game.chores.map { ($0.id, $0) })
    entries = [:]
    var history = game.history
    if let day = game.day { history[game.stamp(day)] = game.round }
    for (date, list) in history {
      for item in list { entries[date + "|" + item.chore.id] = item }
    }
    changed = previous?.changed ?? [:]
    if previous?.setup != setup { changed["setup"] = now }
    if previous?.order != order { changed["order"] = now }
    for key in Set(chores.keys).union((previous?.chores ?? [:]).keys)
    where previous?.chores[key] != chores[key] {
      changed["task:" + key] = now
    }
    for key in Set(entries.keys).union((previous?.entries ?? [:]).keys)
    where previous?.entries[key] != entries[key] {
      changed["entry:" + key] = now
    }
  }

  mutating func merge(_ other: Self) throws {
    guard household == other.household else { throw TransferError.wrongFolder }
    for (key, time) in other.changed where time > (changed[key] ?? .distantPast) {
      if key == "setup" {
        setup = other.setup
      } else if key == "order" {
        order = other.order
      } else if key.hasPrefix("task:") {
        let id = String(key.dropFirst(5))
        chores[id] = other.chores[id]
      } else if key.hasPrefix("entry:") {
        let id = String(key.dropFirst(6))
        entries[id] = other.entries[id]
      } else {
        throw TransferError.invalid
      }
      changed[key] = time
    }
  }

  func applying(to local: Game) throws -> Game {
    guard Set(order).count == order.count, chores.allSatisfy({ $0.key == $0.value.id }) else {
      throw TransferError.invalid
    }
    var game = local
    game.home = setup.home
    game.people = setup.people
    game.minutes = setup.minutes
    game.palette = setup.palette
    game.rest = setup.rest
    if !game.people.indices.contains(game.player) { game.player = 0 }
    game.chores = (order + Set(chores.keys).subtracting(order).sorted()).compactMap { chores[$0] }
    game.history = [:]
    game.day = Calendar.current.startOfDay(for: Date())
    game.round = []
    let today = game.stamp(game.today)
    for (key, item) in entries.sorted(by: { $0.key < $1.key }) {
      let date = String(key.prefix(10))
      guard key == date + "|" + item.chore.id else { throw TransferError.invalid }
      if date == today {
        game.round.append(item)
      } else {
        game.history[date, default: []].append(item)
      }
    }
    let indices = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
    game.round.sort { (indices[$0.chore.id] ?? Int.max) < (indices[$1.chore.id] ?? Int.max) }
    _ = try game.checked()
    if game.round.isEmpty { game.fill() }
    return try game.checked()
  }
}

private struct LinkState: Codable {
  let bookmark: Data
  let device: UUID
  var snapshot: SharedHome
}

enum FolderIO {
  static func access(_ url: URL, local: SharedHome?, device: UUID, create: Bool) throws
    -> SharedHome
  {
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    var error: NSError?
    var result: Result<SharedHome, Error> = .failure(TransferError.invalid)
    NSFileCoordinator().coordinate(writingItemAt: url, options: .forMerging, error: &error) {
      directory in
      result = Result {
        let contents = try FileManager.default.contentsOfDirectory(
          at: directory, includingPropertiesForKeys: nil)
        let files = contents.filter {
          $0.lastPathComponent.hasPrefix("rounds-") && $0.pathExtension == "json"
        }
        guard create ? contents.allSatisfy({ $0.lastPathComponent == ".DS_Store" }) : !files.isEmpty
        else { throw TransferError.wrongFolder }
        var merged = local
        for file in files.sorted(by: { $0.path < $1.path }) {
          let data = try Data(contentsOf: file)
          guard data.count <= 25_000_000 else { throw TransferError.invalid }
          let other = try JSONDecoder().decode(SharedHome.self, from: data)
          if merged == nil { merged = other } else { try merged?.merge(other) }
        }
        guard let value = merged else { throw TransferError.invalid }
        _ = try value.applying(to: Game())
        let output = directory.appendingPathComponent("rounds-" + device.uuidString + ".json")
        if local != nil
          && (create || !FileManager.default.fileExists(atPath: output.path)
            || (try? JSONDecoder().decode(SharedHome.self, from: Data(contentsOf: output))) != value)
        {
          try JSONEncoder().encode(value).write(to: output, options: .atomic)
        }
        return value
      }
    }
    if let error { throw error }
    return try result.get()
  }
}

@MainActor final class FolderSync: ObservableObject {
  private static let file = URL.applicationSupportDirectory.appending(path: "link.json")
  @Published private var state: LinkState? = (try? Data(contentsOf: file)).flatMap {
    try? JSONDecoder().decode(LinkState.self, from: $0)
  }
  @Published var failed = false
  @Published var busy = false
  @Published var last: Date?
  var linked: Bool { state != nil }
  private var generation = 0
  func leave() {
    generation += 1
    state = nil
    last = nil
    failed = false
    try? FileManager.default.removeItem(at: Self.file)
  }
  func sync(_ binding: Binding<Game>, folder: URL? = nil, create: Bool = false) async {
    guard !busy, folder != nil || linked else { return }
    busy = true
    defer { busy = false }
    let operation = generation
    let before = binding.wrappedValue
    do {
      let device = state?.device ?? UUID()
      let current = state
      let result = try await Task.detached(priority: .utility) { () throws -> LinkState in
        var stale = false
        let url: URL
        let snapshot: SharedHome?
        if let folder {
          url = folder
          snapshot = create ? SharedHome(before) : nil
        } else if let current {
          url = try URL(
            resolvingBookmarkData: current.bookmark, options: [], relativeTo: nil,
            bookmarkDataIsStale: &stale)
          snapshot = SharedHome(
            before, household: current.snapshot.household, previous: current.snapshot)
        } else {
          throw TransferError.invalid
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let bookmark = try url.bookmarkData(
          options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
        let merged = try FolderIO.access(url, local: snapshot, device: device, create: create)
        return LinkState(bookmark: bookmark, device: device, snapshot: merged)
      }.value
      guard operation == generation, before == binding.wrappedValue else { return }
      var updated = try result.snapshot.applying(to: before)
      if folder != nil && !create {
        updated.player = 0
        updated.timer = nil
        updated.paused = nil
        updated.clearSnooze()
      }
      if updated != before { try updated.write(to: HouseholdApp.file) }
      if state?.snapshot != result.snapshot || folder != nil {
        try JSONEncoder().encode(result).write(
          to: Self.file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
      }
      state = result
      binding.wrappedValue = updated
      last = Date()
      failed = false
    } catch { failed = true }
  }
}

struct Transfer: View {
  @Binding var game: Game
  @EnvironmentObject var sync: FolderSync
  @State private var mode = 0
  @State private var pick = false
  @State private var confirm = false
  @State private var pending: Game?
  @State private var folder: URL?
  @State private var error = false
  func choose(_ action: Int) {
    mode = action
    pick = true
  }
  var body: some View {
    Section(game.t("Delen en herstellen", "Sharing and restore")) {
      if sync.linked {
        if let last = sync.last {
          Text(game.t("Bijgewerkt ", "Updated ") + last.formatted(date: .omitted, time: .standard))
        }
        if sync.failed {
          Text(
            game.t(
              "Lokaal bewaard. Controleer de toegang tot de map.",
              "Saved locally. Check folder access.")
          ).foregroundStyle(.orange)
        }
        Button(game.t("Nu synchroniseren", "Sync now")) { Task { await sync.sync($game) } }
          .disabled(sync.busy)
        Button(game.t("Map loskoppelen", "Disconnect folder")) { sync.leave() }.disabled(sync.busy)
      } else {
        Text(
          game.t(
            "Gebruik een lege, aparte map in iCloud Drive. Deel die via Bestanden met alleen je huisgenoten en geef bewerkrechten. Alle spelers zien elkaars namen, taken en geschiedenis. Loskoppelen wist de gedeelde bestanden niet.",
            "Use a separate empty iCloud Drive folder. In Files, invite only housemates and allow editing. Everyone can see names, tasks and history. Disconnecting leaves shared files in place."
          )
        ).font(.footnote)
        if game.started {
          Button(game.t("Start in lege map", "Start in empty folder")) { choose(1) }
        }
        Button(game.t("Sluit aan via gedeelde map", "Join shared folder")) { choose(2) }
        Button(game.t("Herstel lokale of webexport", "Restore local or web export")) { choose(0) }
        if sync.failed {
          Text(
            game.t("Controleer de map en je toegangsrechten.", "Check the folder and permissions.")
          ).foregroundStyle(.orange)
        }
      }
    }.fileImporter(isPresented: $pick, allowedContentTypes: mode == 0 ? [.json] : [.folder]) {
      result in
      do {
        let url = try result.get()
        if mode == 0 {
          let scoped = url.startAccessingSecurityScopedResource()
          defer { if scoped { url.stopAccessingSecurityScopedResource() } }
          pending = try Game.restore(Data(contentsOf: url))
        } else {
          folder = url
        }
        confirm = true
      } catch { self.error = true }
    }.confirmationDialog(
      mode == 1
        ? game.t("Deel je huishouden in deze map?", "Share this household in this folder?")
        : game.t(
          "Vervang je lokale huishouden? Maak eerst een export.",
          "Replace the local household? Export a backup first."), isPresented: $confirm,
      titleVisibility: .visible
    ) {
      Button(game.t("Doorgaan", "Continue"), role: mode == 1 ? nil : .destructive) {
        if mode == 0, var value = pending {
          value.refresh()
          game = value
          pending = nil
        } else if let folder {
          Task { await sync.sync($game, folder: folder, create: mode == 1) }
        }
      }
    }.alert(
      game.t("Ongeldig of onleesbaar bestand", "Invalid or unreadable file"), isPresented: $error
    ) { Button("OK") {} }
  }
}
