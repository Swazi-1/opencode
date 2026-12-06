import SwiftUI
import UniformTypeIdentifiers

// MARK: - Settings

/// The gear button. Cards instead of a plain list: your listening on top, then each group of options as one
/// rounded card, with small live previews (crossfade, player color) so every setting shows what it does.
struct SettingsView: View {
    @Environment(Player.self) private var player
    @Environment(\.dismiss) private var dismiss
    @AppStorage("alwaysShuffle") private var alwaysShuffle = false
    @AppStorage("crossfade") private var crossfade = 0.0
    @AppStorage("haptics") private var haptics = true
    @AppStorage("coverColor") private var coverColor = true
    @AppStorage("keepAwake") private var keepAwake = false
    @AppStorage("appearance") private var appearance = ThemeMode.system.rawValue
    @AppStorage("accent") private var accent = AppAccent.pulse.rawValue
    @State private var exporting = false
    @State private var exportDoc: StatsDocument?
    @State private var importing = false
    @State private var pendingImport: ListenStats?
    @State private var importFailed = false
    @State private var storage: Int64?

    /// Shown in the "From Cover" preview when nothing is playing.
    private static let samplePurple = Color(hue: 0.74, saturation: 0.55, brightness: 0.4)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    NavigationLink { StatsView() } label: { ListeningCard(stats: player.stats) }
                        .buttonStyle(CardPressStyle())
                        .accessibilityHint("Opens Listening Stats")

                    SettingsGroup("Playback") {
                        SettingsCard {
                            SettingsToggle(icon: "shuffle", colors: [.orange, .pink], title: "Always Shuffle",
                                           subtitle: "Every song you tap plays shuffled", isOn: $alwaysShuffle)
                            CardDivider()
                            CrossfadeControl(seconds: $crossfade)
                            CardDivider()
                            NavigationLink { EqualizerView() } label: { EqualizerRow() }
                                .buttonStyle(CardPressStyle())
                                .accessibilityHint("Opens the Equalizer")
                            CardDivider()
                            SettingsToggle(icon: "sun.max.fill", colors: [.orange, .yellow], title: "Keep Screen Awake",
                                           subtitle: "While the full player is open", isOn: $keepAwake)
                        }
                    }

                    SettingsGroup("Appearance") {
                        SettingsCard {
                            HStack(spacing: 14) {
                                IconTile(systemImage: "circle.lefthalf.filled", colors: [.indigo, .purple])
                                Text("Theme")
                                Spacer(minLength: 8)
                                Picker("Theme", selection: $appearance) {
                                    ForEach(ThemeMode.allCases) { Text($0.title).tag($0.rawValue) }
                                }
                                .pickerStyle(.menu)
                                .tint(.secondary)
                            }
                            .padding(.vertical, 10)
                            CardDivider()
                            AccentPicker(raw: $accent)
                        }
                    }

                    SettingsGroup("Browse & Organize", footer: "Albums, artists and genres come from the tags inside your songs and are read once in the background.") {
                        SettingsCard {
                            NavigationLink { BrowseContent() } label: {
                                ExtraNavRow(icon: "square.grid.2x2.fill", colors: [.blue, .indigo], title: "Browse",
                                            subtitle: "Albums, artists, genres and search")
                            }
                            .buttonStyle(CardPressStyle())
                            CardDivider()
                            NavigationLink { PlaylistsView() } label: {
                                ExtraNavRow(icon: "music.note.list", colors: [.purple, .indigo], title: "Playlists",
                                            subtitle: "Your lists and smart playlists")
                            }
                            .buttonStyle(CardPressStyle())
                            CardDivider()
                            NavigationLink { InsightsView() } label: {
                                ExtraNavRow(icon: "chart.bar.xaxis", colors: [.green, .teal], title: "Insights",
                                            subtitle: "Heatmap, year in review, goals")
                            }
                            .buttonStyle(CardPressStyle())
                            CardDivider()
                            NavigationLink { ToolsView() } label: {
                                ExtraNavRow(icon: "wrench.and.screwdriver.fill", colors: [.gray, .blue], title: "Tools",
                                            subtitle: "Duplicates, covers, backups")
                            }
                            .buttonStyle(CardPressStyle())
                        }
                    }

                    SettingsGroup("Look and Feel") {
                        SettingsCard {
                            PlayerLookPicker(coverColor: $coverColor,
                                             sample: player.current == nil ? Self.samplePurple : player.background)
                            CardDivider()
                            SettingsToggle(icon: "hand.tap.fill", colors: [.teal, .blue], title: "Haptics",
                                           subtitle: "Little taps on buttons and swipes", isOn: $haptics)
                        }
                    }

                    SettingsGroup("Backup", footer: "Export saves your listening stats as a file (Files, iCloud Drive, AirDrop). Import brings them back, on this iPhone or a new one.") {
                        HStack(spacing: 12) {
                            Button {
                                player.logListening()
                                exportDoc = StatsDocument(data: player.stats.exported())
                                exporting = true
                            } label: {
                                ActionTile(icon: "square.and.arrow.up", title: "Export Stats", subtitle: "Save a backup file")
                            }
                            .buttonStyle(CardPressStyle())
                            .fileExporter(isPresented: $exporting, document: exportDoc, contentType: .json,
                                          defaultFilename: "Pulse Listening Stats \(Date.now.formatted(.iso8601.year().month().day()))") { r in
                                if case .success = r { Haptic.success() }
                            }

                            Button { importing = true } label: {
                                ActionTile(icon: "square.and.arrow.down", title: "Import Stats", subtitle: "Add to or replace yours")
                            }
                            .buttonStyle(CardPressStyle())
                            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { r in
                                guard case .success(let url) = r else { return }
                                let ok = url.startAccessingSecurityScopedResource()
                                defer { if ok { url.stopAccessingSecurityScopedResource() } }
                                if let data = try? Data(contentsOf: url), let s = ListenStats.imported(from: data) {
                                    pendingImport = s
                                } else {
                                    importFailed = true
                                }
                            }
                        }
                    }

                    SettingsGroup("Library") {
                        HStack(spacing: 12) {
                            LibraryStat(icon: "music.note", value: "\(player.tracks.count)",
                                        label: player.tracks.count == 1 ? "Song" : "Songs")
                            LibraryStat(icon: "star.fill", value: "\(player.favorites.count)",
                                        label: player.favorites.count == 1 ? "Favorite" : "Favorites")
                            NavigationLink { StorageView() } label: {
                                LibraryStat(icon: "internaldrive.fill",
                                            value: storage.map { $0.formatted(.byteCount(style: .file)) } ?? "–",
                                            label: "Storage")
                            }
                            .buttonStyle(CardPressStyle())
                            .accessibilityHint("Shows what is using storage")
                        }
                    }

                    AboutFooter()
                }
                .padding(.horizontal, 18)
                .padding(.top, 6)
                .padding(.bottom, 30)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
            .confirmationDialog("Import Listening Stats?",
                                isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } }),
                                titleVisibility: .visible, presenting: pendingImport) { s in
                Button("Add to My Stats") { player.importStats(s, merge: true); Haptic.success() }
                Button("Replace My Stats", role: .destructive) { player.importStats(s, merge: false); Haptic.success() }
            } message: { s in
                Text("This file has \(StatsView.time(s.seconds)) of listening and \(s.plays) plays.")
            }
            .alert("Can't Import", isPresented: $importFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("That file isn't a Pulse listening stats export.")
            }
        }
        .tint(AppAccent.named(accent).color)
        .songStatsSheet(player)
        .modifier(DeleteConfirm(active: true))
        .onAppear { player.logListening() }
        .task(id: player.tracks.count) { storage = await player.storageBreakdown().used }
        .onChange(of: alwaysShuffle) { _, on in
            Haptic.select()
            if on, !player.shuffle { player.toggleShuffle() }
        }
        .onChange(of: haptics) { Haptic.select() }
        // A new crossfade length counts for the song that's playing too, not only from the next one.
        .onChange(of: crossfade) { Haptic.select(); player.refreshPlan() }
        .onChange(of: coverColor) { Haptic.select() }
        .onChange(of: appearance) { Haptic.select() }
        .onChange(of: accent) { Haptic.select() }
    }
}

// MARK: - Building blocks

/// A bold heading over a card or a row of tiles, with optional small print under it.
struct SettingsGroup<Content: View>: View {
    let title: String
    let footer: String?
    let content: Content

    init(_ title: String, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.title3.bold())
                .padding(.leading, 4)
                .accessibilityAddTraits(.isHeader)
            content
            if let footer {
                Text(footer)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
        }
    }
}

struct SettingsCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .padding(.horizontal, 16)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22, style: .continuous))
    }
}

/// Lines up with the text, not the icon, like the system's own dividers.
struct CardDivider: View {
    var body: some View { Divider().padding(.leading, 46) }
}

/// A small colored square with a white symbol.
struct IconTile: View {
    let systemImage: String
    let colors: [Color]

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: .rect(cornerRadius: 9, style: .continuous))
            .accessibilityHidden(true)
    }
}

private struct SettingsToggle: View {
    let icon: String
    let colors: [Color]
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 14) {
                IconTile(systemImage: icon, colors: colors)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(subtitle).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .tint(.pulse)
        .padding(.vertical, 12)
    }
}

/// Cards dip slightly when pressed.
struct CardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

// MARK: - Listening card

/// Lifetime listening, the streak and this week as little bars (today on the right). Opens Listening Stats.
private struct ListeningCard: View {
    let stats: ListenStats

    var body: some View {
        let cal = Calendar.current
        let week: [Double] = (0..<7).map { i in
            let d = cal.date(byAdding: .day, value: i - 6, to: .now) ?? .now
            return stats.days[ListenStats.dayKey(d)] ?? 0
        }
        let top = max(week.max() ?? 0, 60)
        let streak = StatsView.streak(stats)
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Label("Your Listening", systemImage: "waveform")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                Text(stats.seconds < 1 ? "Nothing yet" : StatsView.big(stats.seconds))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Label(streak == 1 ? "1 day streak" : "\(streak) day streak", systemImage: "flame.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(0..<7, id: \.self) { i in
                    Capsule()
                        .fill(.white.opacity(i == 6 ? 1 : 0.5))
                        .frame(width: 8, height: CGFloat(max(6, 58 * week[i] / top)))
                }
            }
            .frame(height: 58, alignment: .bottom)
            .accessibilityHidden(true)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(.white.opacity(0.7))
        }
        .padding(18)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [.iconPink, .iconPurple], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .topTrailing) {
                    Circle().fill(.white.opacity(0.12)).frame(width: 160, height: 160).offset(x: 50, y: -70)
                }
                .clipShape(.rect(cornerRadius: 26, style: .continuous))
        }
        .contentShape(.rect(cornerRadius: 26))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Crossfade

private struct CrossfadeControl: View {
    @Binding var seconds: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                IconTile(systemImage: "wave.3.right", colors: [.cyan, .blue])
                VStack(alignment: .leading, spacing: 2) {
                    Text("Crossfade")
                    Text(seconds < 1 ? "Off: songs play back to back, gapless" : "Each song blends into the next")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(seconds < 1 ? "Gapless" : "\(Int(seconds)) s")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Color.pulse)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.pulse.opacity(0.15), in: .capsule)
                    .contentTransition(.numericText())
            }
            CrossfadeDiagram(seconds: seconds)
            Slider(value: $seconds, in: 0...12, step: 1) { Text("Crossfade") }
                .tint(.pulse)
        }
        .padding(.vertical, 14)
        .animation(.snappy, value: seconds)
    }
}

/// Two songs on a timeline: the end of the first fades out over the start of the second by the crossfade length.
private struct CrossfadeDiagram: View {
    let seconds: Double

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let overlap = w * 0.3 * CGFloat(min(max(seconds, 0), 12)) / 12
            let gap: CGFloat = seconds < 1 ? 6 : 0
            let bar = max((w + overlap - gap) / 2, 1)
            let fade = min(overlap / bar, 1)
            ZStack(alignment: .topLeading) {
                Capsule()
                    .fill(LinearGradient(stops: [.init(color: .iconPurple, location: 0),
                                                 .init(color: .iconPurple, location: 1 - fade),
                                                 .init(color: .iconPurple.opacity(0.12), location: 1)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: bar, height: 14)
                Capsule()
                    .fill(LinearGradient(stops: [.init(color: .iconPink.opacity(0.12), location: 0),
                                                 .init(color: .iconPink, location: fade),
                                                 .init(color: .iconPink, location: 1)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: bar, height: 14)
                    .offset(x: bar - overlap + gap, y: 20)
            }
        }
        .frame(height: 34)
        .accessibilityHidden(true)
    }
}

// MARK: - Player color

/// Two mini players side by side: pick the look by tapping it.
private struct PlayerLookPicker: View {
    @Binding var coverColor: Bool
    let sample: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                IconTile(systemImage: "paintpalette.fill", colors: [.purple, .indigo])
                VStack(alignment: .leading, spacing: 2) {
                    Text("Player Color")
                    Text("The full player's background").font(.footnote).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 12) {
                option("From Cover", color: sample, selected: coverColor) { coverColor = true }
                option("Plain", color: Color(white: 0.32), selected: !coverColor) { coverColor = false }
            }
        }
        .padding(.vertical, 14)
    }

    private func option(_ title: String, color: Color, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                PlayerPreview(color: color)
                    .frame(height: 104)
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Color.pulse, lineWidth: selected ? 3 : 0)
                    }
                HStack(spacing: 6) {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? Color.pulse : Color.secondary)
                    Text(title).font(.subheadline.weight(.medium)).foregroundStyle(Color.primary)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(CardPressStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .animation(.snappy(duration: 0.2), value: selected)
    }
}

/// A tiny drawing of the full player: cover, title, artist and progress bar on the background color.
private struct PlayerPreview: View {
    let color: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(LinearGradient(colors: [color, color.mix(with: .black, by: 0.45)], startPoint: .top, endPoint: .bottom))
            .overlay {
                VStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(LinearGradient(colors: [.iconPink, .iconPurple], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 38, height: 38)
                        .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                    Capsule().fill(.white.opacity(0.85)).frame(width: 44, height: 4).padding(.top, 3)
                    Capsule().fill(.white.opacity(0.45)).frame(width: 30, height: 3)
                    Capsule().fill(.white.opacity(0.3)).frame(width: 60, height: 2).padding(.top, 3)
                }
            }
            .animation(.easeInOut(duration: 0.4), value: color)
    }
}

// MARK: - Tiles

private struct ActionTile: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.pulse)
                .frame(width: 40, height: 40)
                .background(Color.pulse.opacity(0.15), in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Color.primary)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20, style: .continuous))
        .contentShape(.rect(cornerRadius: 20))
    }
}

struct LibraryStat: View {
    let icon: String
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.pulse)
            Text(value)
                .font(.title3.bold().monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Storage

/// Settings → Library → Storage: what Pulse keeps on the iPhone, broken down by kind.
struct StorageView: View {
    @Environment(Player.self) private var player
    @State private var breakdown: Player.StorageBreakdown?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                StorageHero(breakdown: breakdown)

                if let b = breakdown {
                    SettingsGroup("What's Using Space",
                                  footer: "Songs are kept exactly as you added them, so the music row is mostly the original files. Deleting a song removes its file, cover and lyrics together.") {
                        SettingsCard {
                            ForEach(StoragePart.allCases.indices, id: \.self) { i in
                                let part = StoragePart.allCases[i]
                                if i > 0 { CardDivider() }
                                StorageRow(part: part, bytes: part.bytes(in: b),
                                           share: storageShare(part.bytes(in: b), of: b.used))
                            }
                        }
                    }
                } else {
                    ProgressView()
                        .tint(.pulse)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Storage")
        .navigationBarTitleDisplayMode(.inline)
        .task { breakdown = await player.storageBreakdown() }
    }
}

private enum StoragePart: CaseIterable {
    case music, lyrics, artwork, other

    var title: String {
        switch self {
        case .music: "Music"
        case .lyrics: "Lyrics"
        case .artwork: "Cover Art"
        case .other: "App Data"
        }
    }

    var subtitle: String {
        switch self {
        case .music: "Your songs, at their original quality"
        case .lyrics: "Timed or plain, saved for offline"
        case .artwork: "Small copies for lists and the mini player"
        case .other: "Saved library and queue files"
        }
    }

    var icon: String {
        switch self {
        case .music: "music.note"
        case .lyrics: "quote.bubble.fill"
        case .artwork: "photo.fill"
        case .other: "doc.fill"
        }
    }

    var colors: [Color] {
        switch self {
        case .music: [.pink, .purple]
        case .lyrics: [.teal, .blue]
        case .artwork: [.orange, .pink]
        case .other: [.gray, .indigo]
        }
    }

    func bytes(in b: Player.StorageBreakdown) -> Int64 {
        switch self {
        case .music: b.music
        case .lyrics: b.lyrics
        case .artwork: b.artwork
        case .other: b.other
        }
    }
}

/// The total on the pink-to-purple card, a colored bar of the four kinds, and the free space left.
private struct StorageHero: View {
    let breakdown: Player.StorageBreakdown?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Pulse Storage", systemImage: "internaldrive.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.85))
            Text(breakdown.map { $0.used.formatted(.byteCount(style: .file)) } ?? "–")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            if let b = breakdown {
                Text("\(b.free.formatted(.byteCount(style: .file))) free on this iPhone")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white.opacity(0.75))

                StorageBar(breakdown: b)
                    .frame(height: 12)
                    .padding(.top, 14)

                HStack(spacing: 14) {
                    ForEach(StoragePart.allCases, id: \.self) { part in
                        HStack(spacing: 5) {
                            Circle()
                                .fill(part.colors[0])
                                .frame(width: 7, height: 7)
                            Text(part.title)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.8))
                                .lineLimit(1)
                        }
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [.iconPink, .iconPurple], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .topTrailing) {
                    Circle().fill(.white.opacity(0.12)).frame(width: 180, height: 180).offset(x: 60, y: -80)
                }
                .clipShape(.rect(cornerRadius: 26, style: .continuous))
        }
        .accessibilityElement(children: .combine)
    }
}

/// A stacked bar: each kind gets a slice as big as its share of the total.
private struct StorageBar: View {
    let breakdown: Player.StorageBreakdown

    var body: some View {
        let parts = StoragePart.allCases.filter { $0.bytes(in: breakdown) > 0 }
        let total = max(CGFloat(breakdown.used), 1)
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18))
                HStack(spacing: 2) {
                    ForEach(parts, id: \.self) { part in
                        let w = max(3, g.size.width * CGFloat(part.bytes(in: breakdown)) / total)
                        Rectangle()
                            .fill(part.colors[0])
                            .frame(width: w)
                    }
                }
            }
            .clipShape(.capsule)
        }
        .accessibilityHidden(true)
    }
}

private struct StorageRow: View {
    let part: StoragePart
    let bytes: Int64
    let share: String

    var body: some View {
        HStack(spacing: 14) {
            IconTile(systemImage: part.icon, colors: part.colors)
            VStack(alignment: .leading, spacing: 2) {
                Text(part.title)
                Text(part.subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(bytes.formatted(.byteCount(style: .file)))
                    .font(.body.weight(.semibold).monospacedDigit())
                Text(share)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}

/// "24%" (or "<1%" for a tiny slice), of the whole Pulse folder.
private func storageShare(_ part: Int64, of total: Int64) -> String {
    guard total > 0 else { return "0%" }
    let p = Double(part) / Double(total)
    if part > 0, p < 0.005 { return "<1%" }
    return p.formatted(.percent.precision(.fractionLength(0)))
}


private struct AboutFooter: View {
    var body: some View {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "3.0"
        VStack(spacing: 8) {
            Image("AppLogo")
                .resizable()
                .frame(width: 56, height: 56)
                .clipShape(.rect(cornerRadius: 13, style: .continuous))
                .accessibilityHidden(true)
            Text("Pulse").font(.headline)
            Text("Version \(version)").font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .accessibilityElement(children: .combine)
    }
}

/// The tint swatches in Settings → Appearance.
private struct AccentPicker: View {
    @Binding var raw: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                IconTile(systemImage: "paintbrush.fill", colors: [.pink, .purple])
                VStack(alignment: .leading, spacing: 2) {
                    Text("Accent Color")
                    Text("Buttons, links and sliders").font(.footnote).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 14) {
                ForEach(AppAccent.allCases) { accent in
                    Button {
                        raw = accent.rawValue
                        Haptic.select()
                    } label: {
                        Circle()
                            .fill(accent.color)
                            .frame(width: 26, height: 26)
                            .overlay {
                                Circle().strokeBorder(.white, lineWidth: raw == accent.rawValue ? 3 : 0)
                            }
                            .overlay {
                                Circle()
                                    .strokeBorder(Color.primary.opacity(raw == accent.rawValue ? 0.4 : 0.08), lineWidth: 1)
                                    .padding(-3)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(accent.title)
                    .accessibilityAddTraits(raw == accent.rawValue ? .isSelected : [])
                }
            }
        }
        .padding(.vertical, 14)
    }
}
