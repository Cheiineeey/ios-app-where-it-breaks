import ActivityKit
import SwiftUI
import WidgetKit

/// 锁屏卡片 + 灵动岛。**同一个 `ActivityConfiguration` 里配四种形态。**
struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusAttributes.self) { context in
            // ── 锁屏 / 通知中心那张卡 ──
            HStack(spacing: 14) {
                Image(systemName: "timer")
                    .font(.title2)
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.attributes.title)
                        .font(.headline)
                    countdown(context)
                        .font(.system(size: 28, weight: .light))
                        .monospacedDigit()
                }
                Spacer()
            }
            .padding()
            .activityBackgroundTint(.black.opacity(0.5))

        } dynamicIsland: { context in
            DynamicIsland {
                // ── 长按展开的样子 ──
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "timer").foregroundStyle(.tint)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdown(context)
                        .font(.system(size: 20, weight: .medium))
                        .monospacedDigit()
                        // 🔴 **展开区里一定要给对齐方式**，默认居中会跟别的区域打架
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.attributes.title)
                        .font(.caption).foregroundStyle(.secondary)
                }
            } compactLeading: {
                Image(systemName: "timer").foregroundStyle(.tint)
            } compactTrailing: {
                // 🔴 **紧凑态的宽度是有硬上限的**（大约四五个字符）。
                // 塞不下的话系统会直接把它砍掉或者不显示 ——
                // 所以这儿只放 `mm:ss`，不放标题、不放进度条。
                countdown(context)
                    .monospacedDigit()
                    .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(.tint)
            }
            .keylineTint(.orange)
        }
    }

    /// 🔴🔴 **这一行是整篇文章的核心。**
    ///
    /// `Text(timerInterval:countsDown:)` 是**系统在画那个秒数**，不是我们。
    /// Live Activity 里没有我们的代码在跑 —— 你起不了 `Timer`，
    /// 也不能靠 `onReceive` 每秒刷新。你能做的只有把「截止时刻」交出去。
    ///
    /// 新手最容易写成"存剩余秒数 + 每秒 update 一次"。那样会撞两堵墙：
    /// ① 更新频率被系统限流，秒数一卡一卡的；
    /// ② 耗电，而且 app 被划掉之后就彻底不动了。
    ///
    /// 暂停的时候没有"截止时刻"这回事，所以退回自己格式化的静态文字。
    ///
    /// 🔴🔴 **区间的两头都要用固定时刻，绝对不能拿 `Date()` 当开头。**
    ///
    /// 写成 `Date()...state.endsAt` 会在倒计时归零那一刻炸掉：
    /// `ClosedRange` 要求 lowerBound <= upperBound，越界不是显示错误，
    /// 是 **fatalError** —— 整个 widget extension 当场死掉。
    ///
    /// 死掉之后的现象**完全不像崩溃**：灵动岛不会消失、也不会报错，
    /// 系统只是把最后一帧快照留在那儿（所以数字冻在 0:00），
    /// 然后在上面盖一个转圈的加载占位。看起来像"卡住了"，其实是崩了。
    /// 🔴 这是"静默失败"最贵的一种：**唯一的症状是一个转圈。**
    ///
    /// 用 `startedAt...endsAt`：两头都是存下来的固定值，永远不会反转。
    /// 倒计时过了 upperBound 之后系统自己会停在 0:00，不需要我们兜底。
    @ViewBuilder
    private func countdown(_ context: ActivityViewContext<FocusAttributes>) -> some View {
        if let paused = context.state.pausedRemaining {
            Text(Self.mmss(paused))
        } else {
            Text(timerInterval: context.attributes.startedAt...context.state.endsAt,
                 countsDown: true)
        }
    }

    private static func mmss(_ t: TimeInterval) -> String {
        let s = max(0, Int(t))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
