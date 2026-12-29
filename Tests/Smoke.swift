import AVFoundation
@main struct Test {
static func main() throws {
let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
try fm.createDirectory(at:root,withIntermediateDirectories:true)
defer {try? fm.removeItem(at:root)}
let suite=UUID().uuidString
let prefs=UserDefaults(suiteName:suite)!
defer {prefs.removePersistentDomain(forName:suite)}
let general=try ClipFolder.resolve(root,game:nil,defaults:prefs)
precondition(general == root)
let original=try ClipFolder.resolve(root,game:"Game/One",defaults:prefs)
let renamed=root.appendingPathComponent("Custom",isDirectory:true)
try fm.moveItem(at:original,to:renamed)
let resolved=try ClipFolder.resolve(root,game:"Game/One",defaults:prefs)
print(resolved.path)
precondition(resolved.lastPathComponent=="Custom")
print("folders OK")
for (code,count,expected) in [(523,160,false),(534,160,false),(535,14,false),(535,15,true),(545,7,false),(545,8,true),(560,3,false),(560,4,true),(940,1,false)] {
    var buffer:CVPixelBuffer?
    CVPixelBufferCreate(nil,1280,720,kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,nil,&buffer)
    let image=buffer!
    CVPixelBufferLockBaseAddress(image,[])
    let strideBytes=CVPixelBufferGetBytesPerRowOfPlane(image,0)
    let base=CVPixelBufferGetBaseAddressOfPlane(image,0)!
    memset(base,0,strideBytes*720)
    let row=base.advanced(by:4*strideBytes).assumingMemoryBound(to:UInt16.self)
    for x in 0..<count {row[x*8+4]=UInt16(code)<<6}
    CVPixelBufferUnlockBaseAddress(image,[])
    var probe=RangeProbe()
    probe.inspect(image,at:.zero)
    precondition((probe.lastHighlight != nil) == expected)
}
print("9 adaptive threshold cases OK")
for hdr in [false,true] {try run(hdr)}
}
static func run(_ hdr:Bool) throws {
try fm.createDirectory(at:cache,withIntermediateDirectories:true)
var parts=[Part]()
for i in 0..<3 {
 let p=try Part(CMTime(value:Int64(i),timescale:1),1280,720,0,hdr:hdr)
 var buf:CVPixelBuffer?
 CVPixelBufferCreate(nil,1280,720,hdr ? kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange : kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,[kCVPixelBufferIOSurfacePropertiesKey as String:[:] as NSDictionary] as CFDictionary,&buf)
 if hdr {
    let image=buf!
    CVPixelBufferLockBaseAddress(image,[])
    for plane in 0...1 {
        let n=CVPixelBufferGetBytesPerRowOfPlane(image,plane)*CVPixelBufferGetHeightOfPlane(image,plane)/2
        let ptr=CVPixelBufferGetBaseAddressOfPlane(image,plane)!.assumingMemoryBound(to:UInt16.self)
        ptr.initialize(repeating:UInt16(plane == 1 ? 512 : (i == 0 ? 540 : 523)) << 6,count:n)
    }
    CVPixelBufferUnlockBaseAddress(image,[])
    p.probe.inspect(image,at:p.begin)
    precondition((p.probe.lastHighlight != nil) == (i == 0))
 }
 let format=AVAudioFormat(commonFormat:.pcmFormatFloat32,sampleRate:48000,channels:2,interleaved:i==1)!
 let pcm=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:1600)!
 pcm.frameLength=1600
 for channel in 0..<2 {for n in 0..<1600 {pcm.floatChannelData![i==1 ? 0 : channel][i==1 ? n*2+channel : n]=0.1*sin(Float(n)*Float.pi/40)}}
 for j in 0..<30 {
 while !p.video.isReadyForMoreMediaData {if let e=p.writer.error {throw e};Thread.sleep(forTimeInterval:0.01)}
 var desc:CMVideoFormatDescription?;CMVideoFormatDescriptionCreateForImageBuffer(allocator:nil,imageBuffer:buf!,formatDescriptionOut:&desc)
 var timing=CMSampleTimingInfo(duration:CMTime(value:1,timescale:30),presentationTimeStamp:CMTime(value:Int64(i*30+j),timescale:30),decodeTimeStamp:.invalid)
 var sample:CMSampleBuffer?;CMSampleBufferCreateReadyWithImageBuffer(allocator:nil,imageBuffer:buf!,formatDescription:desc!,sampleTiming:&timing,sampleBufferOut:&sample);precondition(p.video.append(sample!))
 if #available(macOS 14.2,*) {
    let host=CMClockConvertHostTimeToSystemUnits(timing.presentationTimeStamp)
    let sound=GameAudio.makeSample(pcm.audioBufferList,desc:format.formatDescription,count:1600,host:host)!
    while !p.audio.isReadyForMoreMediaData {if let e=p.writer.error {throw e};Thread.sleep(forTimeInterval:0.01)}
    precondition(p.accepts(sound))
    precondition(p.audio.append(sound))
    if j==12 {
        let other=AVAudioFormat(commonFormat:.pcmFormatFloat32,sampleRate:48000,channels:2,interleaved:i != 1)!
        let alt=AVAudioPCMBuffer(pcmFormat:other,frameCapacity:1600)!
        alt.frameLength=1600
        let changed=GameAudio.makeSample(alt.audioBufferList,desc:other.formatDescription,count:1600,host:CMClockConvertHostTimeToSystemUnits(timing.presentationTimeStamp + timing.duration))!
        precondition(!p.accepts(changed))
        if CommandLine.arguments.contains("--unsafe-mix-test") {
            _=p.audio.append(changed)
            Thread.sleep(forTimeInterval:0.1)
            print("mixed",p.writer.error as Any)
            if let error=p.writer.error as NSError? {print(error.userInfo[NSUnderlyingErrorKey] as Any);exit(0)}
        }
    }
 }
 }
 p.close(CMTime(value:Int64(i+1),timescale:1));parts.append(p)
}
for automatic in hdr ? [false,true] : [false] {
for seconds in [2,3] {
let expectedHDR=hdr && (!automatic || seconds == 3)
let url=try join(parts,cache,seconds,automaticFPS:automatic ? 30 : nil)
let asset=AVURLAsset(url:url)
if #available(macOS 14.2,*) {
    let tracks=asset.tracks(withMediaType:.audio)
    precondition(tracks.count == 1)
    let reader=try AVAssetReader(asset:asset)
    let output=AVAssetReaderTrackOutput(track:tracks[0],outputSettings:[AVFormatIDKey:kAudioFormatLinearPCM,AVLinearPCMBitDepthKey:16,AVLinearPCMIsFloatKey:false])
    reader.add(output)
    precondition(reader.startReading())
    var peak=0
    while let sample=output.copyNextSampleBuffer(), let block=sample.dataBuffer {
        var ptr:UnsafeMutablePointer<Int8>?
        var n=0
        if CMBlockBufferGetDataPointer(block,atOffset:0,lengthAtOffsetOut:&n,totalLengthOut:nil,dataPointerOut:&ptr)==0 {
            for x in UnsafeBufferPointer(start:UnsafeRawPointer(ptr!).assumingMemoryBound(to:Int16.self),count:n/2) {peak=max(peak,abs(Int(x)))}
        }
    }
    print("AAC peak",peak)
    precondition(reader.status == .completed && peak>1000)
}
let data=try Data(contentsOf:url)
let color = Data(Array("nclc".utf8)+(expectedHDR ? [0,9,0,16,0,9] : [0,1,0,1,0,1]))
print("Auto",automatic,"HDR",expectedHDR,asset.duration.seconds,"color",data.range(of:color) != nil)
precondition(data.range(of:color) != nil && abs(asset.duration.seconds-Double(seconds))<0.1)
precondition(data.range(of:Data((expectedHDR ? "hvc1":"avc1").utf8)) != nil)
try fm.removeItem(at:url)
}
}
}
}
