import SwiftUI

/// 「等一个回复」的界面。
///
/// 界面本身很简单 —— 这一页真正的内容在灵动岛上，
/// 所以**发完之后请把 app 划到后台，或者锁屏**，那才是它要工作的地方。
struct ReplyView: View {
    @StateObject private var session = ReplySession()
    @State private var input = "在吗"
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 20) {
            Text("等一个回复").font(.title2.bold())
            Text("发出去之后**锁屏**看灵动岛 —— 界面在那儿，不在这儿。")
                .font(.footnote).foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            HStack {
                TextField("说点什么", text: $input)
                    .textFieldStyle(.roundedBorder)
                    .disabled(session.running)
                Button("发") { session.send(input) }
                    .buttonStyle(.borderedProminent)
                    .disabled(session.running || input.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            // 屏幕上也把状态显示出来 —— 不是为了好看，是为了**能对照**：
            // 灵动岛上显示的和这里显示的必须永远一致，
            // 不一致就说明有一路的状态没推上去。
            if let phase = session.phase {
                HStack(spacing: 8) {
                    Circle().fill(color(phase)).frame(width: 8, height: 8)
                    Text(text(phase)).font(.caption).foregroundStyle(.secondary)
                }
            }

            ScrollView {
                Text(session.text.isEmpty ? " " : session.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .font(.body)
            }
            .frame(maxHeight: 180)

            if let note = session.note {
                Text(note).font(.caption).foregroundStyle(.orange)
            }
            Spacer()
        }
        .padding(24)
        // 冷启动收摊：上一次的那张卡可能还挂在锁屏上（见 ReplySession.reattach）
        .task { await session.reattach() }
        .onChange(of: scenePhase) { _, p in
            if p == .active { Task { await session.reattach() } }
        }
    }

    private func color(_ p: ReplyAttributes.ContentState.Phase) -> Color {
        switch p {
        case .thinking: return .yellow
        case .speaking: return .cyan
        case .done:     return .green
        case .failed:   return .orange
        }
    }

    private func text(_ p: ReplyAttributes.ContentState.Phase) -> String {
        switch p {
        case .thinking: return "在想"
        case .speaking: return "在说"
        case .done:     return "说完了"
        case .failed:   return "断了"
        }
    }
}
