import CoreAudio
import ExtrasCore
import Foundation

/// Plays one app's sound at a lower volume: takes it before it reaches the speakers and plays it back quieter.
/// The app is heard normally again as soon as this stops, even if MacExtras crashes.
final class AppTap {
    static let deviceIDPrefix = "MacExtras.tap."

    struct Failure: Error { let step: String; let status: OSStatus }

    let processes: [AudioObjectID]
    let outputID: String
    private let target = UnsafeMutablePointer<Float>.allocate(capacity: 1)
    private let applied = UnsafeMutablePointer<Float>.allocate(capacity: 1)
    private var tap = AudioObjectID(kAudioObjectUnknown)
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var proc: AudioDeviceIOProcID?

    var gain: Float {
        get { target.pointee }
        set { target.pointee = newValue }
    }

    init(processes: [AudioObjectID], outputID: String, gain: Float) throws {
        self.processes = processes
        self.outputID = outputID
        target.initialize(to: gain)
        applied.initialize(to: gain)
        do { try start() } catch { stop(); throw error }
    }

    deinit {
        stop()
        target.deallocate()
        applied.deallocate()
    }

    private func start() throws {
        func check(_ step: String, _ status: OSStatus) throws { if status != noErr { throw Failure(step: step, status: status) } }

        let description = CATapDescription(stereoMixdownOfProcesses: processes)
        description.uuid = UUID()
        description.isPrivate = true
        description.muteBehavior = .mutedWhenTapped
        try check("tap", AudioHardwareCreateProcessTap(description, &tap))

        let settings: [String: Any] = [
            kAudioAggregateDeviceNameKey: "MacExtras",
            kAudioAggregateDeviceUIDKey: Self.deviceIDPrefix + UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputID]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: description.uuid.uuidString,
                                               kAudioSubTapDriftCompensationKey: true]],
        ]
        try check("device", AudioHardwareCreateAggregateDevice(settings as CFDictionary, &device))

        let target = target, applied = applied
        try check("callback", AudioDeviceCreateIOProcIDWithBlock(&proc, device, nil) { _, input, _, output, _ in
            Self.render(input, output, target: target, applied: applied)
        })
        turnOffMicrophone()
        try check("start", AudioDeviceStart(device, proc))
    }

    /// A headset's own microphone would be part of the device; only the tap, the last stream, is wanted.
    private func turnOffMicrophone() {
        let count = device.ids(kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeInput).count
        guard count > 1, let proc else { return }
        let size = MemoryLayout<AudioHardwareIOProcStreamUsage>.size + (count - 1) * MemoryLayout<UInt32>.size
        let raw = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: MemoryLayout<AudioHardwareIOProcStreamUsage>.alignment)
        defer { raw.deallocate() }
        let usage = raw.bindMemory(to: AudioHardwareIOProcStreamUsage.self, capacity: 1)
        usage.pointee.mIOProc = unsafeBitCast(proc, to: UnsafeMutableRawPointer.self)
        usage.pointee.mNumberStreams = UInt32(count)
        let flags = (raw + MemoryLayout<AudioHardwareIOProcStreamUsage>.offset(of: \.mStreamIsOn)!).assumingMemoryBound(to: UInt32.self)
        for i in 0..<count { flags[i] = i == count - 1 ? 1 : 0 }
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyIOProcStreamUsage,
                                                 mScope: kAudioObjectPropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
        AudioObjectSetPropertyData(device, &address, 0, nil, UInt32(size), raw)
    }

    func stop() {
        if device != kAudioObjectUnknown {
            if let proc {
                AudioDeviceStop(device, proc)
                AudioDeviceDestroyIOProcID(device, proc)
            }
            AudioHardwareDestroyAggregateDevice(device)
        }
        if tap != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tap) }
        proc = nil
        device = AudioObjectID(kAudioObjectUnknown)
        tap = AudioObjectID(kAudioObjectUnknown)
    }

    /// Runs on the audio thread: no allocation, no locks.
    static func render(_ input: UnsafePointer<AudioBufferList>, _ output: UnsafeMutablePointer<AudioBufferList>,
                       target: UnsafeMutablePointer<Float>, applied: UnsafeMutablePointer<Float>) {
        let sources = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        let outputs = UnsafeMutableAudioBufferListPointer(output)
        for buffer in outputs { if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) } }
        guard let source = sources.last, let from = source.mData?.assumingMemoryBound(to: Float.self),
              source.mNumberChannels > 0 else { return }
        let inChannels = Int(source.mNumberChannels)
        let inFrames = Int(source.mDataByteSize) / (4 * inChannels)
        // Glide to a new volume over one buffer, which avoids clicks.
        let start = applied.pointee, end = target.pointee
        applied.pointee = end
        // Only boosted sound can go past full scale; the limiter keeps it from crackling.
        let isBoosted = max(start, end) > 1

        var firstChannel = 0
        for buffer in outputs {
            let channels = Int(buffer.mNumberChannels)
            defer { firstChannel += channels }
            guard firstChannel < 2, channels > 0, let to = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
            let frames = min(inFrames, Int(buffer.mDataByteSize) / (4 * channels))
            let isMono = outputs.count == 1 && channels == 1 && inChannels > 1
            for frame in 0..<frames {
                let gain = start + (end - start) * Float(frame + 1) / Float(frames)
                if isMono {
                    let sample = (from[frame * inChannels] + from[frame * inChannels + 1]) / 2 * gain
                    to[frame] = isBoosted ? softLimit(sample) : sample
                } else {
                    for c in 0..<min(channels, 2 - firstChannel) {
                        let sample = from[frame * inChannels + min(firstChannel + c, inChannels - 1)] * gain
                        to[frame * channels + c] = isBoosted ? softLimit(sample) : sample
                    }
                }
            }
        }
    }
}
