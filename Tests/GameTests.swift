import Foundation
@main struct Tests {
static func main(){
 for id in ["com.valvesoftware.steam","com.notproton.NotProton","com.codeweavers.CrossOver"] {precondition(!GameScan.automatic(id,"","public.app-category.games"))}
 for id in ["com.notproton.game.5008520","com.notproton.launcher.292030","com.notproton.game.870780"] {precondition(GameScan.automatic(id,"",""))}
 precondition(GameScan.automatic("","/Library/steamapps/common/Test/Game.app",""))
 precondition(GameScan.automatic("","","public.app-category.action-games"))
 precondition(!GameScan.automatic("","","public.app-category.utilities"))
 var s=GameSession()
 precondition(s.check(false,ready:true) == .none)
 precondition(s.check(true,ready:false) == .none)
 precondition(s.check(true,ready:true) == .start)
 precondition(s.check(true,ready:true) == .none)
 for _ in 0..<2 {precondition(s.check(false,ready:true) == .none)}
 precondition(s.check(true,ready:true) == .none)
 for _ in 0..<2 {precondition(s.check(false,ready:true) == .none)}
 precondition(s.check(false,ready:true) == .stop)
 precondition(s.check(true,ready:true) == .start)
 s.paused=true;s.running=false;s.misses=0
 precondition(s.check(true,ready:true) == .none)
 for _ in 0..<3 {precondition(s.check(false,ready:true) == .none)}
 precondition(s.check(true,ready:true) == .start)
 precondition(GameScan.prefix(nil)=="Replay")
 precondition(GameScan.prefix(" /:.. ")=="Replay")
 precondition(GameScan.prefix("Ведьмак 3: Дикая Охота")=="Ведьмак 3 Дикая Охота")
 precondition(GameScan.prefix(String(repeating:"я",count:200)).utf8.count<=155)
 precondition(GameScan.title("Game",path:"/Steam/steamapps/common/Control/Game.app")=="Control")
 precondition(GameScan.title("Hollow Knight.exe",path:"")=="Hollow Knight")
 precondition(GameScan.title("Control Ultimate Edition",path:"/runner/wine.app")=="Control Ultimate Edition")
 print("PASS")
}}
