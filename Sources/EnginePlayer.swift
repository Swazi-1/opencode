import AVFoundation
import QuartzCore

/// The callbacks a song's player sends back, mirroring what `AVAudioPlayerDelegate` used to do.
protocol EnginePlayerDelegate: AnyObject {
    func enginePlayerDidFinishPlaying(_ player: EnginePlayer, successfully: Bool)
    func enginePlayerDecodeError(_ player: EnginePlayer, error: (any Error)?)
}

/// Plays one file through the shared `AVAudioEngine`, with the small slice of `AVAudioPlayer`'s API the
/// player already uses (time, duration, volume fades, schedule-at-a-time). That keeps gapless playback,
/// crossfade and seeking working the same while every sound passes through the equalizer.
final class EnginePlayer {
    let url: URL
    let duration: TimeInterval
    let numberOfChannels: Int
    weak var delegate: EnginePlayerDelegate?

    private let node: AVAudioPlayerNode
    private let file: AVAudioFile
    private let format: AVAudioFormat
    private let sampleRate: Double

    /// Where the current segment starts (a seek position), added to the node's own clock.
    private var baseTime: TimeInterval = 0
    /// The position while paused or stopped.
    private var pausedTime: TimeInterval = 0
    private var playing = false
    private var scheduled = false
    /// Bumped on stop/seek so a finish callback from an old schedule is ignored.
    private var generation = 0
    private var fadeTask: Task<Void, Never>?
    private var fadeID = 0

    var isMeteringEnabled = false

    init(url: URL) throws {
        let file = try AVAudioFile(forReading: url)
        let format = file.processingFormat
        self.url = url
        self.file = file
        self.format = format
        self.sampleRate = format.sampleRate
        self.duration = format.sampleRate > 0 ? Double(file.length) / format.sampleRate : 0
        self.numberOfChannels = Int(format.channelCount)
        self.node = AudioEngine.shared.borrow(format: format)
        self.node.volume = 1
        schedule(from: 0)
    }

    deinit {
        fadeTask?.cancel()
        AudioEngine.shared.giveBack(node, format: format)
    }

    // MARK: Playback

    var isPlaying: Bool { playing }

    /// The device's audio clock, in the same units `play(atTime:)` takes. Used to line up gapless songs.
    var deviceCurrentTime: TimeInterval { CACurrentMediaTime() }

    var currentTime: TimeInterval {
        get {
            guard playing, let nodeTime = node.lastRenderTime, nodeTime.isSampleTimeValid,
                  let playerTime = node.playerTime(forNodeTime: nodeTime),
                  playerTime.sampleRate > 0 else { return pausedTime }
            let elapsed = baseTime + Double(playerTime.sampleTime) / playerTime.sampleRate
            return max(0, min(duration, elapsed))
        }
        set { seek(to: newValue) }
    }

    var volume: Float {
        get { node.volume }
        set {
            fadeID += 1
            fadeTask?.cancel()
            node.volume = newValue
        }
    }

    /// `AVAudioPlayer` fades its own volume; here a short task ramps the node's volume the same way.
    func setVolume(_ value: Float, fadeDuration: TimeInterval) {
        fadeID += 1
        fadeTask?.cancel()
        let id = fadeID
        let start = node.volume
        guard fadeDuration > 0.05 else {
            node.volume = value
            return
        }
        let steps = max(2, Int(fadeDuration * 30))
        let step = fadeDuration / Double(steps)
        fadeTask = Task { @MainActor [weak self] in
            for i in 1...steps {
                if Task.isCancelled { return }
                try? await Task.sleep(for: .seconds(step))
                guard let self, !Task.isCancelled, self.fadeID == id else { return }
                let f = Float(i) / Float(steps)
                self.node.volume = start + (value - start) * f
            }
        }
    }

    func play() {
        guard !playing else { return }
        AudioEngine.shared.prepare()
        if !scheduled { schedule(from: pausedTime) }
        guard scheduled else { return }
        node.play()
        playing = true
    }

    /// Starts the song at a moment on the device clock (gapless: the exact end of the current song).
    @discardableResult
    func play(atTime time: TimeInterval) -> Bool {
        guard !playing else { return false }
        AudioEngine.shared.prepare()
        if !scheduled { schedule(from: pausedTime) }
        guard scheduled else { return false }
        let now = CACurrentMediaTime()
        let when = max(now, time)
        node.play(at: AVAudioTime(hostTime: AVAudioTime.hostTime(forSeconds: when)))
        playing = true
        return true
    }

    func pause() {
        guard playing else { return }
        pausedTime = currentTime
        node.pause()
        playing = false
    }

    func stop() {
        generation += 1
        fadeID += 1
        fadeTask?.cancel()
        node.stop()
        playing = false
        scheduled = false
        baseTime = 0
        pausedTime = 0
    }

    @discardableResult
    func prepareToPlay() -> Bool {
        AudioEngine.shared.prepare()
        return true
    }

    // MARK: Metering (the wave reads the file itself; this is only the old fallback)

    func updateMeters() {}

    func averagePower(forChannel channel: Int) -> Float { -60 }

    // MARK: Seeking

    private func seek(to time: TimeInterval) {
        let wasPlaying = playing
        node.stop()
        generation += 1
        let target = min(max(0, time), duration)
        baseTime = target
        pausedTime = target
        schedule(from: target)
        if wasPlaying {
            AudioEngine.shared.prepare()
            node.play()
            playing = true
        } else {
            playing = false
        }
    }

    private func schedule(from time: TimeInterval) {
        scheduled = false
        let total = file.length
        let startFrame = min(max(0, AVAudioFramePosition((time * sampleRate).rounded())), total)
        guard startFrame < total else { return }
        let remaining = total - startFrame
        let count = AVAudioFrameCount(min(remaining, AVAudioFramePosition(UInt32.max)))
        guard count > 0 else { return }
        let gen = generation
        node.scheduleSegment(file, startingFrame: startFrame, frameCount: count, at: nil,
                             completionCallbackType: .dataPlayedBack) { [weak self] _ in
            guard let self else { return }
            DispatchQueue.main.async { self.finish(gen: gen) }
        }
        scheduled = true
    }

    private func finish(gen: Int) {
        guard gen == generation, playing else { return }
        playing = false
        scheduled = false
        pausedTime = duration
        delegate?.enginePlayerDidFinishPlaying(self, successfully: true)
    }
}
