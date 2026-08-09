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
    init(name: String = "小家伙") { self.name = name }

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
        } catch {
            trouble = "挂不上去：\(error.localizedDescription)"
            settled = false
        }
    }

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
    /// **这三件事都不会通知你的 app。**
    ///
    /// 所以"常驻"不是挂一次就完了，是**每次有机会就确认一遍**。
    /// 这个方法就是那个机会 —— 接到 `scenePhase == .active` 上。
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
        }
    }
}
