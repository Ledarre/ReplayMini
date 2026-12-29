import AVFoundation
import CoreAudio

@available(macOS 14.2, *)
final class GameAudio {
    private var tap: AudioObjectID = 0
    private var device: AudioObjectID = 0
    private var io: AudioDeviceIOProcID?
    private let queue = DispatchQueue(label:"Replay.gameAudio",qos:.userInteractive)

    private func check(_ status:OSStatus) throws {
        if status != noErr {throw Problem("Game audio · Core Audio \(status)")}
    }

    private func read<T>(_ object:AudioObjectID,_ selector:AudioObjectPropertySelector,
                         into value:inout T, pid:pid_t? = nil) throws {
        var address = AudioObjectPropertyAddress(mSelector:selector,mScope:kAudioObjectPropertyScopeGlobal,mElement:0)
        var size = UInt32(MemoryLayout<T>.size)
        var qualifier = pid ?? 0
        try withUnsafeMutableBytes(of:&value) { bytes in
            try check(AudioObjectGetPropertyData(object,&address,pid == nil ? 0 : 4,&qualifier,&size,bytes.baseAddress!))
        }
    }

    func start(deliver:@escaping(CMSampleBuffer)->Void) throws {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var output:AudioObjectID = 0
        var uid:Unmanaged<CFString>?
        try read(system,kAudioHardwarePropertyDefaultOutputDevice,into:&output)
        try read(output,kAudioDevicePropertyDeviceUID,into:&uid)
        guard let uid else {throw Problem("Game audio unavailable")}
        let description = CATapDescription(excludingProcesses:[],deviceUID:uid.takeRetainedValue() as String,stream:0)
        description.isPrivate = true
        description.muteBehavior = .unmuted
        try check(AudioHardwareCreateProcessTap(description,&tap))
        let aggregate:[String:Any] = [
            kAudioAggregateDeviceNameKey:"Replay Game",
            kAudioAggregateDeviceUIDKey:UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey:true,
            kAudioAggregateDeviceTapAutoStartKey:true,
            kAudioAggregateDeviceTapListKey:[[kAudioSubTapUIDKey:description.uuid.uuidString,
                                              kAudioSubTapDriftCompensationKey:true]]
        ]
        try check(AudioHardwareCreateAggregateDevice(aggregate as CFDictionary,&device))
        var address = AudioObjectPropertyAddress(mSelector:kAudioDevicePropertyStreamFormat,mScope:kAudioObjectPropertyScopeInput,mElement:0)
        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout.size(ofValue:format))
        try check(AudioObjectGetPropertyData(device,&address,0,nil,&size,&format))
        guard format.mBytesPerFrame > 0, format.mChannelsPerFrame <= 2,
              let audio = AVAudioFormat(streamDescription:&format) else {throw Problem("Select stereo audio output")}
        let desc = audio.formatDescription
        let stride = format.mBytesPerFrame
        try check(AudioDeviceCreateIOProcIDWithBlock(&io,device,queue) { now,input,time,_,_ in
            let count = Int(input.pointee.mBuffers.mDataByteSize / stride)
            guard count > 0 else {return}
            let host = time.pointee.mHostTime == 0 ? now.pointee.mHostTime : time.pointee.mHostTime
            if let sample=Self.makeSample(input,desc:desc,count:count,host:host) {deliver(sample)}
        })
        try check(AudioDeviceStart(device,io))
    }

    static func makeSample(_ input:UnsafePointer<AudioBufferList>,desc:CMAudioFormatDescription,
                           count:Int,host:UInt64) -> CMSampleBuffer? {
            var buffer:CMSampleBuffer?
            guard CMAudioSampleBufferCreateWithPacketDescriptions(allocator:nil,dataBuffer:nil,dataReady:false,
                makeDataReadyCallback:nil,refcon:nil,formatDescription:desc,sampleCount:count,
                presentationTimeStamp:CMClockMakeHostTimeFromSystemUnits(host),packetDescriptions:nil,
                sampleBufferOut:&buffer) == noErr, let buffer,
                CMSampleBufferSetDataBufferFromAudioBufferList(buffer,blockBufferAllocator:nil,
                    blockBufferMemoryAllocator:nil,flags:0,bufferList:input) == noErr,
                CMSampleBufferSetDataReady(buffer) == noErr else {return nil}
            return buffer
    }
    deinit {
        if let io {
            AudioDeviceStop(device,io)
            AudioDeviceDestroyIOProcID(device,io)
        }
        if device != 0 {AudioHardwareDestroyAggregateDevice(device)}
        if tap != 0 {AudioHardwareDestroyProcessTap(tap)}
    }
}
