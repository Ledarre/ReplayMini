import Cocoa
import ScreenCaptureKit
import AVFoundation
import VideoToolbox

struct Problem: LocalizedError {
    var errorDescription: String?
    init(_ s:String){ errorDescription=s }
}
let fm = FileManager.default
let cache = fm.temporaryDirectory.appendingPathComponent("ReplayRolling",isDirectory:true)
let presets = [(1280,720,30,4),(1920,1080,30,8),(1920,1080,60,14),(2560,1440,60,24)]
let labels = ["720p · 30 кадр/с","1080p · 30 кадр/с","1080p · 60 кадр/с","1440p · 60 кадр/с"]

enum RangeMode: String { case auto, sdr, hdr }

struct RangeProbe {
    private var lastProbe: CMTime?
    private(set) var lastHighlight: CMTime?

    // The HDR10 recording preset delivers video-range PQ (x420).
    // Measured white is PQ 523. Require more spatial support for faint
    // highlights so isolated pixels cannot change the whole clip's format.
    mutating func inspect(_ image: CVPixelBuffer, at time: CMTime) {
        if let lastProbe, (time-lastProbe).seconds < 0.25 { return }
        lastProbe = time
        guard CVPixelBufferGetPixelFormatType(image) == kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
              CVPixelBufferLockBaseAddress(image,.readOnly) == kCVReturnSuccess else {
            lastHighlight = time // Keep the original range if inspection fails.
            return
        }
        defer { CVPixelBufferUnlockBaseAddress(image,.readOnly) }
        guard let base = CVPixelBufferGetBaseAddressOfPlane(image,0) else {lastHighlight=time;return}
        let rowBytes = CVPixelBufferGetBytesPerRowOfPlane(image,0)
        let width = CVPixelBufferGetWidthOfPlane(image,0)
        let height = CVPixelBufferGetHeightOfPlane(image,0)
        let samples = ((width+3)/8) * ((height+3)/8)
        let mediumLimit = max(6, (samples+1999)/2000)
        let faintLimit = max(12, (samples+999)/1000)
        var strong = 0, medium = 0, faint = 0
        for y in stride(from:4,to:height,by:8) {
            let row = base.advanced(by:y*rowBytes).assumingMemoryBound(to:UInt16.self)
            for x in stride(from:4,to:width,by:8) {
                let code = row[x] >> 6
                guard code >= 535 else {continue}
                faint += 1
                if code >= 545 {medium += 1}
                if code >= 560 {strong += 1}
                if strong >= 4 || medium >= mediumLimit || faint >= faintLimit {
                    lastHighlight=time
                    return
                }
            }
        }
    }
}

final class Part {
    var probe = RangeProbe()
    private var audioFormat:CMFormatDescription?
    func accepts(_ sample:CMSampleBuffer) -> Bool {
        guard let format=sample.formatDescription else {return false}
        if let audioFormat {return CMFormatDescriptionEqual(audioFormat,otherFormatDescription:format)}
        audioFormat=format
        return true
    }
    let url = cache.appendingPathComponent(UUID().uuidString+".mov")
    let begin:CMTime
    var end:CMTime
    private(set) var writer:AVAssetWriter!
    private(set) var video:AVAssetWriterInput!
    private(set) var audio:AVAssetWriterInput!
    private(set) var finishError: Error?
    let ready = DispatchGroup()
    init(_ pts:CMTime,_ w:Int,_ h:Int,_ quality:Int,hdr:Bool = false) throws {
        begin=pts; end=pts
        let (_,_,fps,rate)=presets[quality]
        writer=try AVAssetWriter(outputURL:url,fileType:.mov)
        var compression:[String:Any] = [AVVideoAverageBitRateKey:rate*1000000,AVVideoExpectedSourceFrameRateKey:fps,AVVideoMaxKeyFrameIntervalKey:fps,AVVideoAllowFrameReorderingKey:false]
        if hdr {compression[AVVideoProfileLevelKey] = kVTProfileLevel_HEVC_Main10_AutoLevel}
        let colors = [AVVideoColorPrimariesKey:hdr ? AVVideoColorPrimaries_ITU_R_2020 : AVVideoColorPrimaries_ITU_R_709_2,
                      AVVideoTransferFunctionKey:hdr ? AVVideoTransferFunction_SMPTE_ST_2084_PQ : AVVideoTransferFunction_ITU_R_709_2,
                      AVVideoYCbCrMatrixKey:hdr ? AVVideoYCbCrMatrix_ITU_R_2020 : AVVideoYCbCrMatrix_ITU_R_709_2]
        video=AVAssetWriterInput(mediaType:.video,outputSettings:[
            AVVideoColorPropertiesKey:colors,
            AVVideoCodecKey:hdr ? AVVideoCodecType.hevc : AVVideoCodecType.h264,AVVideoWidthKey:w,AVVideoHeightKey:h,
            AVVideoEncoderSpecificationKey:[kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder as String:true],
            AVVideoCompressionPropertiesKey:compression])
        audio=AVAssetWriterInput(mediaType:.audio,outputSettings:[AVFormatIDKey:kAudioFormatMPEG4AAC,AVSampleRateKey:48000,AVNumberOfChannelsKey:2,AVEncoderBitRateKey:160000])
        for input in [video!,audio!] {
            input.expectsMediaDataInRealTime=true
            guard writer.canAdd(input) else {throw Problem("Кодек недоступен")}
            writer.add(input)
        }
        guard writer.startWriting() else {throw writer.error ?? Problem("Ошибка записи")}
        writer.startSession(atSourceTime:pts)
    }
    func close(_ time:CMTime) {
        end=time
        ready.enter()
        writer.endSession(atSourceTime:time)
        video.markAsFinished(); audio.markAsFinished()
        writer.finishWriting {
            if self.writer.status != .completed { self.finishError = self.writer.error ?? Problem("Ошибка фрагмента") }
            self.video=nil; self.audio=nil; self.writer=nil
            self.ready.leave()
        }
    }
    deinit {try? fm.removeItem(at:url)}
}

func join(_ parts:[Part], _ folder:URL,_ seconds:Int, game:String? = nil, automaticFPS:Int? = nil) throws -> URL {
    let movie=AVMutableComposition()
    let v=movie.addMutableTrack(withMediaType:.video,preferredTrackID:kCMPersistentTrackID_Invalid)!
    let a=movie.addMutableTrack(withMediaType:.audio,preferredTrackID:kCMPersistentTrackID_Invalid)!
    var cursor=CMTime.zero
    var highlight:CMTime?
    for p in parts {
        guard p.ready.wait(timeout:.now()+30) == .success else {throw Problem("Не удалось завершить запись")}
        if let error=p.finishError {throw error}
        let asset=AVURLAsset(url:p.url,options:[AVURLAssetPreferPreciseDurationAndTimingKey:true])
        guard let track=asset.tracks(withMediaType:.video).first else {throw Problem("Нет видеодорожки")}
        let range=track.timeRange
        try v.insertTimeRange(range,of:track,at:cursor)
        if let sound=asset.tracks(withMediaType:.audio).first {
            let r=CMTimeRangeGetIntersection(range,otherRange:sound.timeRange)
            if r.duration > .zero {try a.insertTimeRange(r,of:sound,at:cursor+(r.start-range.start))}
        }
        if let time=p.probe.lastHighlight {highlight=cursor+(time-p.begin)}
        cursor=cursor+range.duration
    }
    let start=max(.zero,cursor-CMTime(value:Int64(seconds),timescale:1))
    let convert = automaticFPS != nil && (highlight == nil || highlight! < start)
    let preset = convert ? AVAssetExportPresetHighestQuality : AVAssetExportPresetPassthrough
    guard cursor > .zero, let session=AVAssetExportSession(asset:movie,presetName:preset) else {throw Problem("Буфер пока пуст")}
    let date=DateFormatter(); date.dateFormat="yyyy-MM-dd HH.mm.ss"
    let url=folder.appendingPathComponent(GameScan.prefix(game)+" "+date.string(from:Date())+" "+UUID().uuidString.prefix(4)+".mov")
    session.outputURL=url; session.outputFileType = .mov
    if convert, let fps=automaticFPS {
        let composition=AVMutableVideoComposition(propertiesOf:movie)
        composition.frameDuration=CMTime(value:1,timescale:CMTimeScale(fps))
        composition.colorPrimaries=AVVideoColorPrimaries_ITU_R_709_2
        composition.colorTransferFunction=AVVideoTransferFunction_ITU_R_709_2
        composition.colorYCbCrMatrix=AVVideoYCbCrMatrix_ITU_R_709_2
        session.videoComposition=composition
    }
    session.timeRange=CMTimeRange(start:start,end:cursor)
    let done=DispatchSemaphore(value:0)
    session.exportAsynchronously {done.signal()}
    done.wait()
    guard session.status == .completed else {throw session.error ?? Problem("Ошибка сохранения")}
    return url
}

final class Recorder:NSObject, SCStreamOutput, SCStreamDelegate {
    let q=DispatchQueue(label:"Replay.samples",qos:.userInitiated,autoreleaseFrequency:.workItem)
    var stream:SCStream?
    var parts=[Part]()
    var current:Part?
    var stopped=false
    var w=0,h=0
    let quality:Int, seconds:Int
    var failure:(String)->Void = {_ in}
    var tick:(Int)->Void = {_ in}
    var lastTick = -1
    init(_ quality:Int,_ seconds:Int){ self.quality=quality;self.seconds=seconds }
    var hdr = false
    var automaticFPS:Int?
    var gameAudio:AnyObject?
    var lastDeviceAudio:CMTime?
    private var deviceRequested=false
    private var partUsesDevice=false
    func start(_ id:CGDirectDisplayID, pid:pid_t?, mode:RangeMode) async throws {
        let content=try await SCShareableContent.excludingDesktopWindows(false,onScreenWindowsOnly:true)
        guard let d=content.displays.first(where:{$0.displayID==id}) else {throw Problem("Дисплей недоступен")}
        let own = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
        let filter:SCContentFilter
        var dedicatedPID = pid
        if #available(macOS 14.2,*) {
            filter=SCContentFilter(display:d,excludingApplications:own,exceptingWindows:[])
        } else if let pid {
            let apps=content.applications.filter {$0.processID == pid}
            guard !apps.isEmpty else {throw Problem("Game unavailable")}
            filter=SCContentFilter(display:d,including:apps,exceptingWindows:[])
            dedicatedPID=nil
        } else {
            filter=SCContentFilter(display:d,excludingApplications:own,exceptingWindows:[])
        }
        let (x,y,fps,_)=presets[quality]
        let scale=min(Double(x)/Double(d.width),Double(y)/Double(d.height),Double(filter.pointPixelScale))
        w=Int(Double(d.width)*scale)/2*2; h=Int(Double(d.height)*scale)/2*2
        let c:SCStreamConfiguration
        if #available(macOS 26, *), mode != .sdr {
            if mode == .auto {automaticFPS=fps}
            c = SCStreamConfiguration(preset:.captureHDRRecordingPreservedSDRHDR10)
            hdr = true
        } else {
            c = SCStreamConfiguration()
            c.pixelFormat=kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
            c.colorSpaceName = CGColorSpace.itur_709
            c.colorMatrix = kCVImageBufferYCbCrMatrix_ITU_R_709_2
        }
        c.width=w;c.height=h;c.minimumFrameInterval=CMTime(value:1,timescale:CMTimeScale(fps))
        c.capturesAudio = true;c.sampleRate=48000;c.channelCount=2;c.excludesCurrentProcessAudio=true
        let s=SCStream(filter:filter,configuration:c,delegate:self)
        stream=s
        try s.addStreamOutput(self,type:.screen,sampleHandlerQueue:q)
        try s.addStreamOutput(self,type:.audio,sampleHandlerQueue:q)
        if #available(macOS 14.2,*), dedicatedPID != nil {
            let source=GameAudio()
            do {
                try source.start { [weak self] sample in
                    self?.q.async { [weak self] in
                        guard let self, !self.stopped else {return}
                        self.lastDeviceAudio=sample.presentationTimeStamp
                        self.consume(sample,of:.audio,device:true)
                    }
                }
                deviceRequested=true
                gameAudio=source
            } catch {
                NSLog("Replay: using ScreenCaptureKit audio (%@)",error.localizedDescription)
            }
        }
        try await s.startCapture()
    }
    func stream(_ stream:SCStream,didStopWithError error:Error){failure(error.localizedDescription)}
    func stream(_ stream:SCStream,didOutputSampleBuffer sample:CMSampleBuffer,of type:SCStreamOutputType){
        consume(sample,of:type)
    }
    private var audioEnd:CMTime?
    private var rotateForAudio=false
    private func consume(_ sample:CMSampleBuffer,of type:SCStreamOutputType,device:Bool=false){
        guard !stopped,sample.isValid,sample.dataReadiness == .ready else{return}
        let pts=sample.presentationTimeStamp
        do {
            if type == .screen {
                guard sample.imageBuffer != nil,
                    let info=(CMSampleBufferGetSampleAttachmentsArray(sample,createIfNecessary:false) as? [[SCStreamFrameInfo:Any]])?.first,
                    info[.status] as? Int == SCFrameStatus.complete.rawValue else{return}
                // AVAssetWriter requires a consistent PCM format within a segment.
                // Give the output tap time to start before accepting fallback audio.
                let recent = lastDeviceAudio.map { abs((pts-$0).seconds) < 0.5 } ?? false
                if let p=current {
                    let age=(pts-p.begin).seconds
                    if rotateForAudio || age >= 12 || (age >= 0.5 && partUsesDevice != recent) {seal(pts)}
                }
                if current == nil {
                    if let space=try cache.resourceValues(forKeys:[.volumeAvailableCapacityKey]).volumeAvailableCapacity,space<500000000 {throw Problem("На диске осталось меньше 500 МБ")}
                    rotateForAudio=false
                    partUsesDevice=recent || (deviceRequested && lastDeviceAudio == nil && parts.isEmpty)
                    current=try Part(pts,w,h,quality,hdr:hdr)
                }
                guard let p=current else{return}
                if p.video.isReadyForMoreMediaData {
                    if automaticFPS != nil, let image=sample.imageBuffer {p.probe.inspect(image,at:pts)}
                    guard p.video.append(sample) else {throw p.writer.error ?? Problem("Ошибка видео")}
                    p.end=pts+CMTime(value:1,timescale:CMTimeScale(presets[quality].2))
                }
                prune(at:pts)
                let elapsed=Int((pts-(parts.first ?? p).begin).seconds)
                if elapsed != lastTick {lastTick=elapsed;tick(min(seconds,elapsed))}
            } else if device == partUsesDevice,let p=current,pts>=p.begin,p.audio.isReadyForMoreMediaData {
                if let audioEnd, (pts-audioEnd).seconds < -0.001 {return}
                guard p.accepts(sample) else {rotateForAudio=true;return}
                guard p.audio.append(sample) else {throw p.writer.error ?? Problem("Ошибка звука")}
                audioEnd=pts+sample.duration
                p.end=max(p.end,pts+sample.duration)
            }
            if let error=current?.writer.error { throw error }
        } catch {NSLog("Replay writer: %@",String(describing:error as NSError));stopped=true;failure(error.localizedDescription)}
    }
    func prune(at pts: CMTime) {
        while let first=parts.first, (pts-first.end).seconds >= Double(seconds) { parts.removeFirst() }
    }
    func seal(_ t:CMTime){
        if let p=current {p.close(t);parts.append(p);current=nil}
    }
    func save(_ folder:URL,game:String?,_ completion:@escaping(Result<URL,Error>)->Void){
        q.async {
            if let p=self.current {self.seal(max(p.end,CMClockGetTime(CMClockGetHostTimeClock())))}
            self.prune(at:self.parts.last?.end ?? .zero)
            let snapshot=self.parts
            DispatchQueue.global(qos:.userInitiated).async {
                completion(Result{try join(snapshot,folder,self.seconds,game:game,automaticFPS:self.automaticFPS)})
            }
        }
    }
    func stop(){
        q.async {
            self.stopped=true
            self.stream?.stopCapture(completionHandler:{_ in})
            self.stream=nil; self.gameAudio=nil
            self.current?.writer.cancelWriting();self.current=nil;self.parts=[]
        }
    }
}
