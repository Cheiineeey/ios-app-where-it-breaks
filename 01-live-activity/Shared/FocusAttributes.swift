import ActivityKit
import Foundation

/// 一次专注的"身份证"。
///
/// 🔴 **这个文件必须同时属于两个 target**（app 和 widget extension）。
/// 在 Xcode 右边的 File Inspector → Target Membership 里，两个都要勾上。
///
/// 漏勾是新手最常撞的第一堵墙，而且报错完全不指向真相：
/// 你会在 widget 那边看到「Cannot find type 'FocusAttributes' in scope」，
/// 于是以为是 import 少了、是拼错了 —— 其实是**这个文件对 widget 不存在**。
struct FocusAttributes: ActivityAttributes {
    /// 开始之后就不会再变的东西。放在这儿。
    let title: String
    let startedAt: Date

    /// 会变的东西放这儿。**每次 update 传的就是它。**
    ///
    /// 命名是 `ContentState`，一个字都不能改 —— `ActivityAttributes`
    /// 协议按这个名字找它（`associatedtype ContentState`）。
    struct ContentState: Codable, Hashable {
        /// 什么时候结束。**存"结束时刻"，不要存"还剩几秒"。**
        ///
        /// 🔴 这是灵动岛最重要的一条：**你不能在里面跑计时器。**
        /// Live Activity 不是一个活着的进程，你的代码不在那儿运行 ——
        /// 系统只是拿着你给的数据画一张图。想让秒数自己跳，
        /// 只能把"截止时刻"交给系统，让 `Text(timerInterval:)` 去画。
        /// 存"还剩 300 秒"的话，那个 300 会一直是 300，直到你手动 update。
        let endsAt: Date
        /// 暂停的时候把剩余时间冻住（暂停了就没有"截止时刻"这回事了）
        let pausedRemaining: TimeInterval?
    }
}

/// 两个 target 共用的一点点常量。
enum FocusShared {
    /// 🔴🔴 **这一行你必须改，照抄跑不起来。**
    ///
    /// App Group ID 是**全球唯一**的，跟域名一样先到先得 ——
    /// 所以示例仓库里不可能给你一个能直接用的值。把 `yourname` 换成你自己的
    /// （随便什么，只要没被占过），然后**三个地方要一起改**：
    /// 这一行、app target 和 widget target 的 Signing & Capabilities。
    ///
    /// 别用 `com.example.*`：**已经被别人注册走了**，而且报错完全不说实话
    /// （见 STEPS.md 坑 11）。
    ///
    /// 🔴 三处填得不一致**不会报错**，只会让 widget 永远读到空数据 ——
    /// 桌面上那个数字一直是 0，你会以为是代码写错了。
    static let appGroup = "group.com.yourname.focustimer"

    /// widget 的 kind。`WidgetCenter.reloadTimelines(ofKind:)` 要用它，
    /// 必须跟 `StaticConfiguration(kind:)` 里写的一致。
    static let todayWidgetKind = "FocusTodayWidget"

    /// 今天累计专注了多少分钟，存在 App Group 里给 widget 读。
    static var store: UserDefaults? { UserDefaults(suiteName: appGroup) }

    static func todayKey(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return "focus." + f.string(from: date)
    }

    static var todayMinutes: Int {
        store?.integer(forKey: todayKey()) ?? 0
    }

    /// 锁屏小组件的 kind。`reloadTimelines(ofKind:)` 要用它，
    /// 必须跟 `StaticConfiguration(kind:)` 里写的一致。
    static let petLockWidgetKind = "PetLockWidget"
    /// 桌面那块桌宠小组件的 kind
    static let petHomeWidgetKind = "PetHomeWidget"

    /// 桌宠现在那句话。**app 和 widget 通过 App Group 共用这一个值。**
    static var petMood: String {
        get { store?.string(forKey: "pet.mood") ?? "在你旁边" }
        set { store?.set(newValue, forKey: "pet.mood") }
    }

    /// 🔴 **名字也要走这儿，别在小组件里写死。**
    ///
    /// 实时活动能从 `attributes.name` 拿到名字，可**小组件读不到那个** ——
    /// 它们是两套东西。于是很容易在锁屏小组件里直接写一个字符串，
    /// 结果就是：改了 app 里的名字，锁屏上还是老的，
    /// **而且不报错**（同一个东西存了两份，必然分岔 —— 本仓库第三次撞这条）。
    static var petName: String {
        get { store?.string(forKey: "pet.name") ?? "小家伙" }
        set { store?.set(newValue, forKey: "pet.name") }
    }

    static func addMinutes(_ n: Int) {
        guard let store else { return }
        store.set(todayMinutes + n, forKey: todayKey())
    }
}
