import ActivityKit
import Foundation
import WidgetKit

/// 开始 / 更新 / 结束一次专注。**灵动岛的全部生命周期都在这个文件里。**
@MainActor
final class FocusSession: ObservableObject {
    @Published private(set) var running = false
    @Published private(set) var paused = false
    @Published private(set) var todayMinutes = FocusShared.todayMinutes

    private var activity: Activity<FocusAttributes>?
    private var plannedMinutes = 25

    /// 系统允不允许我起 Live Activity。
    /// **用户可以在 设置 → 你的 App → 实时活动 里关掉它** —— 关了就是 false，
    /// 这时候按钮该给个说法，而不是默默什么都不发生。
    var enabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    // MARK: - 开始

    func start(minutes: Int) {
        guard !running, enabled else { return }
        plannedMinutes = minutes
        let now = Date()
        let attrs = FocusAttributes(title: "专注", startedAt: now)
        let state = FocusAttributes.ContentState(
            endsAt: now.addingTimeInterval(TimeInterval(minutes * 60)),
            pausedRemaining: nil)

        do {
            // 🔴 **`staleDate` 就设在截止时刻，别给余量。**
            //
            // 它的意思是"过了这个点，卡上这些数就别当真了" ——
            // 到点之后 ActivityKit 把这个活动的状态标成 `.stale`。
            // ⚠️ **别把它当成"系统一定会把卡片画灰"的视觉承诺**：
            // 苹果保证的是状态，具体怎么呈现随系统版本和显示位置变。
            // 而倒计时归零之后那个 `0:00` **恰恰就是不该再被当真的东西** ——
            // 它既可能是"刚刚结束"，也可能是"两小时前就结束了，只是没人来收"。
            // 画灰是这两种情况唯一诚实的表达。
            //
            // 原来这里给了 60 秒余量，等于让一个已经作废的数字再"新鲜"一分钟。
            activity = try Activity.request(
                attributes: attrs,
                content: .init(state: state, staleDate: state.endsAt),
                pushType: nil)   // nil = 只在本地更新。**要用推送更新才需要付费账号。**
            running = true
            paused = false
            scheduleExpiry(at: state.endsAt)
        } catch {
            // 起不来的常见原因：Info.plist 少了 NSSupportsLiveActivities、
            // 用户在设置里关了、或者同时活着的 Activity 太多。
            print("[focus] 起不来: \(error.localizedDescription)")
        }
    }

    // MARK: - 暂停 / 继续

    func pause() {
        guard let activity, running, !paused else { return }
        let remaining = max(0, activity.content.state.endsAt.timeIntervalSinceNow)
        paused = true
        expiryTask?.cancel()      // 暂停了就没有"到点"这回事
        enqueue {
            await activity.update(.init(
                state: .init(endsAt: activity.content.state.endsAt,
                             pausedRemaining: remaining),
                staleDate: nil))
        }
    }

    func resume() {
        guard let activity, running, paused,
              let remaining = activity.content.state.pausedRemaining else { return }
        paused = false
        let newEnd = Date().addingTimeInterval(remaining)
        scheduleExpiry(at: newEnd)      // 🔴 截止时刻变了，定时也要跟着改
        enqueue {
            await activity.update(.init(
                state: .init(endsAt: newEnd, pausedRemaining: nil),
                staleDate: newEnd))      // 跟 start 一个口径，不给余量
        }
    }

    // MARK: - 结束

    func finish() {
        guard let activity, running else { return }
        running = false
        paused = false
        expiryTask?.cancel()

        // 记一笔今天的账，然后**让 widget 重新画**。
        // 🔴 不叫 `reloadTimelines` 的话，桌面上那个数会一直是旧的 ——
        // widget 不会自己发现 App Group 里的值变了。
        FocusShared.addMinutes(plannedMinutes)
        todayMinutes = FocusShared.todayMinutes
        WidgetCenter.shared.reloadTimelines(ofKind: FocusShared.todayWidgetKind)

        enqueue {
            // `.immediate` 立刻消失；`.after(date)` 会在锁屏上多留一会儿；
            // `.default` 是系统自己定（大约四小时）。
            // 留一会儿更像"完成了"，直接消失像"崩了"。
            await activity.end(nil, dismissalPolicy: .after(Date().addingTimeInterval(10)))
        }
        self.activity = nil
    }

    /// app 重开时把还活着的那个接回来。
    /// **不接的话**：灵动岛上还挂着一个，app 里却以为什么都没发生，
    /// 于是按"开始"又起一个，屏幕上出现两个。
    func reattach() {
        guard activity == nil else { return }
        guard let live = Activity<FocusAttributes>.activities.first else { return }

        // 🔴 **计划时长要从 activity 上算回来，不能靠内存里那个变量。**
        // app 被划掉过一次，`plannedMinutes` 就退回默认值 25 了 ——
        // 于是一次 1 分钟的专注会被记成 25 分钟。**没有任何报错。**
        let span = live.content.state.endsAt.timeIntervalSince(live.attributes.startedAt)
        plannedMinutes = max(1, Int((span / 60).rounded()))

        activity = live
        running = true
        paused = live.content.state.pausedRemaining != nil

        // 🔴 **倒计时归零没有任何人会来收尾。**
        // Live Activity 里没有我们的代码在跑（画秒数的是系统），
        // app 在后台也不会被叫醒 —— 时间到了那张卡就一直挂在锁屏上，
        // 数字停在 0:00，看起来像"卡住了"。
        // 所以回到前台的第一件事：**过期的先结掉。**
        // 接回来的这一轮同样需要有人盯着到点（原来漏了，只在 start 里挂）
        scheduleExpiry(at: live.content.state.endsAt)
        checkExpiry()
    }

    /// 时间到了就自己收尾。回前台的时候叫一次。
    func checkExpiry() {
        guard let activity, running, !paused else { return }
        if activity.content.state.endsAt <= Date() { finish() }
    }


    /// 🔴🔴 **发给 ActivityKit 的更新必须串行，不能各起各的 `Task`。**
    ///
    /// 原来暂停和继续各自 `Task { await activity.update(...) }`。
    /// 两个任务之间**没有任何顺序保证** —— 快速点「暂停」再点「继续」时，
    /// 完全可能是"继续"那条先到、"暂停"那条后到：
    /// 内部状态是运行中，而灵动岛上定格在暂停。
    /// 同样的赛跑也会发生在一个没送达的 update 和 `end()` 之间。
    ///
    /// 这里把所有更新排成一条链：新的那个先 `await` 上一个的结果再发。
    /// 顺序就是调用顺序，跟它们各自跑多久无关。
    private func enqueue(_ op: @escaping @Sendable () async -> Void) {
        let prev = updateChain
        updateChain = Task { await prev?.value; await op() }
    }

    private var updateChain: Task<Void, Never>?
    /// 🔴🔴 **系统帮你画秒数，但它不帮你收尾。**
    ///
    /// ActivityKit **没有**"到点了叫我一下"的回调。倒计时归零那一刻，
    /// 没有任何人会被叫醒 —— 那张卡就一直挂在锁屏上停在 `0:00`，
    /// 直到有人（只能是你的 app）去 `end()` 它。
    ///
    /// 真机上的样子：计时结束，屏幕锁着，灵动岛上那个 `0:00` 一直在那儿，
    /// **必须打开 app 才会消失**。
    ///
    /// 这是"时间类"灵动岛省心背后的代价，能做的只有三层，**一层比一层弱**：
    ///
    /// 1. **app 还活着** → 这个定时任务准点收尾（前台一定行，
    ///    切到后台之后 iOS 给一小段执行时间，之后会把它挂起）
    /// 2. **app 被挂起过** → 回前台时 `checkExpiry()` 补收
    /// 3. **app 被划掉了** → 谁都救不了它，只能靠 `staleDate` 让系统画灰，
    ///    然后等下次打开 app 时 `reattach()` 收摊
    ///
    /// 想要"关了 app 也准点消失"，只有 ActivityKit 推送一条路 —— 那要付费账号。
    /// **这个限制没法用更聪明的代码绕过去，只能承认它。**
    private func scheduleExpiry(at date: Date) {
        expiryTask?.cancel()
        let wait = date.timeIntervalSinceNow
        guard wait > 0 else { return }
        expiryTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await self?.checkExpiry()
        }
    }

    private var expiryTask: Task<Void, Never>?
}
