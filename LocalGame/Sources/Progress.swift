import SwiftUI

let profileColors: [Color] = [pine, .indigo, .orange, .purple, .pink, .teal, .blue, .brown]
extension Game {
  func color(_ id: Int) -> Color { profileColors[(palette?[id] ?? id) % profileColors.count] }
}

struct GoalRow: View {
  let game: Game
  let goal: Goal
  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: goal.count == goal.target ? "checkmark.seal.fill" : goal.icon)
        .font(.title2).foregroundStyle(goal.count == goal.target ? Color.orange : pine).frame(
          width: 32)
      VStack(alignment: .leading, spacing: 4) {
        HStack {
          Text(game.text(goal.id)).bold()
          Spacer()
          Text("\(goal.count)/\(goal.target)").monospacedDigit()
        }
        Text(game.text(goal.id + "Sub")).font(.caption).foregroundStyle(.secondary)
        ProgressView(value: Double(goal.count), total: Double(goal.target))
      }
    }.padding(.vertical, 4)
  }
}

struct ProgressSections: View {
  @Binding var game: Game
  @State private var offset = 0
  var body: some View {
    Section(game.t("Weekuitdaging", "Weekly challenge")) {
      GoalRow(game: game, goal: game.challenge)
    }
    Section(game.t("Laatste vier weken", "Last four weeks")) {
      LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7)) {
        ForEach(-27...0, id: \.self) { i in
          let date = game.add(i, to: game.today)
          let entries = game.entries(date)
          let done = entries.filter(\.done).count
          let rest = game.rest.contains(game.weekday(date))
          ZStack {
            Circle().stroke(Color.secondary.opacity(0.15), lineWidth: 3)
            Circle().trim(from: 0, to: CGFloat(done) / CGFloat(max(1, entries.count))).stroke(
              pine, lineWidth: 3
            ).rotationEffect(.degrees(-90))
            if rest {
              Image(systemName: "moon.fill").font(.caption2)
            } else {
              Text(date, format: .dateTime.day()).font(.caption2)
            }
          }.frame(width: 30, height: 30).padding(.vertical, 2)
            .accessibilityLabel(
              date.formatted(date: .abbreviated, time: .omitted) + " · \(done)/\(entries.count)")
        }
      }
    }
    Section(game.t("Scorebord", "Scoreboard")) {
      Picker(game.t("Week", "Week"), selection: $offset) {
        Text(game.t("Deze week", "This week")).tag(0)
        Text(game.t("Vorige week", "Last week")).tag(-1)
      }.pickerStyle(.segmented)
      let feed = game.week(offset)
      ForEach(game.people.indices, id: \.self) { id in
        let stats = feed.filter { $0.credits(id) }
        HStack {
          Circle().fill(game.color(id)).frame(width: 12, height: 12)
          Text(game.people[id])
          Spacer()
          Text(
            "\(stats.reduce(0){$0+$1.chore.minutes}) min · \(stats.reduce(0){$0+$1.chore.points}) XP"
          ).font(.subheadline.monospacedDigit())
        }
      }
      DisclosureGroup(game.t("Activiteit", "Activity")) {
        ForEach(feed.sorted { ($0.finished ?? .distantPast) > ($1.finished ?? .distantPast) }) {
          entry in
          HStack {
            VStack(alignment: .leading) {
              Text(game.title(entry.chore))
              Text(
                game.people[entry.person] + (entry.helper.map { " + " + game.people[$0] } ?? "")
                  + " · +\(entry.chore.points) XP"
              ).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if entry.kudos != nil {
              Image(systemName: "hands.clap.fill").foregroundStyle(.orange)
            } else if entry.person != game.player {
              Button {
                game.cheer(entry)
              } label: {
                Image(systemName: "hands.clap")
              }.accessibilityLabel("High five").buttonStyle(.borderless)
            }
          }
        }
      }
    }
    Section("Badges") {
      ForEach(game.badges) { badge in GoalRow(game: game, goal: badge) }
    }
    Section(game.t("Hoe staat je huis ervoor?", "How’s your home doing?")) {
      let dates = game.dueDates
      let groups = Dictionary(
        grouping: game.chores.filter { dates[$0.id] != nil }, by: { $0.roomID })
      ForEach(groups.keys.sorted(), id: \.self) { key in
        let tasks = groups[key] ?? []
        let score =
          tasks.reduce(0.0) { total, item in
            let days =
              Calendar.current.dateComponents(
                [.day], from: dates[item.id] ?? game.today, to: game.today
              ).day ?? 0
            return total + max(0, 1.0 - Double(max(0, days)) * 0.25)
          } / Double(max(1, tasks.count))
        VStack {
          HStack {
            Text(game.text("room." + key))
            Spacer()
            Text(score, format: .percent.precision(.fractionLength(0)))
          }
          ProgressView(value: score)
        }
      }
    }
  }
}

struct Trophy: View {
  let game: Game
  var body: some View {
    VStack(spacing: 12) {
      art("bas-cheer").resizable().scaledToFit().frame(height: 88)
      Text(game.people[game.player]).font(.title.bold()).lineLimit(1)
      Text(game.t("Ronde klaar!", "Round complete!")).font(.headline)
      HStack {
        Text("\(game.done.reduce(0){$0+$1.chore.minutes}) min")
        Text("+\(game.done.reduce(0){$0+$1.chore.points}) XP")
        Label("\(game.streak)", systemImage: "flame.fill")
      }.font(.headline).foregroundStyle(.yellow)
      VStack(alignment: .leading, spacing: 9) {
        ForEach(game.done.prefix(6)) { item in
          Label(
            game.title(item.chore), systemImage: item.bonus ? "star.fill" : "checkmark.circle.fill"
          )
          .font(.subheadline.weight(.medium)).lineLimit(1)
        }
        if game.done.count > 6 { Text("+ \(game.done.count - 6)") }
      }.frame(maxWidth: .infinity, alignment: .leading).padding().foregroundStyle(pine).background(
        .white, in: RoundedRectangle(cornerRadius: 20))
      Text(game.today, format: .dateTime.day().month().year()).font(.caption)
    }.padding(24).frame(width: 360, height: 450).foregroundStyle(.white).background(pine.gradient)
  }
}
struct ShareCard: View {
  let game: Game
  @State private var url: URL?
  @State private var failed = false
  var body: some View {
    ScrollView {
      Trophy(game: game).scaleEffect(0.85).frame(width: 306, height: 390)
      if let url {
        ShareLink(item: url) {
          Label(game.t("Deel afbeelding", "Share image"), systemImage: "square.and.arrow.up")
        }.buttonStyle(.borderedProminent)
      }
      if failed { Text(game.t("Afbeelding maken mislukt", "Couldn’t create image")) }
    }.onAppear {
      let renderer = ImageRenderer(
        content: Trophy(game: game).environment(
          \.locale, Locale(identifier: game.dutch ? "nl_NL" : "en_GB")))
      renderer.scale = 3
      let path = FileManager.default.temporaryDirectory.appendingPathComponent(
        UUID().uuidString + ".png")
      guard let data = renderer.uiImage?.pngData() else {
        failed = true
        return
      }
      do {
        try data.write(to: path)
        url = path
      } catch { failed = true }
    }.onDisappear { if let url { try? FileManager.default.removeItem(at: url) } }
  }
}
