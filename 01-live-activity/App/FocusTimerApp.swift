import SwiftUI

@main
struct FocusTimerApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                // 主角：让你的角色一直待在灵动岛上
                PetView()
                    .tabItem { Label("桌宠", systemImage: "pawprint.fill") }
                // 下面两个是灵动岛的两种驱动方式，各自演示一类技术：
                // ① 时间类 —— 存一个截止时刻，之后系统自己画（省心，但只能是时间）
                ContentView()
                    .tabItem { Label("倒计时", systemImage: "timer") }
                // ② 状态类 —— 每一帧都是你推的（什么都能显示，但 app 得活着）
                ReplyView()
                    .tabItem { Label("等回复", systemImage: "ellipsis.bubble") }
            }
        }
    }
}
