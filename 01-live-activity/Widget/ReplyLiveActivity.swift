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
                // 🔴 **紧凑态的宽度是硬上限**（中文两个字左右）。
                // 塞不下的话系统直接砍掉 —— 这儿只回答一个问题：**他在动吗。**
                //
                // ⚠️ **调试时注意**：状态切换（「在想」→「在说」）是有转场动画的，
                // 截图很容易抓到中间那一帧 —— 看起来像**第二个字被裁掉了一半**。
                // 那不是布局问题，是动画正演到一半。
                // 判断是不是真的放不下，要看**稳定之后**的那一帧。
                // 别加 `.frame(maxWidth:)` —— 会把内容顶到中间去，见 FocusLiveActivity
                Text(label(context.state.phase))
                    .font(.caption2)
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
    /// 🔴 **在紧凑态里，"用大小表达状态"这条路是走不通的。**
    ///
    /// 第一版给"在想"套了一圈 1.8 倍的光环，想表达"还没开口"。
    /// 真机上的结果是：那一圈在紧凑态那么小的地方**只显得笨重**，
    /// 而且它一变大就把旁边本来就不够的宽度又挤掉一块。
    ///
    /// 灵动岛紧凑态的尺寸是系统定的，你能动的只有**颜色和形状**。
    /// 所以改成同样大小：**空心 = 还没开口，实心 = 在说了。**
    @ViewBuilder
    private func dot(_ p: ReplyAttributes.ContentState.Phase) -> some View {
        if p == .thinking {
            Circle().stroke(color(p), lineWidth: 2).frame(width: 8, height: 8)
        } else {
            Circle().fill(color(p)).frame(width: 8, height: 8)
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

    private func label(_ p: ReplyAttributes.ContentState.Phase) -> String {
        switch p {
        case .thinking: return "在想"
        case .speaking: return "在说"
        case .done:     return "说完"
        case .failed:   return "断了"
        }
    }
}
