import CoreAudio
import AudioToolbox
import Foundation

/// Subscribe to output controls only. No audio stream or media-key monitor.
@MainActor
final class OutputVolume {
    private let system = AudioObjectID(kAudioObjectSystemObject)
    private var subscriptions = [(AudioObjectID, AudioObjectPropertyAddress)]()
    private var device = AudioObjectID(0)
    private var last: Double?
    var changed: ((Double) -> Void)?

    private lazy var listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
        Task { @MainActor in self?.refresh() }
    }

    private func read(_ id: AudioObjectID, _ property: AudioObjectPropertyAddress) -> UInt32? {
        var address = property, bits: UInt32 = 0, size: UInt32 = 4
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &bits) == noErr, size == 4 else { return nil }
        return bits
    }

    private func subscribe(_ id: AudioObjectID, _ property: AudioObjectPropertyAddress) {
        var address = property
        if AudioObjectHasProperty(id, &address),
           AudioObjectAddPropertyListenerBlock(id, &address, .main, listener) == noErr {
            subscriptions.append((id, property))
        }
    }

    private let output = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)

    func stop() {
        for (id, var address) in subscriptions {
            AudioObjectRemovePropertyListenerBlock(id, &address, .main, listener)
        }
        subscriptions.removeAll()
        last = nil
        device = 0
    }

    func start() {
        stop()
        subscribe(system, output)
        guard let id = read(system, output), id != 0 else { return }
        device = id
        for selector in [kAudioDevicePropertyMute, kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                         kAudioDevicePropertyVolumeScalar] {
            for channel: UInt32 in 0...2 where selector == kAudioDevicePropertyVolumeScalar || channel == 0 {
                subscribe(id, AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioDevicePropertyScopeOutput,
                                                         mElement: channel))
            }
        }
        last = level()
    }

    private func level() -> Double? {
        for (id, address) in subscriptions where id == device {
            guard let bits = read(id, address) else { continue }
            if address.mSelector == kAudioDevicePropertyMute {
                if bits != 0 { return 0 }
            } else {
                let volume = Float(bitPattern: bits)
                if (0...1).contains(volume) { return Double(volume) }
            }
        }
        return nil
    }

    private func refresh() {
        guard !subscriptions.isEmpty else { return }
        if device != read(system, output) { start(); return }
        guard let value = level(), value != last else { return }
        last = value
        changed?(value)
    }
}
