import AVFoundation
import MediaPlayer
import SwiftUI

/// Lets the iPhone's side volume buttons change the TV volume while the remote is open.
///
/// iOS has no public API for the buttons themselves. Instead we watch the
/// phone's output volume: each press moves it a step up or down, we send the
/// matching key to the TV and quietly put the phone's volume back to the
/// middle. A hidden MPVolumeView keeps the system volume bubble from showing
/// and lets us set the level. The phone's own volume is restored on stop.
final class PhoneVolumeButtons {
    static let shared = PhoneVolumeButtons()

    var onUp: (() -> Void)?
    var onDown: (() -> Void)?

    private let audio = AVAudioSession.sharedInstance()
    private var observer: NSKeyValueObservation?
    private weak var volumeView: MPVolumeView?
    private var savedVolume: Float?
    private let resting: Float = 0.5
    private var resetting = false
    private(set) var isActive = false

    func attach(_ view: MPVolumeView) { volumeView = view }

    func start() {
        guard !isActive else { return }
        do {
            // Ambient + mix: we never interrupt music or videos playing on the phone.
            try audio.setCategory(.ambient, options: [.mixWithOthers])
            try audio.setActive(true)
        } catch {
            return
        }
        isActive = true
        savedVolume = audio.outputVolume
        setPhoneVolume(resting)
        observer = audio.observe(\.outputVolume, options: [.new]) { [weak self] _, change in
            guard let value = change.newValue else { return }
            DispatchQueue.main.async { self?.volumeChanged(to: value) }
        }
    }

    func stop() {
        guard isActive else { return }
        isActive = false
        observer?.invalidate()
        observer = nil
        if let savedVolume { setPhoneVolume(savedVolume) }
        savedVolume = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self, !self.isActive else { return }
            try? self.audio.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func volumeChanged(to value: Float) {
        guard isActive else { return }
        if abs(value - resting) < 0.001 {
            resetting = false
            return // our own reset
        }
        if resetting { return }
        if value > resting { onUp?() } else { onDown?() }
        resetting = true
        setPhoneVolume(resting)
        // Never stay stuck if iOS skips reporting the reset.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.resetting = false }
    }

    private func setPhoneVolume(_ value: Float) {
        guard let slider = volumeView?.subviews.compactMap({ $0 as? UISlider }).first else { return }
        DispatchQueue.main.async { slider.value = value }
    }
}

/// Invisible system volume view: while it is on screen iOS hides its volume bubble.
struct PhoneVolumeHost: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: CGRect(x: -300, y: -300, width: 10, height: 10))
        view.alpha = 0.001
        view.isUserInteractionEnabled = false
        PhoneVolumeButtons.shared.attach(view)
        return view
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {}
}
