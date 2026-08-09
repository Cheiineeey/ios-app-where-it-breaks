import ActivityKit
import Foundation

/// 第二个场景：**等一个回复**。
///
/// 你发出去一句话，然后想知道对面到底在不在动 ——
/// 在想？开始说了？说完了？还是根本没收到？
///
/// ## 它跟倒计时那个的根本区别
///
/// 倒计时那个（`FocusAttributes`）只存一个 `endsAt`，**之后就不用管了** ——
/// 秒数是系统自己在画。
///
/// 这个不行。**"在想"变成"在说"这件事，系统不可能自己知道。**
/// 每一次变化都得你亲自 `activity.update()` 推过去。
///
/// 🔴 于是多出来一整类问题：**app 不在跑的时候，谁来推？**
/// 答案是没有人。所以这个场景成立的前提是
/// **你人就在手机上**（app 在前台，或者刚切走还没被系统回收）。
/// 想让 app 被划掉之后还能更新，只有 ActivityKit 推送一条路，那要付费账号。
///
/// 好在"等 AI 回话"这个场景天然满足前提 —— 你就在等着呢。
struct ReplyAttributes: ActivityAttributes {
    /// 谁在回你。开始之后不会变。
    let title: String
    let startedAt: Date

    struct ContentState: Codable, Hashable {
        /// 🔴 **状态要显式，别用"字符串空不空"去猜。**
        ///
        /// 最容易写成：`preview.isEmpty ? "在想" : "在说"`。
        /// 然后你会发现两件事对不上 ——
        /// 很多模型第一波吐的是**思考过程**，正文还一个字都没有；
        /// 界面上于是显示"在想"，而后台其实早就开始了。
        /// 反过来也一样：正文出完了、收尾还没到，字是满的但其实已经结束。
        ///
        /// **界面该说什么，取决于一个明确的状态，不取决于某个字段是不是空的。**
        enum Phase: String, Codable, Hashable {
            case thinking   // 请求发出去了，一个字都还没回来
            case speaking   // 正文开始吐了
            case done       // 说完了
            case failed     // 断了 / 超时 / 服务端报错
        }

        let phase: Phase

        /// 已经吐出来的正文（**存之前就要截断**，见下）。
        ///
        /// 🔴 **别把整段回复塞进来。** `ContentState` 每次 update 都会被
        /// 完整编码一遍送给系统，而灵动岛上根本放不下几个字 ——
        /// 紧凑态只有四五个字符的宽度。
        /// 传一整篇文章过去，唯一的效果是让每次更新都更贵。
        let preview: String

        /// 最后一次真的有变化的时刻。**超时保底要用它。**
        let updatedAt: Date

        /// 出错时给人看的原话（"连接超时"比"失败了"有用得多）。
        let note: String?
    }
}

extension ReplyAttributes.ContentState {
    /// 灵动岛紧凑态就那么点地方 —— 存进去之前先截。
    static func trim(_ s: String, _ n: Int = 60) -> String {
        let one = s.replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return one.count <= n ? one : String(one.prefix(n))
    }
}
