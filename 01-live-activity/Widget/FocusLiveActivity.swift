import ActivityKit
import SwiftUI
import WidgetKit

/// 锁屏卡片 + 灵动岛。**同一个 `ActivityConfiguration` 里配四种形态。**
struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusAttributes.self) { context in
            // ── 锁屏 / 通知中心那张卡 ──
            HStack(spacing: 14) {
                icon(28)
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
                    icon(22)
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
                icon(18)
            } compactTrailing: {
                // 🔴 **紧凑态的宽度是有硬上限的**（大约四五个字符）。
                // 塞不下的话系统会直接把它砍掉或者不显示 ——
                // 所以这儿只放 `mm:ss`，不放标题、不放进度条。
                // 🔴 **别在紧凑态里写 `.frame(maxWidth:)`。**
                //
                // 加了之后系统给的那块地方会被你自己撑成固定宽度，
                // 而 `Text` 在里面**默认居中** —— 于是数字右边空出一截，
                // 看起来像"没贴着边"，怎么调 padding 都不对。
                //
                // 系统本来就会把 compactTrailing 贴着胶囊右侧排，
                // **什么都不写才是对的**。
                countdown(context)
                    .monospacedDigit()
            } minimal: {
                icon(18)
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

    // MARK: - 换成你自己的图

    /// 灵动岛和锁屏卡上那个图标。**四个形态共用这一个**。
    ///
    /// ## 想放自己的角色？
    ///
    /// 往 **widget target** 的 Assets 里丢一张叫 `IslandIcon` 的图就行，
    /// 代码一个字都不用改 —— 放了就用你的，没放就退回系统的 `timer` 图标。
    ///
    /// ### 🔴 坑一：图要放进 **widget** 的 bundle，不是 app 的
    ///
    /// `UIImage(named:)` 在 widget extension 里找的是**extension 自己的 bundle**。
    /// 你把图拖进 Xcode 时如果只勾了 app target，widget 完全看不见它 ——
    /// **不报错、不警告、不崩**，就是不显示。
    /// （拖文件进来时右边 File Inspector 的 Target Membership 要勾 widget 那个。）
    ///
    /// 这里之所以写成 `UIImage(named:)` + `if let` 而不是直接 `Image("IslandIcon")`：
    /// 后者找不到图的时候会画一个空白占位，你根本不知道是没找到还是画错了。
    /// **判一次空，就能把"没找到"变成一个看得见的行为**（退回系统图标）。
    ///
    /// ### 🔴 坑二：像素画会被系统抹平
    ///
    /// 默认的图像插值会把像素画糊成一团 —— 锯齿边全没了，变成模糊的一坨。
    /// `.interpolation(.none).antialiased(false)` 这两个是像素风的命根子。
    /// （画风不是像素的话，这两行去掉更好看。）
    ///
    /// ### 想让它动起来？
    ///
    /// 短答案：**在 Live Activity 里你没法自己播动画** ——
    /// `TimelineView`、`repeatForever`、`Timer` 一个都不会跑，
    /// 你的代码根本不在那个进程里。
    ///
    /// 长答案在 06-animated-character：系统会持续刷新**计时文本**，
    /// 所以把彩色帧做成 OpenType SVG 字形，再叠多层计时文本，
    /// 已经在真机做到灵动岛 4 fps / 桌面 8 fps。
    @ViewBuilder
    private func icon(_ size: CGFloat) -> some View {
        if let img = UIImage(named: "IslandIcon") {
            Image(uiImage: img)
                .resizable()
                .interpolation(.none)      // 像素画别被抹平
                .antialiased(false)
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Image(systemName: "timer")
                .font(.system(size: size * 0.85))
                .foregroundStyle(.tint)
        }
    }

    private static func mmss(_ t: TimeInterval) -> String {
        let s = max(0, Int(t))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
