import SwiftUI

// MARK: - Hub

struct InsightsView: View {
    @Environment(Player.self) private var player

    var body: some View {
        let s = player.stats
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack(spacing: 12) {
                    LibraryStat(icon: "waveform", value: StatsView.big(s.seconds), label: "Listened")
                    LibraryStat(icon: "play.fill", value: "\(s.plays)", label: "Plays")
                    LibraryStat(icon: "flame.fill", value: "\(StatsView.streak(s))", label: "Day Streak")
                }

                SettingsGroup("Listening") {
                    SettingsCard {
                        NavigationLink { WrappedView() } label: {
                            ExtraNavRow(icon: "sparkles", colors: [.pink, .purple], title: "Year in Review",
                                        subtitle: "Your year as a card you can share")
                        }
                        .buttonStyle(CardPressStyle())
                        CardDivider()
                        NavigationLink { HeatmapView() } label: {
                            ExtraNavRow(icon: "square.grid.3x3.fill", colors: [.green, .teal], title: "Listening Heatmap",
                                        subtitle: "Twelve months, one square a day")
                        }
                        .buttonStyle(CardPressStyle())
                        CardDivider()
                        NavigationLink { HourlyView() } label: {
                            ExtraNavRow(icon: "clock.fill", colors: [.orange, .yellow], title: "When You Listen",
                                        subtitle: "The hours you play the most")
                        }
                        .buttonStyle(CardPressStyle())
                        CardDivider()
                        NavigationLink { GoalsView() } label: {
                            ExtraNavRow(icon: "target", colors: [.blue, .indigo], title: "Weekly Goal",
                                        subtitle: "Set a target and watch the ring fill")
                        }
                        .buttonStyle(CardPressStyle())
                    }
                }

                SettingsGroup("Top Lists", footer: "Ranked by your plays and listening time.") {
                    SettingsCard {
                        NavigationLink { TopSongsView() } label: {
                            ExtraNavRow(icon: "music.note", colors: [.pink, .red], title: "Top Songs",
                                        subtitle: "Every song, ranked")
                        }
                        .buttonStyle(CardPressStyle())
                        CardDivider()
                        NavigationLink { TopAlbumsView() } label: {
                            ExtraNavRow(icon: "square.stack.fill", colors: [.indigo, .blue], title: "Top Albums",
                                        subtitle: "The records you come back to")
                        }
                        .buttonStyle(CardPressStyle())
                        CardDivider()
                        NavigationLink { TopArtistsView() } label: {
                            ExtraNavRow(icon: "music.mic", colors: [.teal, .green], title: "Top Artists",
                                        subtitle: "Who you've played the most")
                        }
                        .buttonStyle(CardPressStyle())
                        CardDivider()
                        NavigationLink { TopGenresView() } label: {
                            ExtraNavRow(icon: "guitars.fill", colors: [.orange, .pink], title: "Top Genres",
                                        subtitle: "Your taste in one list")
                        }
                        .buttonStyle(CardPressStyle())
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Insights")
        .onAppear { player.logListening() }
    }
}

// MARK: - Wrapped

struct WrappedView: View {
    @Environment(Player.self) private var player
    @State private var year = Calendar.current.component(.year, from: .now)

    private var years: [Int] {
        let found = Set(player.stats.days.keys.compactMap { Int($0.prefix(4)) })
        let thisYear = Calendar.current.component(.year, from: .now)
        return Array(found.union([thisYear])).sorted(by: >)
    }

    private var days: [String: Double] {
        player.stats.days.filter { $0.key.hasPrefix("\(year)-") }
    }

    private var seconds: Double { days.values.reduce(0, +) }

    private var best: (key: String, value: Double)? {
        days.max { $0.value < $1.value }
    }

    private var top: RankedSong? {
        RankedSong.all(player).first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Year in Review", systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Text(seconds < 1 ? "Nothing yet" : StatsView.big(seconds))
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text("\(year)")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.8))
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(LinearGradient(colors: [.iconPink, .iconPurple],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(alignment: .topTrailing) {
                            Circle().fill(.white.opacity(0.12)).frame(width: 170, height: 170).offset(x: 55, y: -75)
                        }
                        .clipShape(.rect(cornerRadius: 26, style: .continuous))
                }
                .accessibilityElement(children: .combine)

                if years.count > 1 {
                    Picker("Year", selection: $year) {
                        ForEach(years, id: \.self) { Text(String($0)).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                HStack(spacing: 12) {
                    LibraryStat(icon: "calendar", value: "\(days.count)", label: "Days")
                    LibraryStat(icon: "hourglass", value: Fmt.total(seconds / Double(max(1, days.count))), label: "Per Day")
                    LibraryStat(icon: "trophy.fill", value: best.map { Fmt.total($0.value) } ?? "–", label: "Best Day")
                }

                SettingsGroup("Highlights", footer: "Top lists are all-time; the numbers above are for \(year).") {
                    SettingsCard {
                        if let top {
                            HStack(spacing: 12) {
                                ArtworkView(url: top.track.url, size: 48, radius: 6)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Top Song").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                    Text(top.track.title).lineLimit(1)
                                    Text(top.track.artist).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer(minLength: 0)
                                Text("\(top.plays) plays").font(.subheadline.weight(.semibold)).monospacedDigit()
                            }
                            .padding(.vertical, 12)
                        }
                        CardDivider()
                        if let best, let date = StatsView.date(fromKey: best.key) {
                            HStack(spacing: 12) {
                                IconTile(systemImage: "sun.max.fill", colors: [.orange, .yellow])
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Biggest Day")
                                    Text(date.formatted(date: .complete, time: .omitted)).font(.footnote).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                Text(Fmt.total(best.value)).font(.subheadline.weight(.semibold)).monospacedDigit()
                            }
                            .padding(.vertical, 12)
                        }
                    }
                }

                ShareLink(item: shareText) {
                    Label("Share Your Year", systemImage: "square.and.arrow.up")
                        .font(.body.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22, style: .continuous))
                }
                .buttonStyle(CardPressStyle())
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Year in Review")
    }

    private var shareText: String {
        let total = StatsView.big(seconds)
        let topSong = top.map { "\($0.track.title) by \($0.track.artist)" } ?? "nothing yet"
        return "My \(year) in music on Pulse: \(total) across \(days.count) days. On repeat: \(topSong)."
    }
}

// MARK: - Heatmap

struct HeatmapView: View {
    @Environment(Player.self) private var player
    @State private var selected: Date?

    private var weeks: [[Date?]] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let weekday = cal.component(.weekday, from: today)
        let end = cal.date(byAdding: .day, value: 7 - weekday, to: today) ?? today
        var days: [Date?] = []
        for i in stride(from: 370, through: 0, by: -1) {
            days.append(cal.date(byAdding: .day, value: -i, to: end))
        }
        var out: [[Date?]] = []
        var i = 0
        while i < days.count {
            out.append(Array(days[i..<min(i + 7, days.count)]))
            i += 7
        }
        return out
    }

    private var maxDay: Double {
        max(player.stats.days.values.max() ?? 0, 600)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SettingsGroup("The Last Twelve Months", footer: "Each square is a day. Tap one to see its time.") {
                    SettingsCard {
                        ScrollView(.horizontal) {
                            HStack(alignment: .top, spacing: 4) {
                                ForEach(weeks.indices, id: \.self) { w in
                                    VStack(spacing: 4) {
                                        ForEach(0..<7, id: \.self) { d in
                                            cell(weeks[w].indices.contains(d) ? weeks[w][d] : nil)
                                        }
                                    }
                                }
                            }
                            .padding(.vertical, 14)
                        }
                        .scrollIndicators(.hidden)
                    }
                }

                if let selected {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(selected.formatted(date: .complete, time: .omitted))
                            .font(.headline)
                        Text(player.stats.days[ListenStats.dayKey(selected)].map { Fmt.total($0) } ?? "No music that day")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)
                }

                HStack(spacing: 6) {
                    Text("Less").font(.caption).foregroundStyle(.secondary)
                    ForEach(0..<4, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.pulse.opacity(0.2 + Double(i) * 0.25))
                            .frame(width: 14, height: 14)
                    }
                    Text("More").font(.caption).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)
                .accessibilityHidden(true)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Heatmap")
    }

    @ViewBuilder
    private func cell(_ date: Date?) -> some View {
        if let date {
            let value = player.stats.days[ListenStats.dayKey(date)] ?? 0
            RoundedRectangle(cornerRadius: 3)
                .fill(value > 0 ? Color.pulse.opacity(0.25 + 0.75 * min(1, value / maxDay))
                                : Color(.tertiarySystemFill))
                .frame(width: 14, height: 14)
                .overlay {
                    if let selected, Calendar.current.isDate(selected, inSameDayAs: date) {
                        RoundedRectangle(cornerRadius: 3).strokeBorder(Color.primary, lineWidth: 1.5)
                    }
                }
                .onTapGesture { selected = date }
                .accessibilityLabel(date.formatted(date: .long, time: .omitted))
                .accessibilityValue(Text(value > 0 ? Fmt.total(value) : "No music"))
        } else {
            Color.clear.frame(width: 14, height: 14)
        }
    }
}

// MARK: - Hours

struct HourlyView: View {
    @Environment(Player.self) private var player
    @State private var hour: Int?

    private var values: [Double] {
        (0..<24).map { player.stats.hours[String($0)] ?? 0 }
    }

    var body: some View {
        let maxValue = max(values.max() ?? 0, 600)
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                SettingsGroup("By Hour of Day", footer: "Bars are your listening time in each hour, all-time.") {
                    SettingsCard {
                        HStack(alignment: .bottom, spacing: 3) {
                            ForEach(0..<24, id: \.self) { i in
                                VStack(spacing: 6) {
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(hour == i ? Color.pulse : Color.pulse.opacity(0.35))
                                        .frame(height: max(4, 150 * values[i] / maxValue))
                                    if i % 6 == 0 {
                                        Text(label(i)).font(.system(size: 8)).foregroundStyle(.secondary)
                                    } else {
                                        Text(" ").font(.system(size: 8))
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .contentShape(.rect)
                                .onTapGesture { hour = i }
                            }
                        }
                        .frame(height: 178, alignment: .bottom)
                        .padding(.vertical, 16)
                    }
                }

                if let hour {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(label(hour)) — \(longLabel(hour))").font(.headline)
                        Text(values[hour] > 0 ? Fmt.total(values[hour]) : "No music in this hour")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)
                } else {
                    Text("Tap a bar to see how much you listened in that hour.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("When You Listen")
    }

    private func label(_ h: Int) -> String {
        let hour = h % 12 == 0 ? 12 : h % 12
        return "\(hour)\(h < 12 ? "a" : "p")"
    }

    private func longLabel(_ h: Int) -> String {
        let comps = DateComponents(hour: h)
        let date = Calendar.current.date(from: comps) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }
}

// MARK: - Goals

struct GoalsView: View {
    @Environment(Player.self) private var player
    @AppStorage("weeklyGoalMinutes") private var goal = 300

    private var weekSeconds: Double {
        let cal = Calendar.current
        return (0..<7).reduce(0) { sum, i in
            let d = cal.date(byAdding: .day, value: -i, to: .now) ?? .now
            return sum + (player.stats.days[ListenStats.dayKey(d)] ?? 0)
        }
    }

    private var progress: Double {
        min(1, weekSeconds / Double(max(goal, 1) * 60))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                SettingsGroup("This Week") {
                    SettingsCard {
                        HStack(spacing: 20) {
                            ZStack {
                                Circle()
                                    .stroke(Color(.tertiarySystemFill), lineWidth: 12)
                                Circle()
                                    .trim(from: 0, to: progress)
                                    .stroke(LinearGradient(colors: [.iconPink, .iconPurple],
                                                           startPoint: .top, endPoint: .bottom),
                                            style: StrokeStyle(lineWidth: 12, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                                VStack(spacing: 0) {
                                    Text("\(Int(progress * 100))%")
                                        .font(.title2.bold().monospacedDigit())
                                    Text("of goal").font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            .frame(width: 116, height: 116)
                            .padding(.vertical, 16)

                            VStack(alignment: .leading, spacing: 6) {
                                Text(Fmt.total(weekSeconds)).font(.title3.bold())
                                Text("of \(Fmt.total(Double(goal * 60)))").font(.footnote).foregroundStyle(.secondary)
                                Text(progress >= 1 ? "Goal reached. Nice one." : "\(Fmt.total(Double(goal * 60) - weekSeconds)) to go")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(progress >= 1 ? Color.green : Color.pulse)
                            }
                            Spacer(minLength: 0)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }

                SettingsGroup("Weekly Goal", footer: "Your last seven days, today included.") {
                    SettingsCard {
                        Stepper(value: $goal, in: 30...3000, step: 30) {
                            HStack(spacing: 14) {
                                IconTile(systemImage: "target", colors: [.blue, .indigo])
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Target")
                                    Text("\(goal) minutes a week").font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.vertical, 10)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Weekly Goal")
        .onAppear { player.logListening() }
    }
}

// MARK: - Top lists

struct RankedSong: Identifiable {
    let id: String
    let track: Track
    let seconds: Double
    let plays: Int

    @MainActor
    static func all(_ player: Player) -> [RankedSong] {
        player.tracks.compactMap { t in
            let key = t.url.lastPathComponent
            let seconds = player.stats.songs[key] ?? 0
            let plays = player.stats.songPlays[key] ?? 0
            guard seconds > 0 || plays > 0 else { return nil }
            return RankedSong(id: key, track: t, seconds: seconds, plays: plays)
        }
        .sorted { ($0.plays, $0.seconds) > ($1.plays, $1.seconds) }
    }
}

struct TopSongsView: View {
    @Environment(Player.self) private var player

    private var ranked: [RankedSong] { RankedSong.all(player) }

    var body: some View {
        Group {
            if ranked.isEmpty {
                ContentUnavailableView("No Plays Yet", systemImage: "music.note",
                                       description: Text("Play some songs and they'll rank up here."))
            } else {
                List {
                    ForEach(Array(ranked.enumerated()), id: \.offset) { i, entry in
                        Button {
                            if !MenuGuard.swallowTap() {
                                Haptic.tap()
                                player.play(entry.track, in: ranked.map(\.track))
                            }
                        } label: {
                            HStack(spacing: 12) {
                                Text("\(i + 1)")
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .frame(width: 22)
                                ArtworkView(url: entry.track.url, size: 44, radius: 6)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(entry.track.title).foregroundStyle(.primary).lineLimit(1)
                                    Text(entry.track.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer(minLength: 6)
                                VStack(alignment: .trailing, spacing: 1) {
                                    Text("\(entry.plays)").font(.subheadline.weight(.semibold).monospacedDigit())
                                    Text(Fmt.total(entry.seconds)).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 3)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Top Songs")
    }
}

struct TopArtistsView: View {
    @Environment(Player.self) private var player

    private var rows: [(name: String, seconds: Double, plays: Int, cover: URL?)] {
        let s = player.stats
        return s.artists.sorted { $0.value > $1.value }.compactMap { name, seconds in
            let tracks = player.tracks.filter { ($0.artist.isEmpty ? "Unknown Artist" : $0.artist) == name }
            guard !tracks.isEmpty else { return nil }
            let plays = tracks.reduce(0) { $0 + (s.songPlays[$1.url.lastPathComponent] ?? 0) }
            let cover = tracks.max { (s.songs[$0.url.lastPathComponent] ?? 0) < (s.songs[$1.url.lastPathComponent] ?? 0) }?.url
            return (name: name, seconds: seconds, plays: plays, cover: cover)
        }
    }

    var body: some View {
        List {
            ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                HStack(spacing: 12) {
                    Text("\(i + 1)")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 22)
                    ArtworkView(url: row.cover, size: 44, radius: 22)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(row.name).lineLimit(1)
                        Text("\(row.plays) plays").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 6)
                    Text(Fmt.total(row.seconds)).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                }
                .padding(.vertical, 3)
            }
        }
        .listStyle(.plain)
        .navigationTitle("Top Artists")
        .overlay {
            if rows.isEmpty {
                ContentUnavailableView("No Artists Yet", systemImage: "music.mic")
            }
        }
    }
}

struct TopAlbumsView: View {
    @Environment(Player.self) private var player
    @State private var index = TagIndex.shared

    private struct Rank: Identifiable {
        let id: String
        let album: AlbumGroup
        let seconds: Double
        let plays: Int
    }

    private var rows: [Rank] {
        let s = player.stats
        return index.albums(player.tracks).compactMap { album in
            let seconds = album.tracks.reduce(0) { $0 + (s.songs[$1.url.lastPathComponent] ?? 0) }
            let plays = album.tracks.reduce(0) { $0 + (s.songPlays[$1.url.lastPathComponent] ?? 0) }
            guard seconds > 0 || plays > 0 else { return nil }
            return Rank(id: album.id, album: album, seconds: seconds, plays: plays)
        }
        .sorted { ($0.seconds, $0.plays) > ($1.seconds, $1.plays) }
    }

    var body: some View {
        List {
            ForEach(rows) { row in
                NavigationLink { AlbumDetailView(album: row.album) } label: {
                    HStack(spacing: 12) {
                        ArtworkView(url: row.album.tracks.first?.url, size: 48, radius: 6)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(row.album.title).foregroundStyle(.primary).lineLimit(1)
                            Text(row.album.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        Text(Fmt.total(row.seconds)).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                    }
                    .padding(.vertical, 3)
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle("Top Albums")
        .task { index.scan(player.tracks) }
        .overlay {
            if rows.isEmpty {
                ContentUnavailableView("No Albums Yet", systemImage: "square.stack")
            }
        }
    }
}

struct TopGenresView: View {
    @Environment(Player.self) private var player
    @State private var index = TagIndex.shared

    private struct Rank: Identifiable {
        let id: String
        let genre: GenreGroup
        let seconds: Double
        let plays: Int
    }

    private var rows: [Rank] {
        let s = player.stats
        return index.genres(player.tracks).compactMap { genre in
            let seconds = genre.tracks.reduce(0) { $0 + (s.songs[$1.url.lastPathComponent] ?? 0) }
            let plays = genre.tracks.reduce(0) { $0 + (s.songPlays[$1.url.lastPathComponent] ?? 0) }
            guard seconds > 0 || plays > 0 else { return nil }
            return Rank(id: genre.id, genre: genre, seconds: seconds, plays: plays)
        }
        .sorted { ($0.seconds, $0.plays) > ($1.seconds, $1.plays) }
    }

    var body: some View {
        List {
            ForEach(rows) { row in
                NavigationLink { GenreDetailView(genre: row.genre) } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().fill(LinearGradient(colors: [.iconPink, .iconPurple],
                                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                            Image(systemName: "guitars.fill").font(.caption).foregroundStyle(.white)
                        }
                        .frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(row.genre.name).foregroundStyle(.primary).lineLimit(1)
                            Text("\(row.plays) plays").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 6)
                        Text(Fmt.total(row.seconds)).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                    }
                    .padding(.vertical, 3)
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle("Top Genres")
        .task { index.scan(player.tracks) }
        .overlay {
            if rows.isEmpty {
                ContentUnavailableView("No Genres Yet", systemImage: "guitars")
            }
        }
    }
}
