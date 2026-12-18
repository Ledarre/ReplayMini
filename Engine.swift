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

final class Part {
    let url = cache.appendingPathComponent(UUID().uuidString+".mov")
    let begin:CMTime
    var end:CMTime
    private(set) var writer:AVAssetWriter!
    private(set) var video:AVAssetWriterInput!
    private(set) var audio:AVAssetWriterInput!
    private(set) var finishError: Error?
    let ready = DispatchGroup()
    init(_ pts:CMTime,_ w:Int,_ h:Int,_ quality:Int) throws {
        begin=pts; end=pts
        let (_,_,fps,rate)=presets[quality]
        writer=try AVAssetWriter(outputURL:url,fileType:.mov)
        video=AVAssetWriterInput(mediaType:.video,outputSettings:[
            AVVideoCodecKey:AVVideoCodecType.h264,AVVideoWidthKey:w,AVVideoHeightKey:h,
            AVVideoEncoderSpecificationKey:[kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder as String:true],
            AVVideoCompressionPropertiesKey:[AVVideoAverageBitRateKey:rate*1000000,AVVideoExpectedSourceFrameRateKey:fps,AVVideoMaxKeyFrameIntervalKey:fps,AVVideoAllowFrameReorderingKey:false]])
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

func join(_ parts:[Part], _ folder:URL,_ seconds:Int, game:String? = nil) throws -> URL {
    let movie=AVMutableComposition()
    let v=movie.addMutableTrack(withMediaType:.video,preferredTrackID:kCMPersistentTrackID_Invalid)!
    let a=movie.addMutableTrack(withMediaType:.audio,preferredTrackID:kCMPersistentTrackID_Invalid)!
    var cursor=CMTime.zero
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
        cursor=cursor+range.duration
    }
    guard cursor > .zero, let session=AVAssetExportSession(asset:movie,presetName:AVAssetExportPresetPassthrough) else {throw Problem("Буфер пока пуст")}
    let date=DateFormatter(); date.dateFormat="yyyy-MM-dd HH.mm.ss"
    let url=folder.appendingPathComponent(GameScan.prefix(game)+" "+date.string(from:Date())+" "+UUID().uuidString.prefix(4)+".mov")
    session.outputURL=url; session.outputFileType = .mov
    let start=max(.zero,cursor-CMTime(value:Int64(seconds),timescale:1))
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
    func start(_ id:CGDirectDisplayID) async throws {
        let content=try await SCShareableContent.excludingDesktopWindows(false,onScreenWindowsOnly:true)
        guard let d=content.displays.first(where:{$0.displayID==id}) else {throw Problem("Дисплей недоступен")}
        let own = content.applications.filter { $0.processID == ProcessInfo.processInfo.processIdentifier }
        let filter=SCContentFilter(display:d,excludingApplications:own,exceptingWindows:[])
        let (x,y,fps,_)=presets[quality]
        let scale=min(Double(x)/Double(d.width),Double(y)/Double(d.height),Double(filter.pointPixelScale))
        w=Int(Double(d.width)*scale)/2*2; h=Int(Double(d.height)*scale)/2*2
        let c=SCStreamConfiguration()
        c.width=w;c.height=h;c.minimumFrameInterval=CMTime(value:1,timescale:CMTimeScale(fps))
        c.pixelFormat=kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        c.capturesAudio=true;c.sampleRate=48000;c.channelCount=2;c.excludesCurrentProcessAudio=true
        let s=SCStream(filter:filter,configuration:c,delegate:self)
        stream=s
        for type in [SCStreamOutputType.screen,.audio] {try s.addStreamOutput(self,type:type,sampleHandlerQueue:q)}
        try await s.startCapture()
    }
    func stream(_ stream:SCStream,didStopWithError error:Error){failure(error.localizedDescription)}
    func stream(_ stream:SCStream,didOutputSampleBuffer sample:CMSampleBuffer,of type:SCStreamOutputType){
        guard !stopped,sample.isValid,sample.dataReadiness == .ready else{return}
        let pts=sample.presentationTimeStamp
        do {
            if type == .screen {
                guard sample.imageBuffer != nil,
                    let info=(CMSampleBufferGetSampleAttachmentsArray(sample,createIfNecessary:false) as? [[SCStreamFrameInfo:Any]])?.first,
                    info[.status] as? Int == SCFrameStatus.complete.rawValue else{return}
                if let p=current, (pts-p.begin).seconds >= 12 {seal(pts)}
                if current == nil {
                    if let space=try cache.resourceValues(forKeys:[.volumeAvailableCapacityKey]).volumeAvailableCapacity,space<500000000 {throw Problem("На диске осталось меньше 500 МБ")}
                    current=try Part(pts,w,h,quality)
                }
                guard let p=current else{return}
                if p.video.isReadyForMoreMediaData {
                    guard p.video.append(sample) else {throw p.writer.error ?? Problem("Ошибка видео")}
                    p.end=pts+CMTime(value:1,timescale:CMTimeScale(presets[quality].2))
                }
                prune(at:pts)
                let elapsed=Int((pts-(parts.first ?? p).begin).seconds)
                if elapsed != lastTick {lastTick=elapsed;tick(min(seconds,elapsed))}
            } else if let p=current,pts>=p.begin,p.audio.isReadyForMoreMediaData {
                guard p.audio.append(sample) else {throw p.writer.error ?? Problem("Ошибка звука")}
                p.end=max(p.end,pts+sample.duration)
            }
            if let error=current?.writer.error { throw error }
        } catch {stopped=true;failure(error.localizedDescription)}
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
                completion(Result{try join(snapshot,folder,self.seconds,game:game)})
            }
        }
    }
    func stop(){
        q.async {
            self.stopped=true
            self.stream?.stopCapture(completionHandler:{_ in})
            self.stream=nil
            self.current?.writer.cancelWriting();self.current=nil;self.parts=[]
        }
    }
}
