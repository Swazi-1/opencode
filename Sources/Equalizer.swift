import AVFoundation
import SwiftUI

// MARK: - Settings

/// The ten-band equalizer's settings, saved in UserDefaults and applied to the shared audio engine.
/// Apple's own `AVAudioUnitEQ` does the work: new gains take effect while the song is playing, no restart.
struct Equalizer: Equatable {
    static let bandCount = 10
    /// Centre frequencies (Hz), bass on the left. About an octave apart, like a graphic EQ.
    static let frequencies: [Float] = [32, 64, 125, 250, 500, 1_000, 2_000, 4_000, 8_000, 16_000]
    static let labels = ["32", "64", "125", "250", "500", "1K", "2K", "4K", "8K", "16K"]
    static let minGain: Float = -12
    static let maxGain: Float = 12

    var enabled: Bool
    var preset: Preset
    /// One gain in dB per band (bass → treble).
    var gains: [Float]

    init(enabled: Bool = false, preset: Preset = .flat,
         gains: [Float] = Array(repeating: 0, count: bandCount)) {
        self.enabled = enabled
        self.preset = preset
        self.gains = Self.fixed(gains)
    }

    /// Pulls the whole curve down a little when a band is boosted, so loud songs don't clip.
    var preamp: Float { -max(0, gains.max() ?? 0) * 0.5 }

    static func fixed(_ g: [Float]) -> [Float] {
        var out = Array(g.prefix(bandCount)).map { min(max($0, minGain), maxGain) }
        if out.count < bandCount { out += Array(repeating: 0, count: bandCount - out.count) }
        return out
    }

    static func load() -> Equalizer {
        let d = UserDefaults.standard
        let preset = Preset(rawValue: d.string(forKey: "eqPreset") ?? "") ?? .flat
        let saved = (d.array(forKey: "eqGains") as? [Double])?.map(Float.init)
        let gains = (saved?.count == bandCount) ? saved! : preset.gains
        return Equalizer(enabled: d.bool(forKey: "eqEnabled"), preset: preset, gains: gains)
    }

    func save() {
        let d = UserDefaults.standard
        d.set(enabled, forKey: "eqEnabled")
        d.set(preset.rawValue, forKey: "eqPreset")
        d.set(gains.map(Double.init), forKey: "eqGains")
    }

    /// Line under the Settings row: the preset's name, or "Off".
    var subtitle: String { enabled ? preset.title : "Off" }
}

extension Equalizer {
    /// The ready-made curves. Gains in dB, 32 Hz on the left to 16 kHz on the right.
    enum Preset: String, CaseIterable, Identifiable {
        case flat, acoustic, bassBoost, bassReduce, trebleBoost, trebleReduce
        case vocal, rock, pop, jazz, classical, electronic, hipHop, loudness, podcast, custom

        var id: String { rawValue }

        var title: String {
            switch self {
            case .flat: "Flat"
            case .acoustic: "Acoustic"
            case .bassBoost: "Bass Boost"
            case .bassReduce: "Bass Reduce"
            case .trebleBoost: "Treble Boost"
            case .trebleReduce: "Treble Reduce"
            case .vocal: "Vocal"
            case .rock: "Rock"
            case .pop: "Pop"
            case .jazz: "Jazz"
            case .classical: "Classical"
            case .electronic: "Electronic"
            case .hipHop: "Hip-Hop"
            case .loudness: "Loudness"
            case .podcast: "Podcast"
            case .custom: "Custom"
            }
        }

        var gains: [Float] {
            switch self {
            case .flat:          [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
            case .acoustic:      [4, 3, 2, 1, 1, 1, 2, 3, 3, 2]
            case .bassBoost:     [8, 7, 5, 3, 1, 0, 0, 0, 0, 0]
            case .bassReduce:    [-6, -5, -4, -2, 0, 0, 0, 0, 0, 0]
            case .trebleBoost:   [0, 0, 0, 0, 0, 1, 3, 4, 5, 6]
            case .trebleReduce:  [0, 0, 0, 0, 0, -1, -3, -4, -5, -6]
            case .vocal:         [-3, -2, -1, 1, 3, 4, 4, 3, 1, 0]
            case .rock:          [5, 4, 3, 1, -1, -1, 1, 3, 4, 5]
            case .pop:           [-1, 0, 2, 3, 3, 2, 1, 1, 2, 2]
            case .jazz:          [4, 3, 2, 1, 0, -1, -1, 0, 2, 3]
            case .classical:     [4, 3, 2, 1, 0, 0, 0, 1, 2, 3]
            case .electronic:    [6, 5, 3, 1, -2, 0, 2, 4, 5, 6]
            case .hipHop:        [7, 6, 4, 1, 0, -1, 0, 1, 2, 3]
            case .loudness:      [6, 4, 1, 0, -2, -1, 1, 3, 5, 6]
            case .podcast:       [-6, -4, -2, 1, 3, 4, 3, 2, 0, -1]
            case .custom:        []
            }
        }
    }
}

// MARK: - Engine

/// One `AVAudioEngine` for the whole app. Every song plays through the main mixer, then a ten-band
/// `AVAudioUnitEQ`, then out. That is Apple's real-time equalizer, so dragging a slider is heard at once
/// and no file is ever re-encoded.
final class AudioEngine {
    static let shared = AudioEngine()

    let engine = AVAudioEngine()
    let equalizer = AVAudioUnitEQ(numberOfBands: Equalizer.bandCount)

    /// Stopped player nodes kept for reuse, each remembering the format it's wired up with.
    private var idle: [(node: AVAudioPlayerNode, format: AVAudioFormat)] = []

    private init() {
        engine.attach(equalizer)
        // mainMixer -> EQ -> output. The mixer already mixes every player node added later.
        let format = engine.mainMixerNode.outputFormat(forBus: 0)
        engine.connect(engine.mainMixerNode, to: equalizer, format: format)
        engine.connect(equalizer, to: engine.outputNode, format: format)
        apply(Equalizer.load())
    }

    /// Starts the engine if iOS stopped it (first play, after a call, after a route change).
    func prepare() {
        guard !engine.isRunning else { return }
        try? engine.start()
    }

    /// Copies the saved/slid curve onto the EQ unit. Cheap enough to call on every drag.
    func apply(_ settings: Equalizer) {
        equalizer.bypass = !settings.enabled
        equalizer.globalGain = settings.preamp
        for (i, band) in equalizer.bands.enumerated() where i < settings.gains.count {
            band.filterType = .parametric
            band.frequency = Equalizer.frequencies[i]
            band.bandwidth = 1.0
            band.gain = settings.gains[i]
            band.bypass = false
        }
    }

    /// A stopped player node wired into the mixer with `format`, reused when one is free so a long
    /// session doesn't pile up nodes.
    func borrow(format: AVAudioFormat) -> AVAudioPlayerNode {
        if let i = idle.firstIndex(where: { $0.format.isEqual(format) }) {
            let entry = idle.remove(at: i)
            entry.node.reset()
            return entry.node
        }
        let node = AVAudioPlayerNode()
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        return node
    }

    func giveBack(_ node: AVAudioPlayerNode, format: AVAudioFormat) {
        node.reset()
        idle.append((node, format))
    }
}

// MARK: - Screen

/// The Settings row that opens the equalizer: its icon, name, and the current preset (or "Off").
struct EqualizerRow: View {
    @AppStorage("eqEnabled") private var enabled = false
    @AppStorage("eqPreset") private var presetRaw = Equalizer.Preset.flat.rawValue

    private var subtitle: String {
        guard enabled else { return "Off" }
        return (Equalizer.Preset(rawValue: presetRaw) ?? .custom).title
    }

    var body: some View {
        HStack(spacing: 14) {
            IconTile(systemImage: "slider.vertical.3", colors: [.pink, .purple])
            VStack(alignment: .leading, spacing: 2) {
                Text("Equalizer")
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Settings → Playback → Equalizer: on/off, the presets, and ten sliders you drag like a mixing desk.
struct EqualizerView: View {
    @AppStorage("eqEnabled") private var enabled = false
    @AppStorage("eqPreset") private var presetRaw = Equalizer.Preset.flat.rawValue
    @State private var gains: [Double] = Equalizer.load().gains.map(Double.init)

    private var preset: Equalizer.Preset { Equalizer.Preset(rawValue: presetRaw) ?? .custom }

    private var settings: Equalizer {
        Equalizer(enabled: enabled, preset: preset, gains: gains.map(Float.init))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                hero
                master
                presets
                bands
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Equalizer")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { apply() }
        .onChange(of: enabled) { _, _ in apply() }
    }

    // MARK: Pieces

    private var hero: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Equalizer", systemImage: "slider.vertical.3")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.85))
            Text(enabled ? preset.title : "Off")
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.opacity)
            Text(enabled ? "10 bands · AVAudioUnitEQ" : "Turn it on to shape the sound")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [.iconPink, .iconPurple],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .topTrailing) {
                    Circle().fill(.white.opacity(0.12)).frame(width: 180, height: 180).offset(x: 60, y: -80)
                }
                .clipShape(.rect(cornerRadius: 26, style: .continuous))
        }
        .accessibilityElement(children: .combine)
    }

    private var master: some View {
        SettingsCard {
            Toggle(isOn: $enabled) {
                HStack(spacing: 14) {
                    IconTile(systemImage: "slider.vertical.3", colors: [.pink, .purple])
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Equalizer")
                        Text(enabled ? "On · \(preset.title)" : "Off")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .tint(.pulse)
            .padding(.vertical, 12)
        }
    }

    private var presets: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Presets")
                .font(.title3.bold())
                .padding(.leading, 4)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Equalizer.Preset.allCases) { p in
                        let on = presetRaw == p.rawValue
                        Button {
                            select(p)
                        } label: {
                            Text(p.title)
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .foregroundStyle(on ? Color.white : Color.primary)
                                .background(on ? Color.pulse : Color(.secondarySystemGroupedBackground), in: .capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
            }
        }
    }

    private var bands: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Bands")
                .font(.title3.bold())
                .padding(.leading, 4)
            HStack(spacing: 0) {
                ForEach(0..<Equalizer.bandCount, id: \.self) { i in
                    EQBandColumn(label: Equalizer.labels[i],
                                 gain: gains[i],
                                 active: enabled) { value in
                        setGain(i, value)
                    }
                }
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 6)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22, style: .continuous))
            Text("Apple's AVAudioUnitEQ shapes the sound live. Boosts are pulled back slightly so loud songs don't clip.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    // MARK: Actions

    private func select(_ p: Equalizer.Preset) {
        Haptic.select()
        presetRaw = p.rawValue
        if p != .custom { gains = p.gains.map(Double.init) }
        apply()
    }

    private func setGain(_ i: Int, _ value: Double) {
        guard gains.indices.contains(i) else { return }
        if presetRaw != Equalizer.Preset.custom.rawValue { presetRaw = Equalizer.Preset.custom.rawValue }
        gains[i] = value
        apply()
    }

    private func apply() {
        let s = settings
        s.save()
        AudioEngine.shared.apply(s)
    }
}

// MARK: - Slider

/// One vertical band: the gain on top, a draggable bar, the frequency under it.
private struct EQBandColumn: View {
    let label: String
    let gain: Double
    let active: Bool
    let onChange: (Double) -> Void

    private var gainText: String {
        let n = Int(gain.rounded())
        return n == 0 ? "0" : (n > 0 ? "+\(n)" : "\(n)")
    }

    var body: some View {
        VStack(spacing: 8) {
            Text(gainText)
                .font(.caption2.monospacedDigit().weight(.semibold))
                .foregroundStyle(active ? Color.pulse : Color.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            GeometryReader { g in
                let h = g.size.height
                let mid = h / 2
                let y = knobY(height: h)
                ZStack {
                    Capsule().fill(Color(.tertiarySystemFill)).frame(width: 4, height: h)
                    Rectangle()
                        .fill(LinearGradient(colors: [.pink, .purple], startPoint: .bottom, endPoint: .top))
                        .frame(width: 4, height: abs(mid - y))
                        .position(x: g.size.width / 2, y: (mid + y) / 2)
                    Rectangle()
                        .fill(Color.primary.opacity(0.12))
                        .frame(width: 16, height: 1)
                        .position(x: g.size.width / 2, y: mid)
                    Circle()
                        .fill(Color(.systemBackground))
                        .frame(width: 20, height: 20)
                        .overlay(Circle().strokeBorder(Color.pulse, lineWidth: 3))
                        .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                        .position(x: g.size.width / 2, y: y)
                }
                .frame(maxWidth: .infinity)
                .contentShape(.rect)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in onChange(gain(for: value.location.y, height: h)) }
                )
            }
            .frame(height: 118)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .opacity(active ? 1 : 0.55)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) hertz")
        .accessibilityValue("\(gainText) decibels")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onChange(min(Double(Equalizer.maxGain), gain + 1))
            case .decrement: onChange(max(Double(Equalizer.minGain), gain - 1))
            @unknown default: break
            }
        }
    }

    /// Top of the bar is +12 dB, bottom is −12 dB.
    private func gain(for y: CGFloat, height: CGFloat) -> Double {
        let f = 1 - Double(min(max(0, y), max(height, 1)) / max(height, 1))
        let value = f * Double(Equalizer.maxGain - Equalizer.minGain) + Double(Equalizer.minGain)
        return value.rounded()
    }

    private func knobY(height: CGFloat) -> CGFloat {
        let f = (gain - Double(Equalizer.minGain)) / Double(Equalizer.maxGain - Equalizer.minGain)
        return (1 - CGFloat(f)) * height
    }
}
