import SwiftUI

struct ContentView: View {
    @StateObject private var session = FocusSession()
    @State private var minutes = 25
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 24) {
            Text("\(session.todayMinutes)")
                .font(.system(size: 56, weight: .light))
                .monospacedDigit()
            Text("今天专注（分钟）")
                .font(.footnote).foregroundStyle(.secondary)

            if !session.enabled {
                // 权限被关掉的时候要说话。**别让按钮按下去没反应** ——
                // 那会让人以为是 bug，其实是他自己在设置里关的。
                Text("实时活动被关掉了：设置 → FocusTimer → 实时活动")
                    .font(.caption).foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }

            Picker("时长", selection: $minutes) {
                ForEach([1, 25, 45], id: \.self) { Text("\($0) 分") }
            }
            .pickerStyle(.segmented)
            .disabled(session.running)

            HStack(spacing: 12) {
                if session.running {
                    Button(session.paused ? "继续" : "暂停") {
                        session.paused ? session.resume() : session.pause()
                    }
                    .buttonStyle(.bordered)
                    Button("结束") { session.finish() }
                        .buttonStyle(.borderedProminent)
                } else {
                    Button("开始专注") { session.start(minutes: minutes) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!session.enabled)
                }
            }
        }
        .padding(32)
        // 冷启动接回还活着的那个（见 FocusSession.reattach 的注释）
        .task { session.reattach() }
        // 🔴 回前台再查一次「时间到了没」。**倒计时归零那一刻没有任何人在场** ——
        // 系统只是在画秒数，我们的代码不在那儿跑，app 也不会被叫醒。
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session.reattach(); session.checkExpiry() }
        }
    }
}
