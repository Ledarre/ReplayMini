import Combine
import SwiftUI
import Carbon
import ServiceManagement
import ScreenCaptureKit
private func revealClip(_ url:URL) {
    NSWorkspace.shared.activateFileViewerSelecting([url])
}
final class BannerView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {true}
}
final class SaveBanner {
    static let shared = SaveBanner()
    private var panel: NSPanel?
    private var expiry: DispatchWorkItem?
    func show(_ url:URL, display:CGDirectDisplayID, title:String, action:String) {
        guard let screen = NSScreen.screens.first(where: {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32) == display
        }) ?? NSScreen.main else { return }
        expiry?.cancel()
        panel?.orderOut(nil)
        let view = BannerView(rootView:
            HStack(spacing:12) {
                Image(systemName:"checkmark.circle.fill").font(.title).foregroundStyle(.mint)
                VStack(alignment:.leading,spacing:4) {
                    HStack {
                        Text(title).font(.headline)
                        Spacer()
                        Button(action) { [weak self] in
                            self?.panel?.orderOut(nil)
                            revealClip(url)
                        }.controlSize(.small)
                    }
                    Text(verbatim:url.lastPathComponent).font(.body)
                    Text(verbatim:url.deletingLastPathComponent().path).font(.callout).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.padding(16).frame(width:380).fixedSize(horizontal:false,vertical:true)
            .background(.regularMaterial,in:RoundedRectangle(cornerRadius:18)))
        let bounds=screen.visibleFrame
        let size=view.fittingSize
        let rect=NSRect(x:bounds.maxX-size.width-18,y:bounds.maxY-size.height-18,width:size.width,height:size.height)
        let p=NSPanel(contentRect:rect,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        p.isOpaque=false; p.backgroundColor = .clear; p.hasShadow=true
        p.hidesOnDeactivate=false; p.ignoresMouseEvents=false; p.level = .statusBar
        p.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle,.transient]
        p.contentView=view; p.orderFrontRegardless(); panel=p
        let job=DispatchWorkItem { [weak p] in p?.orderOut(nil) }
        expiry=job
        DispatchQueue.main.asyncAfter(deadline:.now()+6,execute:job)
    }
}
private let translations: [String:String] = [
    "Настройки": "Settings",
    "Готово": "Done",
    "Язык": "Language",
    "Папка для клипов": "Clips folder",
    "Остановите запись для смены дисплея": "Stop recording to change the display",
    "В буфере %02d:%02d": "Buffer %02d:%02d",
    "Жду игру": "Waiting for game",
    "Пауза": "Idle",
    "Запускать Replay при входе": "Open Replay at login",
    "Только в играх": "Games only",
    "Steam, NotProton и игры macOS": "Steam, NotProton and Mac games",
    "Добавить игру": "Add game",
    "Убрать из списка": "Remove from list",
    "Запущенные приложения": "Running apps",
    "По заголовку окна · CrossOver": "By window title · CrossOver",
    "Длительность буфера": "Buffer length",
    "мин": "min",
    "Авто": "Auto",
    "Динамический диапазон": "Dynamic range",
    "Разрешите запись экрана для Replay в настройках macOS. Если доступ уже включён, перезапустите Replay.": "Allow screen recording for Replay in macOS Settings. If already enabled, relaunch Replay.",
    "Версия": "Version",
    "Качество": "Quality",
    "Дисплей": "Display",
    "Весь дисплей · звук основного выхода": "Entire display · Main output audio",
    "Весь дисплей и системный звук · без микрофона": "Entire display and system audio · No microphone",
    "Временные файлы ≈ %.1f ГБ": "Temporary files ≈ %.1f GB",
    "Выберите папку для клипов": "Choose a clips folder",
    "Выбрать…": "Choose…",
    "Выбрать": "Choose",
    "Сочетание ⌃⇧S недоступно": "Shortcut ⌃⇧S unavailable",
    "Остановить": "Stop",
    "Начать запись": "Start recording",
    "Сохранить   ⌃⇧S": "Save   ⌃⇧S",
    "Сохранить клип": "Save clip",
    "Показать в Finder": "Show in Finder",
    "Последняя сохранённая запись": "Last saved clip",
    "Выйти": "Quit",
    "Запись сохранена": "Clip saved",
    "Вход в систему · ": "Login item · ",
    "Проверьте разрешение на запись экрана в настройках конфиденциальности macOS. ": "Check Screen Recording permission in macOS Privacy & Security. ",
    "После перезапуска выберите папку заново.": "Select the folder again after restarting Replay.",
    "Запуск…": "Starting…",
    "Сохраняю…": "Saving…",
    "Папка для клипов недоступна. Выберите другую папку.": "Clips folder unavailable. Choose another folder in Settings.",
    "Выбранный дисплей недоступен. Выберите дисплей для записи.": "Selected display unavailable. Select another display.",
    "Кодек недоступен": "Codec unavailable",
    "Ошибка записи": "Recording failed",
    "Ошибка фрагмента": "Could not finish segment",
    "Не удалось завершить запись": "Could not finish recording",
    "Нет видеодорожки": "Missing video track",
    "Буфер пока пуст": "Buffer is still empty",
    "Ошибка сохранения": "Could not save clip",
    "Дисплей недоступен": "Display unavailable",
    "На диске осталось меньше 500 МБ": "Less than 500 MB of disk space remaining",
    "Ошибка видео": "Video recording failed",
    "Ошибка звука": "Audio recording failed",
    "720p · 30 кадр/с": "720p · 30 fps",
    "1080p · 30 кадр/с": "1080p · 30 fps",
    "1080p · 60 кадр/с": "1080p · 60 fps",
    "1440p · 60 кадр/с": "1440p · 60 fps"
]

class Model:ObservableObject {
    @Published var settings=false
    @Published var lastClip:URL?
    @Published var language=UserDefaults.standard.string(forKey:"interfaceLanguage") ?? "en" {
        didSet { prefs.set(language,forKey:"interfaceLanguage");refresh() }
    }
    func tr(_ value:String)->String {
        guard language=="en" else{return value}
        if let translated=translations[value] {return translated}
        for prefix in ["Запись сохранена","Вход в систему · ","Проверьте разрешение на запись экрана в настройках конфиденциальности macOS. "] where value.hasPrefix(prefix) {
            return (translations[prefix] ?? prefix)+value.dropFirst(prefix.count)
        }
        return value
    }
    let prefs=UserDefaults.standard
    @Published var minutes=10 {didSet {prefs.set(minutes,forKey:"minutes")}}
    @Published var quality=1 {didSet {prefs.set(quality,forKey:"quality")}}
    @Published var display=CGMainDisplayID()
    @Published var screens=[CGDirectDisplayID:String]()
    @Published var folder:URL?
    @Published var active=false
    @Published var busy=false
    @Published var elapsed=0
    @Published var message=""
    @Published var keyOK=false
    var recorder:Recorder?
    var refresh:()->Void = {}
    var reveal:()->Void = {}
    var hideWindow:()->Void = {}
    @Published var atLogin = SMAppService.mainApp.status == .enabled
    func setLogin(_ enabled:Bool){
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            if SMAppService.mainApp.status == .requiresApproval {SMAppService.openSystemSettingsLoginItems()}
        } catch {message="Вход в систему · "+error.localizedDescription}
        atLogin = SMAppService.mainApp.status == .enabled
    }
    @Published var gamesOnly=true
    @Published var rules=[String:String]()
    @Published var options=[String:String]()
    @Published var gameName=""
    @Published var rangeMode = RangeMode(rawValue:UserDefaults.standard.string(forKey:"rangeMode") ?? "") ?? .auto {
        didSet {prefs.set(rangeMode.rawValue,forKey:"rangeMode")}
    }
    var gamePID:pid_t?
    var autoTitle:String?
    var session=GameSession()
    var watcher:Timer?
    func watch(){
        watcher?.invalidate()
        guard gamesOnly else {return}
        let timer=Timer(timeInterval:2,repeats:true){ [weak self] _ in self?.checkGames() }
        timer.tolerance=0.25
        RunLoop.main.add(timer,forMode:.common)
        watcher=timer
        checkGames()
    }
    func checkGames(){
        guard gamesOnly,!choosingFolder,permissionTimer == nil else{return}
        let (found,_,processes)=GameScan.scan(rules,list:false)
        if let game=found.first, recorder != nil, !busy,
           game != autoTitle || gamePID != processes[game] {
            stop()
            session.running=false
        }
        let label=found.joined(separator:", ")
        if gameName != label {gameName=label}
        if !found.isEmpty && recorder != nil && !session.paused {session.running=true}
        switch session.check(!found.isEmpty,ready:folder != nil && recorder == nil && !busy) {
        case .start: start(game:found.first,pid:found.first.flatMap{processes[$0]})
        case .stop: stop(); if !busy {message=""}
        case .none: break
        }
    }
    func changeMode(_ enabled:Bool){
        permissionTimer?.invalidate();permissionTimer=nil
        if enabled {options=GameScan.scan(rules,list:true).1}
        gamesOnly=enabled; prefs.set(enabled,forKey:"gamesOnly")
        session=GameSession()
        gameName=""
        if recorder != nil {stop()}
        watch()
        if !enabled && recorder == nil {start()}
    }
    func manualStop(){
        session.running=false;session.paused = !gameName.isEmpty;session.misses=0
        stop()
    }
    func toggleRule(_ key:String){
        if rules[key] != nil {rules[key]=nil} else {rules[key]=options[key]}
        prefs.set(rules,forKey:"gameRules")
        checkGames()
    }
    init(){
        gamesOnly=prefs.object(forKey:"gamesOnly") as? Bool ?? true
        rules=prefs.dictionary(forKey:"gameRules") as? [String:String] ?? [:]
        minutes=prefs.object(forKey:"minutes") as? Int ?? 10
        quality=prefs.object(forKey:"quality") as? Int ?? 1
        var stale=false
        if let data=prefs.data(forKey:"folder"),let url=try? URL(resolvingBookmarkData:data,options:.withSecurityScope,relativeTo:nil,bookmarkDataIsStale:&stale),url.startAccessingSecurityScopedResource(){
            folder=url
            if stale {remember(url)}
            if let path=prefs.string(forKey:"lastClipPath"),fm.fileExists(atPath:path) {
                lastClip=URL(fileURLWithPath:path)
            }
        }
        monitors()
    }
    func monitors(){
        screens=[:]
        for s in NSScreen.screens {
            if let id=s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32 {screens[id]=s.localizedName}
        }
        if screens[display]==nil {display=CGMainDisplayID()}
    }
    func remember(_ url:URL){
        do {prefs.set(try url.bookmarkData(options:.withSecurityScope,includingResourceValuesForKeys:nil,relativeTo:nil),forKey:"folder")}
        catch {message="После перезапуска выберите папку заново."}
    }
    var choosingFolder = false
    func choose(){
        choosingFolder = true
        defer { choosingFolder = false }
        let panel=NSOpenPanel()
        panel.canChooseDirectories=true;panel.canChooseFiles=false;panel.canCreateDirectories=true;panel.prompt=tr("Выбрать")
        if panel.runModal() == .OK,let url=panel.url {
            folder?.stopAccessingSecurityScopedResource()
            folder=url;message="";remember(url);if gamesOnly && watcher==nil {DispatchQueue.main.async {self.watch()}}
        }
    }
    private var permissionTimer:Timer?
    private let permissionHint="Разрешите запись экрана для Replay в настройках macOS. Если доступ уже включён, перезапустите Replay."
    private func waitForPermission(game:String?) {
        permissionTimer?.invalidate()
        message=permissionHint
        refresh()
        reveal()
        let deadline=Date().addingTimeInterval(90)
        permissionTimer=Timer.scheduledTimer(withTimeInterval:1,repeats:true) { [weak self] timer in
            guard let self else {timer.invalidate();return}
            if CGPreflightScreenCaptureAccess() {
                timer.invalidate()
                self.permissionTimer=nil
                self.message=""
                self.session.running=false
                if game != nil {self.checkGames()} else {self.start()}
            } else if Date() >= deadline {
                timer.invalidate()
                self.permissionTimer=nil
                self.session.running=false
                self.session.paused=game != nil
            }
        }
    }
    func stop(){
        permissionTimer?.invalidate()
        permissionTimer=nil
        autoTitle=nil;gamePID=nil;recorder?.stop();recorder=nil;active=false;elapsed=0;refresh()
    }
    func start(game:String? = nil,pid:pid_t? = nil){
        guard let folder,recorder==nil else{return}
        if gamesOnly && game == nil {
            let (found,_,processes)=GameScan.scan(rules,list:false)
            if let first=found.first {start(game:first,pid:processes[first]);return}
        }
        permissionTimer?.invalidate()
        permissionTimer=nil
        if !CGPreflightScreenCaptureAccess() && !CGRequestScreenCaptureAccess() {
            waitForPermission(game:game)
            return
        }
        do {_ = try ClipFolder.resolve(folder,game:game)}
        catch {session.paused=true;session.running=false;message=error.localizedDescription;reveal();return}
        gamePID=pid
        autoTitle=game
        prefs.set(Int(display),forKey:"displayID")
        prefs.set(minutes,forKey:"minutes");prefs.set(quality,forKey:"quality")
        let r=Recorder(quality,minutes*60)
        recorder=r;if gamesOnly && watcher==nil {watch()};message="Запуск…";refresh()
        let id=display
        r.failure={ [weak self,weak r] msg in DispatchQueue.main.async {
            guard let self,let r,self.recorder===r else{return}
            self.manualStop();self.message=msg;self.reveal()
        }}
        r.tick={ [weak self,weak r] t in DispatchQueue.main.async {
            if let self,let r,self.recorder===r {self.elapsed=t}
        }}
        Task { @MainActor in
            do {
                try await r.start(id,pid:pid,mode:rangeMode)
                guard recorder===r else {r.stop();return}
                active=true;message="";refresh();if game == nil {hideWindow()}
            } catch {
                guard recorder===r else {return}
                if (error as NSError).code == -3801 {
                    manualStop()
                    message=permissionHint
                    reveal()
                } else {r.failure(error.localizedDescription)}
            }
        }
    }
    func save(){
        guard active,!busy,let folder,let recorder else{return}
        let destination:URL
        do {destination=try ClipFolder.resolve(folder,game:autoTitle)}
        catch {message=error.localizedDescription;reveal();return}
        busy=true;message="Сохраняю…";refresh()
        recorder.save(destination,game:autoTitle){ result in DispatchQueue.main.async {
            self.busy=false
            switch result {
            case .success(let url):
                self.lastClip=url; self.prefs.set(url.path,forKey:"lastClipPath"); self.message=""
                SaveBanner.shared.show(url,display:self.display,title:self.tr("Запись сохранена"),action:self.tr("Показать в Finder"))
            case .failure(let e): self.message=e.localizedDescription;self.reveal()
            }
            self.refresh()
        }}
    }
}
struct Panel:View {
    var measuring=false
    private var middle:some View {
                VStack(alignment:.leading,spacing:10) {
                    if m.settings {
                        Picker(m.tr("Язык"),selection:$m.language) {
                            Text("English").tag("en")
                            Text("Русский").tag("ru")
                        }.pickerStyle(.segmented)
                        Divider()
                        Toggle(m.tr("Запускать Replay при входе"),isOn:Binding(get:{m.atLogin},set:{m.setLogin($0)})).toggleStyle(.switch)
                        if m.screens.count > 1 {
                            Picker(m.tr("Дисплей"),selection:Binding(get:{m.display},set:{m.display=$0;m.prefs.set(Int($0),forKey:"displayID")})){ForEach(m.screens.keys.sorted(),id:\.self){i in Text(m.screens[i] ?? "").tag(i)}}
                                .disabled(m.recorder != nil)
                            if m.recorder != nil {Text(m.tr("Остановите запись для смены дисплея")).font(.caption).foregroundStyle(.secondary)}
                        }
                        Divider()
                        Text(m.tr("Папка для клипов")).font(.headline)
                    HStack {
                        Image(systemName:"folder")
                        Text(m.folder?.path ?? m.tr("Выберите папку для клипов")).lineLimit(1).truncationMode(.middle).help(m.folder?.path ?? "")
                        Spacer()
                        Button(m.tr("Выбрать…")){m.choose()}.disabled(m.busy)
                    }

                    } else {
                    Toggle(m.tr("Только в играх"), isOn:Binding(get:{m.gamesOnly},set:{m.changeMode($0)})).toggleStyle(.switch).disabled(m.busy)
                    if m.gamesOnly {
                        HStack {
                            Text(m.gameName.isEmpty ? m.tr("Steam, NotProton и игры macOS") : m.gameName).lineLimit(1).font(.caption).foregroundStyle(.secondary)
                            Spacer()
                            Menu(m.tr("Добавить игру")) {
                                if !m.rules.isEmpty {
                                    Section(m.tr("Убрать из списка")) {
                                        ForEach(m.rules.keys.sorted(),id:\.self) { key in Button(m.rules[key] ?? key){m.toggleRule(key)} }
                                    }
                                }
                                Section(m.tr("Запущенные приложения")) {
                                    ForEach(m.options.keys.sorted().filter{!$0.hasPrefix("win:") && m.rules[$0]==nil},id:\.self) { key in Button(m.options[key] ?? key){m.toggleRule(key)} }
                                }
                                Section(m.tr("По заголовку окна · CrossOver")) {
                                    ForEach(m.options.keys.sorted().filter{$0.hasPrefix("win:") && m.rules[$0]==nil},id:\.self) { key in Button(m.options[key] ?? key){m.toggleRule(key)} }
                                }
                            }.fixedSize()
                        }
                    }
                    VStack(alignment:.leading,spacing:10){
                        HStack {Text(m.tr("Длительность буфера"));Spacer();Text("\(m.minutes) "+m.tr("мин")).bold().monospacedDigit()}
                        Slider(value:Binding(get:{Double(m.minutes)},set:{m.minutes=Int($0)}),in:5...20,step:1)
                        Picker(m.tr("Качество"),selection:$m.quality){ForEach(labels.indices,id:\.self){Text(m.tr(labels[$0])).tag($0)}}
                        if #available(macOS 26,*) { Picker(m.tr("Динамический диапазон"),selection:$m.rangeMode) {
                            Text(m.tr("Авто")).tag(RangeMode.auto)
                            Text("SDR").tag(RangeMode.sdr)
                            Text("HDR").tag(RangeMode.hdr)
                        }.pickerStyle(.segmented) }
                        Text(m.tr(m.gamesOnly && !m.gameName.isEmpty ? "Весь дисплей · звук основного выхода" : "Весь дисплей и системный звук · без микрофона")).font(.caption).foregroundStyle(.secondary)
                        Text(String(format:m.tr("Временные файлы ≈ %.1f ГБ"),Double(presets[m.quality].3)*Double(m.minutes)*0.0075)).font(.caption).foregroundStyle(.secondary)
                    }.disabled(m.recorder != nil)
                    if let url=m.lastClip {
                        Divider()
                        VStack(alignment:.leading,spacing:4) {
                            HStack {
                                Text(m.tr("Последняя сохранённая запись")).font(.callout.bold())
                                Spacer(minLength:4)
                                Button(m.tr("Показать в Finder")){revealClip(url)}.buttonStyle(.link).font(.callout).fixedSize()
                            }
                            Text(verbatim:url.lastPathComponent).lineLimit(1).truncationMode(.middle).help(url.lastPathComponent)
                            Text(verbatim:url.deletingLastPathComponent().path).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).help(url.deletingLastPathComponent().path)
                        }.font(.callout)
                    }
                    }
                    if !m.keyOK {Text(m.tr("Сочетание ⌃⇧S недоступно")).foregroundStyle(.orange)}
                    if !m.message.isEmpty {Text(m.tr(m.message)).font(.callout).fixedSize(horizontal:false,vertical:true).textSelection(.enabled)}
                }.padding(.vertical,4).padding(.trailing,8)
                 .frame(maxWidth:.infinity,alignment:.leading)
    }
    @ObservedObject var m:Model
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            HStack {
                Image(systemName:"gobackward").font(.title2).foregroundStyle(.teal)
                Text(m.settings ? m.tr("Настройки") : "Replay").font(.headline)
                Spacer()
                Circle().fill(m.active ? Color.red : Color.secondary).frame(width:8,height:8)
                Text(m.active ? String(format:m.tr("В буфере %02d:%02d"),m.elapsed/60,m.elapsed%60) : (m.gamesOnly && m.gameName.isEmpty ? m.tr("Жду игру") : m.tr("Пауза"))).monospacedDigit()
            }
            .fixedSize(horizontal:false, vertical:true)
            if measuring {
                middle.fixedSize(horizontal:false,vertical:true)
            } else {
                ScrollView(.vertical,showsIndicators:true) {middle}
                    .scrollBounceBehavior(.basedOnSize).id(m.settings)
            }
            Divider()
            if m.settings {
                HStack {
                    if let version = Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String {
                        Text(verbatim: m.tr("Версия") + " " + version)
                            .font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    Spacer()
                    Button(m.tr("Готово")){m.settings=false}.buttonStyle(.borderedProminent)
                }
            } else {
            HStack {
                Button(m.active ? m.tr("Остановить") : m.tr("Начать запись")){if m.active {m.manualStop()} else {m.session.paused=false;m.session.running=false;m.start()}}.disabled(m.folder==nil || (!m.active && m.recorder != nil))
                Spacer()
                Button(m.keyOK ? m.tr("Сохранить   ⌃⇧S") : m.tr("Сохранить клип")){m.save()}.buttonStyle(.borderedProminent).disabled(!m.active || m.busy)
            }.controlSize(.regular).fixedSize(horizontal:false,vertical:true)
            HStack {
                Spacer()
                Button(m.tr("Настройки")){m.settings=true}
                Divider().frame(height:13)
                Button(m.tr("Выйти")){NSApp.terminate(nil)}.disabled(m.busy)
            }.buttonStyle(.link).fixedSize(horizontal:false,vertical:true)
            }
        }.padding(.horizontal,16).padding(.top,10).padding(.bottom,16)
         .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).tint(.teal)
    }
}

class Delegate:NSObject,NSApplicationDelegate,NSPopoverDelegate {
    let m=Model()
    var item:NSStatusItem!
    let popover = NSPopover()
    private var sizeObserver:AnyCancellable?
    private func fitPanel(){
        let available = (item.button?.window?.screen ?? NSScreen.main)?.visibleFrame.height ?? 600
        let probe=NSHostingView(rootView:Panel(measuring:true,m:m).frame(width:398).fixedSize(horizontal:false,vertical:true))
        let height=ceil(probe.fittingSize.height)+2
        let size=NSSize(width:398,height:min(height,max(180,available-44)))
        if popover.contentSize != size {popover.contentSize=size}
    }
    var key:EventHotKeyRef?
    func applicationDidFinishLaunching(_ notification:Notification){
        try? fm.removeItem(at:cache)
        do {try fm.createDirectory(at:cache,withIntermediateDirectories:true)} catch {m.message=error.localizedDescription}
        item=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        item.button?.target=self;item.button?.action=#selector(toggleSettings)
        m.refresh={self.update()};m.reveal={self.show()}
        m.hideWindow={ [weak self] in self?.popover.close() }
        var spec=EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        let status=InstallEventHandler(GetApplicationEventTarget(),{_,_,_ in
            DispatchQueue.main.async {delegate.m.save()}
            return noErr
        },1,&spec,nil,nil)
        m.keyOK=status==noErr && RegisterEventHotKey(UInt32(kVK_ANSI_S),UInt32(controlKey|shiftKey),EventHotKeyID(signature:0x52504C59,id:1),GetApplicationEventTarget(),0,&key)==noErr
        popover.behavior = .transient
        popover.delegate = self
        let host = NSHostingController(rootView:Panel(m:m))
        host.sizingOptions = []
        popover.contentViewController = host
        sizeObserver = Publishers.MergeMany([
            m.$settings.map { _ in () }.eraseToAnyPublisher(),
            m.$gamesOnly.map { _ in () }.eraseToAnyPublisher(),
            m.$screens.map { _ in () }.eraseToAnyPublisher(),
            m.$language.map { _ in () }.eraseToAnyPublisher(),
            m.$message.map { _ in () }.eraseToAnyPublisher(),
            m.$lastClip.map { _ in () }.eraseToAnyPublisher(),
            m.$active.map { _ in () }.eraseToAnyPublisher()
        ]).debounce(for:.milliseconds(32),scheduler:DispatchQueue.main).sink { [weak self] _ in
            guard let self, self.popover.isShown else {return}
            self.fitPanel()
        }
        update()
        guard m.message.isEmpty, let folder=m.folder else {show();return}
        guard (try? folder.resourceValues(forKeys:[.isDirectoryKey]).isDirectory)==true, fm.isWritableFile(atPath:folder.path) else {
            m.message="Папка для клипов недоступна. Выберите другую папку."
            show();return
        }
        if let stored=m.prefs.object(forKey:"displayID") as? Int {
            guard let id=UInt32(exactly:stored),m.screens[id] != nil else {
                m.prefs.removeObject(forKey:"displayID")
                m.message="Выбранный дисплей недоступен. Выберите дисплей для записи."
                show();return
            }
            m.display=id
        }
        if m.gamesOnly {m.watch()} else {m.start()}
    }
    func applicationDidChangeScreenParameters(_ notification:Notification){m.monitors()}
    func update(){
        let name = m.busy ? "square.and.arrow.down" : (m.active ? "record.circle.fill" : "gobackward")
        if let symbol = NSImage(systemSymbolName:name, accessibilityDescription:"Replay") {
            symbol.isTemplate = true
            item.button?.contentTintColor = nil
            item.button?.image = symbol
        }
        item.button?.toolTip=m.message.isEmpty ? "Replay":m.tr(m.message)
    }
    func popoverDidShow(_ notification: Notification) {
        if let panel = popover.contentViewController?.view.window {
            NotificationCenter.default.addObserver(self, selector:#selector(resized(_:)), name:NSWindow.didResizeNotification, object:panel)
        }
        alignPanel()
    }
    func popoverDidClose(_ notification: Notification) {
        NotificationCenter.default.removeObserver(self, name:NSWindow.didResizeNotification, object:nil)
    }
    @objc func resized(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in self?.alignPanel() }
    }
    func alignPanel() {
        guard popover.isShown, let panel = popover.contentViewController?.view.window,
              let button = item.button, let bar = button.window, let screen = bar.screen else { return }
        let icon = bar.convertToScreen(button.convert(button.bounds, to:nil))
        let top = min(icon.minY, screen.visibleFrame.maxY)
        if panel.frame.maxY > top + 0.5 {
            panel.setFrameTopLeftPoint(NSPoint(x:panel.frame.minX, y:top))
        }
    }
    func popoverShouldClose(_ popover: NSPopover) -> Bool {
        if m.choosingFolder { return false }
        if let event = NSApp.currentEvent, event.type == .leftMouseDown,
           event.window === item.button?.window { return false }
        return true
    }
    func applicationDidResignActive(_ notification: Notification) {
        if !m.choosingFolder && NSApp.modalWindow == nil { popover.close() }
    }
    @objc func toggleSettings(){
        if popover.isShown { popover.close() } else { show() }
    }
    func show(_ retries: Int = 12){
        guard let button = item.button, let bar = button.window, bar.frame.height > 0 else {
            if retries > 0 {
                DispatchQueue.main.asyncAfter(deadline:.now()+0.1) { [weak self] in self?.show(retries-1) }
            }
            return
        }
        m.monitors()
        m.settings = m.folder == nil || m.message.hasPrefix("Папка для клипов недоступна")
        m.atLogin = SMAppService.mainApp.status == .enabled
        if m.gamesOnly {m.options=GameScan.scan(m.rules,list:true).1}
        NSApp.activate(ignoringOtherApps:true)
        fitPanel()
        popover.show(relativeTo:button.bounds, of:button, preferredEdge:.minY)
        DispatchQueue.main.async { [weak self] in self?.alignPanel() }
        popover.contentViewController?.view.window?.makeKey()
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{show();return true}
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply{m.busy ? .terminateCancel:.terminateNow}
    func applicationWillTerminate(_ n:Notification){m.stop();try? fm.removeItem(at:cache)}
}
let app=NSApplication.shared
let delegate=Delegate()
app.delegate=delegate
app.run()
