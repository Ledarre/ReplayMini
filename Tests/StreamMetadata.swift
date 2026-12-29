import AppKit
import ScreenCaptureKit
import AVFoundation

// Local experiment. Capture only the test window. No frames saved.
final class Sink:NSObject, SCStreamOutput {
    var probe=RangeProbe()
    var seen=Set<String>()
    func stream(_ stream:SCStream,didOutputSampleBuffer sample:CMSampleBuffer,of type:SCStreamOutputType) {
        guard let image=sample.imageBuffer else{return}
        probe.inspect(image,at:sample.presentationTimeStamp)
        var fields=[String:String]()
        func collect(_ prefix:String,_ dict:NSDictionary?) {
            guard let dict else{return}
            for (key,value) in dict {
                let name=String(describing:key)
                let detail=name.range(of:"color|light|headroom|hdr|edr|range|transfer|mastering|luminance|matrix|gamma|brightness",options:[.regularExpression,.caseInsensitive]) != nil
                fields[prefix+name]=detail ? String(String(describing:value).prefix(125)) : "-"
            }
        }
        for mode in [CVAttachmentMode.shouldPropagate,.shouldNotPropagate] {
            collect("pixel.",CVBufferCopyAttachments(image,mode) as NSDictionary?)
        }
        for mode in [kCMAttachmentMode_ShouldPropagate,kCMAttachmentMode_ShouldNotPropagate] {
            collect("sample.",CMCopyDictionaryOfAttachments(allocator:nil,target:sample,attachmentMode:mode) as NSDictionary?)
        }
        if let desc=sample.formatDescription {collect("format.",CMFormatDescriptionGetExtensions(desc) as NSDictionary?)}
        collect("frame.",(CMSampleBufferGetSampleAttachmentsArray(sample,createIfNecessary:false) as? [NSDictionary])?.first)
        let summary=fields.keys.sorted().map{"\($0)=\(fields[$0]!)"}.joined(separator:" ")
        if seen.insert(summary).inserted {print(summary)}
        if CVPixelBufferLockBaseAddress(image,.readOnly)==0 {
            defer {CVPixelBufferUnlockBaseAddress(image,.readOnly)}
            if let base=CVPixelBufferGetBaseAddressOfPlane(image,0) {
                var peak:UInt16=0; for y in stride(from:0,to:CVPixelBufferGetHeightOfPlane(image,0),by:4) {
                for x in stride(from:0,to:CVPixelBufferGetWidthOfPlane(image,0),by:4) {
                peak=max(peak,base.advanced(by:y*CVPixelBufferGetBytesPerRowOfPlane(image,0)).assumingMemoryBound(to:UInt16.self)[x] >> 6) }}; print("peak",peak)
            }
        }
    }
}

@main struct Test {
    @MainActor static func main() async throws {
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.finishLaunching()
        let w=NSWindow(contentRect:NSRect(x:0,y:0,width:640,height:360),styleMask:.borderless,backing:.buffered,defer:false)
        w.center()
        let layer=CALayer()
        layer.contentsFormat = .RGBA16Float
        w.contentView!.layer=layer
        w.contentView!.wantsLayer=true
        w.level = .floating
        w.orderFrontRegardless()
        defer {w.orderOut(nil)}
        print("display",w.screen?.maximumPotentialExtendedDynamicRangeColorComponentValue ?? 0)
        let content=try await SCShareableContent.excludingDesktopWindows(false,onScreenWindowsOnly:true)
        guard let d=content.displays.first(where:{$0.displayID==CGMainDisplayID()}),
              let window=content.windows.first(where:{$0.windowID==w.windowNumber}) else {print("No window");return}
        let filter=SCContentFilter(display:d,including:[window])
        let c=SCStreamConfiguration(preset:.captureHDRRecordingPreservedSDRHDR10)
        c.width=640;c.height=400;c.showsCursor=false
        let stream=SCStream(filter:filter,configuration:c,delegate:nil)
        let sink=Sink()
        try stream.addStreamOutput(sink,type:.screen,sampleHandlerQueue:.main)
        try await stream.startCapture()
        for (edr,level) in [(false,1.0),(true,1.0),(true,1.2),(true,1.5),(true,2.0),(true,3.0),(true,6.0),(false,1.0)] {
            print("test",edr,level)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.preferredDynamicRange = edr ? .high : .standard
            layer.backgroundColor=CGColor(colorSpace:CGColorSpace(name:CGColorSpace.extendedLinearSRGB)!,components:[level,level,level,1])
            CATransaction.commit()
            try await Task.sleep(for:.milliseconds(250))
            sink.probe=RangeProbe()
            try await Task.sleep(for:.milliseconds(650))
            print("detected",sink.probe.lastHighlight == nil ? "SDR":"HDR")
        }
        try await stream.stopCapture()
    }
}
