import AppKit

enum GameScan {
    static func title(_ name:String, path:String) -> String {
        if let base=path.range(of:"/steamapps/common/",options:.caseInsensitive),
           let folder=path[base.upperBound...].split(separator:"/").first {return String(folder)}
        if name.lowercased().hasSuffix(".exe") {return String(name.dropLast(4))}
        if ["wine","launcher","wine64","wine64-preloader"].contains(name.lowercased()),
           let game=path.components(separatedBy:"/").last(where:{$0.hasSuffix(".app") && !$0.lowercased().hasPrefix("wine")}) {
            return String(game.dropLast(4))
        }
        return name
    }
    static func prefix(_ game:String?) -> String {
        guard let game else {return "Replay"}
        let invalid=CharacterSet.controlCharacters.union(CharacterSet(charactersIn:"/:\\"))
        let cleaned=game.components(separatedBy:invalid).joined(separator:" ").split(whereSeparator:{$0.isWhitespace}).joined(separator:" ")
        var result=""
        for c in cleaned {
            if result.utf8.count + String(c).utf8.count > 155 { break }
            result.append(c)
        }
        result=result.trimmingCharacters(in:CharacterSet(charactersIn:" ."))
        return result.isEmpty ? "Replay" : result
    }

    static func automatic(_ id:String, _ path:String, _ category:String) -> Bool {
        let key=id.lowercased()
        if ["com.valvesoftware.steam","com.notproton.notproton","com.codeweavers.crossover","com.epicgames.epicgameslauncher"].contains(key) || key.contains("steamhelper") || key.contains("steamwebhelper") { return false }
        if ["com.notproton.game.","com.notproton.launcher."].contains(where:{key.hasPrefix($0) && Int(key.dropFirst($0.count)) != nil}) {return true}
        if path.lowercased().contains("/steamapps/common/") && !path.lowercased().contains("/contents/") {return true}
        return category == "public.app-category.games" || category.hasSuffix("-games")
    }
    private static var categories=[String:String]()
    private static func category(_ app:NSRunningApplication) -> String {
        guard app.activationPolicy == .regular, let url=app.bundleURL else {return ""}
        if let value=categories[url.path] {return value}
        let value=Bundle(url:url)?.object(forInfoDictionaryKey:"LSApplicationCategoryType") as? String ?? ""
        categories[url.path]=value
        return value
    }
    static func scan(_ rules:[String:String], list:Bool) -> ([String],[String:String],[String:pid_t]) {
        let front=NSWorkspace.shared.frontmostApplication?.processIdentifier
        var preferred:String?
        var processes = [String:pid_t]()
        func register(_ name:String,_ pid:pid_t) {
            detected.insert(name)
            if processes[name] == nil || pid == front { processes[name]=pid }
            if pid == front {preferred=name}
        }
        var detected=Set<String>(), options=[String:String]()
        for app in NSWorkspace.shared.runningApplications where !app.isTerminated && app.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            let id=app.bundleIdentifier ?? ""
            let path=app.bundleURL?.path ?? ""
            let nativeName=app.localizedName ?? id
            let name=title(nativeName,path:path)
            let key="id:"+id
            let category=Self.category(app)
            if automatic(id,path,category) {register(name,app.processIdentifier)}
            else if rules[key] != nil {register(nativeName,app.processIdentifier)}
            if list && !id.isEmpty && app.activationPolicy == .regular && !["com.valvesoftware.steam","com.notproton.notproton","com.codeweavers.crossover"].contains(id.lowercased()) {options[key]=name}
        }
        if list || rules.keys.contains(where:{$0.hasPrefix("win:") || $0.hasPrefix("exe:")}) {
            let windows=CGWindowListCopyWindowInfo(.optionAll,kCGNullWindowID) as? [[String:Any]] ?? []
            for w in windows {
                guard w[kCGWindowLayer as String] as? Int == 0,
                      let owner=w[kCGWindowOwnerName as String] as? String,
                      let pid=w[kCGWindowOwnerPID as String] as? Int32, pid != ProcessInfo.processInfo.processIdentifier else {continue}
                let exe=owner.lowercased()
                if exe.hasSuffix(".exe") && !["steam.exe","steamwebhelper.exe","explorer.exe","services.exe"].contains(exe) {
                    let k="exe:"+exe
                    if list {options[k]=owner}
                    if rules[k] != nil {register(owner,pid)}
                }
                guard let title=w[kCGWindowName as String] as? String, !title.isEmpty, title != "Steam" else {continue}
                let k="win:"+owner+"\n"+title
                if list {options[k]=title+" · "+owner}
                if rules[k] != nil {register(owner,pid)}
            }
        }
        return ((preferred.map {[$0]} ?? []) + detected.filter{$0 != preferred}.sorted(),options,processes)
    }
}

struct GameSession {
    enum Action { case start, stop, none }
    var running=false
    var paused=false
    var misses=0
    mutating func check(_ found:Bool, ready:Bool) -> Action {
        if found {
            misses=0
            if !running && !paused && ready {running=true;return .start}
        } else {
            misses=min(3,misses+1)
            if misses>=3 {
                paused=false
                if running {running=false;return .stop}
            }
        }
        return .none
    }
}

enum ClipFolder {
    static func resolve(_ root: URL, game: String?, defaults: UserDefaults = .standard) throws -> URL {
        guard let game else { return root }
        let base = root.resolvingSymlinksInPath().standardizedFileURL
        let key = "clipDirectory." + base.path + "/" + Data(game.utf8).base64EncodedString()
        var stale = false
        if let bookmark = defaults.data(forKey:key),
           let url = try? URL(resolvingBookmarkData:bookmark, options:[.withoutUI,.withoutMounting], relativeTo:nil, bookmarkDataIsStale:&stale),
           url.resolvingSymlinksInPath().deletingLastPathComponent().path == base.path,
           (try? url.resourceValues(forKeys:[.isDirectoryKey]).isDirectory) == true {
            if stale { defaults.set(try url.bookmarkData(),forKey:key) }
            return url
        }
        let url = base.appendingPathComponent(GameScan.prefix(game),isDirectory:true)
        let manager = FileManager.default
        if !manager.fileExists(atPath:url.path) {
            try manager.createDirectory(at:url,withIntermediateDirectories:false)
        }
        guard url.resolvingSymlinksInPath().path == url.path,
              try url.resourceValues(forKeys:[.isDirectoryKey]).isDirectory == true else {
            throw CocoaError(.fileWriteInvalidFileName)
        }
        defaults.set(try url.bookmarkData(),forKey:key)
        return url
    }
}
