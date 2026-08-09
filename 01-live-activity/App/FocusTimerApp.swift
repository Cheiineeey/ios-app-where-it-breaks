import SwiftUI

@main
struct FocusTimerApp: App {
    var body: some Scene {
        WindowGroup {
            // 两个示例，对应灵动岛的两大类：
            // ① 时间类 —— 存一个截止时刻，之后系统自己画（省心，但只能是时间）
            // ② 状态类 —— 每一帧都是你推的（什么都能显示，但 app 得活着）
            TabView {
                ContentView()
                    .tabItem { Label("倒计时", systemImage: "timer") }
                ReplyView()
                    .tabItem { Label("等回复", systemImage: "ellipsis.bubble") }
            }
        }
    }
}
