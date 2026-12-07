import AVFoundation
import UIKit

/// Ses, titreşim ve Türkçe konuşma.
@MainActor
final class Feedback {
    static let shared = Feedback()
    private let speech = AVSpeechSynthesizer()
    private let tone = TonePlayer()

    func say(_ text: String) {
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "tr-TR")
        u.pitchMultiplier = 1.35
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 1.05
        speech.stopSpeaking(at: .immediate)
        speech.speak(u)
    }

    func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func pop(_ freq: Double? = nil) {
        tone.play(freq ?? Double.random(in: 523...920), duration: 0.18)
    }

    func good() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        tone.play(784, duration: 0.16)
    }

    func miss() {
        tone.play(330, duration: 0.12)
    }

    func fanfare() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        let notes: [Double] = [523, 659, 784, 1047]
        for (i, f) in notes.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.14) { [tone] in
                tone.play(f, duration: i == notes.count - 1 ? 0.45 : 0.16)
            }
        }
    }
}

/// Küçük, kendi kendine yeten bir sinüs tonu çalar (dosya gerektirmez).
final class TonePlayer {
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let format: AVAudioFormat
    private var ready = false

    init() {
        format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.35
    }

    func play(_ freq: Double, duration: Double) {
        if !ready {
            do { try engine.start(); ready = true } catch { return }
        }
        if !engine.isRunning { try? engine.start() }
        let n = AVAudioFrameCount(format.sampleRate * duration)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n) else { return }
        buf.frameLength = n
        let p = buf.floatChannelData![0]
        let sr = format.sampleRate
        for i in 0..<Int(n) {
            let t = Double(i) / sr
            let env = min(1, t / 0.01) * exp(-t * 9)
            p[i] = Float(sin(2 * .pi * freq * t) * env * 0.6)
        }
        node.scheduleBuffer(buf, at: nil, options: [])
        if !node.isPlaying { node.play() }
    }
}
