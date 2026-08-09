import ActivityKit
import SwiftUI
import WidgetKit

/// 「等一个回复」的锁屏卡 + 灵动岛。
///
/// 跟倒计时那个最大的不同：**这里每一帧都是你推上来的**，
/// 系统不会替你画任何会变的东西。所以每一种形态都要回答同一个问题 ——
/// **这么点地方，最少要说什么，用户才知道发生了什么。**
struct ReplyLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ReplyAttributes.self) { context in
            // ── 锁屏 / 通知中心 ──
            HStack(alignment: .top, spacing: 12) {
                dot(context.state.phase).padding(.top, 6)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(context.attributes.title).font(.headline)
                        Text(label(context.state.phase))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    // 🔴 **有字就给字，别一直显示"正在回复…"。**
                    // 已经吐出来的那半句，比任何状态文案都让人安心 ——
                    // 它证明的不是"系统在转"，是"对面真的在说话"。
                    if !context.state.preview.isEmpty {
                        Text(context.state.preview)
                            .font(.subheadline).foregroundStyle(.primary.opacity(0.85))
                            .lineLimit(2)
                    } else if let note = context.state.note {
                        Text(note).font(.caption).foregroundStyle(.orange)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding()
            .activityBackgroundTint(.black.opacity(0.5))

        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        dot(context.state.phase)
                        Text(context.attributes.title).font(.caption).bold()
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(label(context.state.phase))
                        .font(.caption).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.preview.isEmpty
                         ? (context.state.note ?? "…")
                         : context.state.preview)
                        .font(.callout)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                dot(context.state.phase)
            } compactTrailing: {
                // 🔴 **紧凑态放不下正文，别试。**
                // 四五个字符的宽度，塞半句话进去只会被砍成乱码。
                // 这儿只回答一个问题：**他在动吗。**
                Text(label(context.state.phase))
                    .font(.caption2)
                    .frame(maxWidth: 40)
            } minimal: {
                dot(context.state.phase)
            }
            .keylineTint(.cyan)
        }
    }

    /// 🔴 **状态点不要四个状态共用一颗灰点。**
    ///
    /// 真事：某一版把「在想 / 在说 / 完成 / 断了」画成了同一颗点，
    /// 只有文字在变。而灵动岛紧凑态**根本没地方放那行文字** ——
    /// 于是四个完全不同的处境，在屏幕上长得一模一样。
    ///
    /// 颜色是这儿唯一带宽足够的通道，别浪费掉。
    @ViewBuilder
    private func dot(_ p: ReplyAttributes.ContentState.Phase) -> some View {
        Circle()
            .fill(color(p))
            .frame(width: 9, height: 9)
            // 只有"在想"是空心的：**还没开口，就别画得像已经在说了。**
            .overlay(Circle().stroke(color(p), lineWidth: p == .thinking ? 1.5 : 0)
                        .scaleEffect(p == .thinking ? 1.8 : 1))
            .opacity(p == .thinking ? 0.75 : 1)
    }

    private func color(_ p: ReplyAttributes.ContentState.Phase) -> Color {
        switch p {
        case .thinking: return .yellow
        case .speaking: return .cyan
        case .done:     return .green
        case .failed:   return .orange
        }
    }

    private func label(_ p: ReplyAttributes.ContentState.Phase) -> String {
        switch p {
        case .thinking: return "在想"
        case .speaking: return "在说"
        case .done:     return "说完"
        case .failed:   return "断了"
        }
    }
}
