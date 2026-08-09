import SwiftUI

/// 桌宠这一页。**整个工程的主界面。**
struct PetView: View {
    @StateObject private var pet = PetCompanion()
    @State private var line = ""
    @Environment(\.scenePhase) private var scenePhase

    private let presets = ["在你旁边", "睡了", "在等你", "饿了", "看着你写字"]

    var body: some View {
        VStack(spacing: 22) {
            Image(systemName: pet.settled ? "pawprint.fill" : "pawprint")
                .font(.system(size: 52))
                .foregroundStyle(pet.settled ? .pink : .secondary)

            Text(pet.settled ? "它在灵动岛上" : "它还没上去")
                .font(.title3.bold())
            Text(pet.settled
                 ? "锁屏看看 —— 长按灵动岛能展开。"
                 : "点下面那个按钮，它就上去待着。")
                .font(.footnote).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if let trouble = pet.trouble {
                Text(trouble)
                    .font(.caption).foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }

            if pet.settled {
                VStack(spacing: 10) {
                    Text("它现在：\(pet.mood)").font(.subheadline)
                    // 换一句话 = 让它"活"一下。这是常驻活动唯一能表达"我还在"的方式。
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 88))], spacing: 8) {
                        ForEach(presets, id: \.self) { p in
                            Button(p) { Task { await pet.say(p) } }
                                .buttonStyle(.bordered)
                                .font(.caption)
                        }
                    }
                }
            }

            Spacer()

            if pet.settled {
                Button("收起来") { Task { await pet.dismiss() } }
                    .buttonStyle(.bordered)
            } else {
                Button("让它待在灵动岛上") { Task { await pet.settle() } }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(28)
        // 🔴 每次回前台都确认它还在不在 —— 系统结束、用户划掉、手机重启
        // 都不会通知你（见 PetCompanion.recheck）
        .task { await pet.recheck() }
        .onChange(of: scenePhase) { _, p in
            if p == .active { Task { await pet.recheck() } }
        }
    }
}
