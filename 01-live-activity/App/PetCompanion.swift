import ActivityKit
import Foundation
import WidgetKit

/// 让角色待在灵动岛上，并且**尽量让它一直待着**。
@MainActor
final class PetCompanion: ObservableObject {
    @Published private(set) var settled = false
    @Published private(set) var mood = "在你旁边"
    @Published private(set) var trouble: String?

    private var activity: Activity<PetAttributes>?
    private let name: String
    init(name: String = "小家伙") {
        self.name = name
        // 名字也共享出去，否则锁屏小组件只能写死一个（见 FocusShared.petName）
        FocusShared.petName = name
    }

    var enabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    // MARK: - 挂上去

    /// 让它待在灵动岛上。
    ///
    /// 🔴 **这个方法必须能被反复调用而不出事。**
    /// 它同时承担三件事：第一次挂上、app 重开时接回来、被系统结束后重新挂。
    /// 写成"只在按按钮时调一次"的话，用户划掉之后就再也回不来了。
    func settle() async {
        guard enabled else {
            // 🔴 用户在 设置 → 你的 App → 实时活动 里关掉了。
            // **这时候按钮按下去什么都不发生 —— 必须说话**，
            // 否则看起来就是 app 坏了。
            trouble = "实时活动被关掉了：设置 → 这个 App → 实时活动"
            settled = false
            return
        }
        trouble = nil

        // 已经有一个活着的就接回来，别再起一个 —— 否则灵动岛上会出现两只
        if let live = Activity<PetAttributes>.activities.first {
            activity = live
            settled = true
            mood = live.content.state.mood
            watchState(live)
            return
        }

        let state = PetAttributes.ContentState(mood: mood, since: Date())
        do {
            activity = try Activity.request(
                attributes: PetAttributes(name: name),
                // 🔴 **桌宠不要设 `staleDate`。**
                // 它的意思是"过了这个点这些内容就别当真了"，系统会画灰。
                // 倒计时该设（归零后那个数确实作废了），
                // 但桌宠**没有作废这回事** —— 它就是在那儿待着。
                content: .init(state: state, staleDate: nil),
                pushType: nil)
            settled = true
            if let activity { watchState(activity) }
        } catch {
            trouble = "挂不上去：\(error.localizedDescription)"
            settled = false
        }
    }

    /// 🔴 **ActivityKit 是有状态事件的 —— `activityStateUpdates`。**
    ///
    /// 这里原来的注释写着"没有回调、没有通知、没有任何事件"，**那是错的**。
    /// 用户把卡片划掉、系统到点结束它，只要 app 这会儿还在跑，
    /// 这个异步序列就会吐出 `.ended` / `.dismissed`。
    ///
    /// 但它**不能**替代 `recheck()`：app 被挂起或终止的那段时间里，
    /// 没有任何代码在跑，事件自然也接不到。
    /// 所以两个都要：**能听见的时候听事件，听不见的时候回前台自己核对。**
    private func watchState(_ activity: Activity<PetAttributes>) {
        stateWatch?.cancel()
        stateWatch = Task { [weak self] in
            for await state in activity.activityStateUpdates {
                guard let self else { return }
                if state == .ended || state == .dismissed {
                    await MainActor.run {
                        self.activity = nil
                        self.settled = false
                    }
                    return
                }
            }
        }
    }

    private var stateWatch: Task<Void, Never>?

    // MARK: - 换句话

    /// 换一句它现在的状态。**这是它唯一"活着"的证据。**
    func say(_ line: String) async {
        mood = line
        // 🔴 锁屏小组件读的是 App Group 里的值，而且**它不会自己发现值变了** ——
        // 写完必须叫一次 reload，否则锁屏上那句话一直是旧的（同坑 3）。
        FocusShared.petMood = line
        WidgetCenter.shared.reloadTimelines(ofKind: FocusShared.petLockWidgetKind)
        WidgetCenter.shared.reloadTimelines(ofKind: FocusShared.petHomeWidgetKind)
        guard let activity else { return }
        await activity.update(.init(
            state: .init(mood: line, since: activity.content.state.since),
            staleDate: nil))
    }

    // MARK: - 收起来

    func dismiss() async {
        guard let activity else { settled = false; return }
        await activity.end(nil, dismissalPolicy: .immediate)
        self.activity = nil
        settled = false
    }

    // MARK: - 让它尽量一直在

    /// 🔴🔴 **每次回到前台都要查一次它还在不在。**
    ///
    /// 实时活动会因为三件跟你无关的事消失：
    /// 系统到点把它结束了、用户在锁屏上划掉了、手机重启了。
    ///
    /// ⚠️ 这里原来写的是"这三件事都不会通知你的 app" —— **那句话是错的**，
    /// `activityStateUpdates` 会给你 `.ended` / `.dismissed`（见 `watchState`）。
    /// **但前提是那会儿你的进程还在跑。**
    /// app 被挂起、被划掉、手机重启之后，没有任何代码在执行，事件也就接不到；
    /// 等你再打开 app，那些事件早就过去了。
    ///
    /// 所以"常驻"要两条腿：**在场时听事件，回来时核对事实。**
    /// 这个方法是后一条 —— 接到 `scenePhase == .active` 上。
    ///
    /// 注意它和 `settled` 的关系：`settled` 是**我以为**它在，
    /// `Activity.activities` 是**它真的在**。
    /// 两者不一致的时候以后者为准 —— 这是本仓库反复出现的同一条规矩：
    /// **别信自己内存里那个标记，去问事实。**
    func recheck() async {
        let live = Activity<PetAttributes>.activities.first
        if live == nil, settled {
            // 我以为它在，其实已经没了 —— 重新挂
            activity = nil
            settled = false
            await settle()
        } else if let live {
            activity = live
            settled = true
            mood = live.content.state.mood
            watchState(live)
        }
    }
}
