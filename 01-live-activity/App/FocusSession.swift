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
            // `staleDate` 是"过了这个点，这张卡上的数就不可信了"。
            // 系统会把它画成灰的。给它一点余量，别正好等于结束时刻。
            activity = try Activity.request(
                attributes: attrs,
                content: .init(state: state, staleDate: state.endsAt.addingTimeInterval(60)),
                pushType: nil)   // nil = 只在本地更新。**要用推送更新才需要付费账号。**
            running = true
            paused = false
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
        Task {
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
        Task {
            await activity.update(.init(
                state: .init(endsAt: newEnd, pausedRemaining: nil),
                staleDate: newEnd.addingTimeInterval(60)))
        }
    }

    // MARK: - 结束

    func finish() {
        guard let activity, running else { return }
        running = false
        paused = false

        // 记一笔今天的账，然后**让 widget 重新画**。
        // 🔴 不叫 `reloadTimelines` 的话，桌面上那个数会一直是旧的 ——
        // widget 不会自己发现 App Group 里的值变了。
        FocusShared.addMinutes(plannedMinutes)
        todayMinutes = FocusShared.todayMinutes
        WidgetCenter.shared.reloadTimelines(ofKind: FocusShared.todayWidgetKind)

        Task {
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
        checkExpiry()
    }

    /// 时间到了就自己收尾。回前台的时候叫一次就够。
    func checkExpiry() {
        guard let activity, running, !paused else { return }
        if activity.content.state.endsAt <= Date() { finish() }
    }
}
