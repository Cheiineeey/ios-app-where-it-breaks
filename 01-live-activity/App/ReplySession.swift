import ActivityKit
import Foundation

// MARK: - 接你自己的后端

/// 🔴 **这个协议就是留给你的接口。**
///
/// 示例里挂的是 `FakeReplyBackend`（逐字吐一段写死的话），
/// 换成你自己的：调你的接口、轮询你的任务、连你的 SSE ——
/// 只要每来一段就调一次 `onChunk`，最后正常返回或者抛错。
///
/// **这个仓库不替你连任何服务。** 示例里出现真实域名的开源项目，
/// 十有八九你照抄之后是跑不通的。
protocol ReplyBackend: Sendable {
    func stream(_ prompt: String,
                onChunk: @escaping @Sendable (String) -> Void) async throws
}

/// 演示用：把一段话一个字一个字吐出来，前面先"想"两秒。
struct FakeReplyBackend: ReplyBackend {
    func stream(_ prompt: String,
                onChunk: @escaping @Sendable (String) -> Void) async throws {
        // 先思考 —— 真实场景里这一段往往更长（模型在想、在调工具）
        try await Task.sleep(nanoseconds: 2_000_000_000)
        let reply = "收到了。我在这儿。你先把手边那件事做完，做完了跟我说。"
        for ch in reply {
            try await Task.sleep(nanoseconds: 90_000_000)
            onChunk(String(ch))
        }
    }
}

// MARK: - 一次「等回复」的全过程

@MainActor
final class ReplySession: ObservableObject {
    @Published private(set) var phase: ReplyAttributes.ContentState.Phase?
    @Published private(set) var text = ""
    @Published private(set) var note: String?

    private var activity: Activity<ReplyAttributes>?
    private var work: Task<Void, Never>?
    private var watchdog: Task<Void, Never>?
    private var lastPushAt = Date.distantPast

    /// 🔴🔴🔴 **轮次号。这一个 Int 挡住的是一整类跨轮污染。**
    ///
    /// 原来没有它，于是有这么一条真实可复现的路：
    /// 看门狗超时 → `finish(.failed)` → `running` 变 false →
    /// **用户立刻又发了一句**（新一轮、新的 activity）→
    /// 而上一轮那个后端请求**根本没被取消**，几秒后姗姗来迟地返回 →
    /// 它调 `finish(.done)`，读到的却是**新一轮的 activity**：
    /// 把新一轮的状态改成"说完"、把新一轮的实时活动 `end()` 掉、
    /// 再把 `activity` 置空。
    ///
    /// 现象是"我明明刚发出去，灵动岛自己就没了"。
    /// 而这不是偶发闪一下，是**超时 + 重发 + 旧请求晚到**就能稳定触发。
    ///
    /// 所以：**每一轮进来先领一个号**，之后每一个会写状态的地方都先验号。
    /// 号对不上 = 你是上一辈子的事了，什么都别碰。
    private var generation = 0

    private let backend: ReplyBackend
    init(backend: ReplyBackend = FakeReplyBackend()) { self.backend = backend }

    var running: Bool { phase == .thinking || phase == .speaking }

    // MARK: 发

    func send(_ prompt: String, from who: String = "Matt") {
        guard !running, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        text = ""; note = nil; phase = .thinking

        let state = ReplyAttributes.ContentState(
            phase: .thinking, preview: "", updatedAt: Date(), note: nil)
        activity = try? Activity.request(
            attributes: ReplyAttributes(title: who, startedAt: Date()),
            // `staleDate` = "过了这个点，卡上这些字就别当真了"：
            // 到点后状态变成 `.stale`（**是状态，不是保证画成灰**）。
            // 它**不会**替你结束这个 activity —— 别拿它当超时用。
            content: .init(state: state, staleDate: Date().addingTimeInterval(120)),
            pushType: nil)

        generation += 1
        let gen = generation
        armWatchdog(gen)
        work = Task { [weak self] in await self?.run(prompt, gen) }
    }

    /// 🔴🔴 **把回调转成 `AsyncThrowingStream`，不要在回调里起裸 `Task`。**
    ///
    /// 原来是这么写的：
    /// ```swift
    /// try await backend.stream(prompt) { chunk in
    ///     Task { @MainActor in self?.absorb(chunk) }   // ← 非结构化任务
    /// }
    /// await finish(.done)
    /// ```
    /// 每来一个字就扔出一个**不受管的任务**，而 `stream` 返回时
    /// 这些任务**并不保证已经执行完**。于是 `finish(.done)` 可能先跑，
    /// 后排队的 `absorb` 撞上 `guard running` 直接丢字 —— **最后几个字消失**。
    ///
    /// 「主线程一般是按顺序的」在这里靠不住：`onChunk` 是给**任意后端**调的，
    /// 它可能在任何线程、任何执行器上触发。
    ///
    /// 改成把回调喂进一个流，然后 `for try await` 顺序消费：
    /// 收字是串行的，`finish` 一定排在所有字后面。
    private func run(_ prompt: String, _ gen: Int) async {
        let stream = AsyncThrowingStream<String, Error> { cont in
            Task {
                do {
                    try await backend.stream(prompt) { cont.yield($0) }
                    cont.finish()
                } catch {
                    cont.finish(throwing: error)
                }
            }
        }
        do {
            for try await chunk in stream {
                guard gen == generation else { return }   // 上一辈子的字，丢掉
                absorb(chunk)
            }
            await finish(.done, gen)
        } catch {
            guard gen == generation else { return }
            note = error.localizedDescription
            await finish(.failed, gen)
        }
    }

    // MARK: 收字

    private func absorb(_ chunk: String) {
        guard running else { return }     // 已经收尾了，别再往回写
        let wasThinking = (phase == .thinking)
        text += chunk
        if wasThinking { phase = .speaking }
        armWatchdog(generation)           // 有动静就把看门狗往后推
        push(force: wasThinking)          // 🔴 状态变了要立刻推，见下
    }

    /// 🔴🔴 **节流，但状态变化不能被节流吃掉。**
    ///
    /// 每来一个字就 `update()` 一次是不行的 —— ActivityKit 会限流，
    /// 而且灵动岛上那几个字根本看不出区别，纯属白烧。
    ///
    /// 但如果无脑按时间节流，**"在想"变成"在说"那一下也会被压住**，
    /// 于是屏幕上要等到下一个窗口才更新。那正是最该立刻反应的一下 ——
    /// 用户在等的就是"他到底开口了没有"。
    ///
    /// **规矩：节流只节流"内容又多了一点"，不节流"状态换了"。**
    private func push(force: Bool = false) {
        let now = Date()
        guard force || now.timeIntervalSince(lastPushAt) > 0.6 else { return }
        lastPushAt = now
        guard let activity, let phase else { return }
        let state = ReplyAttributes.ContentState(
            phase: phase,
            preview: ReplyAttributes.ContentState.trim(text),
            updatedAt: now, note: note)
        // 同 FocusSession.enqueue：连续两次 push 也会赛跑，排成一条链
        enqueue { await activity.update(.init(state: state, staleDate: now.addingTimeInterval(120))) }
    }

    // MARK: 收尾

    /// 更新排队，理由见 `FocusSession.enqueue`。
    private func enqueue(_ op: @escaping @Sendable () async -> Void) {
        let prev = updateChain
        updateChain = Task { await prev?.value; await op() }
    }

    private var updateChain: Task<Void, Never>?

    private func finish(_ end: ReplyAttributes.ContentState.Phase, _ gen: Int) async {
        // 🔴 号对不上就什么都别做 —— 见 `generation` 那段注释。
        // 少了这一行，一个迟到的旧请求会把**新一轮**的实时活动结束掉。
        guard gen == generation else { return }
        watchdog?.cancel(); watchdog = nil
        phase = end
        guard let activity else { return }
        let state = ReplyAttributes.ContentState(
            phase: end,
            preview: ReplyAttributes.ContentState.trim(text),
            updatedAt: Date(), note: note)
        // 说完了留一会儿再消失 —— 直接消失像崩了，留一下像"完成了"。
        // 🔴 收尾要排在前面那些 update **后面** —— 否则可能先 end 再收到一条
        // 迟到的 update，卡片会在消失前闪一下旧内容。
        await updateChain?.value
        await activity.end(.init(state: state, staleDate: nil),
                           dismissalPolicy: .after(Date().addingTimeInterval(8)))
        self.activity = nil
    }

    /// 🔴🔴🔴 **超时保底 —— 这一条是拿真事故换来的。**
    ///
    /// 真事：服务端进程在生成到一半时被重启，那一轮的任务状态**永远停在
    /// "运行中"**，没有任何人去收尾。客户端一直信它，于是界面上那个
    /// 「正在回复…」亮了十二分钟，用户后面说的每句话都被排队等一个
    /// **永远不会到来的结束**。
    ///
    /// 服务端一条错误日志都没有 —— 因为进程是被杀的，它没机会写。
    ///
    /// **教训：不要假设"结束"一定会来。** 网络会断、进程会死、
    /// 对面可能根本没打算回你。
    /// 只要你的界面有一个"进行中"的状态，就必须有人负责在没人说话的时候
    /// 把它敲醒。
    ///
    /// 这里的做法：**只要还有字在往外吐，看门狗就不断往后推**；
    /// 一旦超过这么久一点动静都没有，自己判失败、自己收尾。
    private func armWatchdog(_ gen: Int) {
        watchdog?.cancel()
        watchdog = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 25_000_000_000)   // 25 秒没动静
            guard !Task.isCancelled, let self else { return }
            await self.timedOut(gen)
        }
    }

    /// 超时收尾。
    ///
    /// 🔴 **判超时的时候必须把那一路请求也掐掉。**
    /// 原来这里只改自己的状态就完事，后端那个任务还在跑 ——
    /// 它迟早会回来，然后对着**下一轮**的 activity 收尾（见 `generation`）。
    /// 「我放弃等它了」和「让它停下」是两件事，只做前一件就是留了个雷。
    private func timedOut(_ gen: Int) async {
        guard gen == generation, running else { return }
        work?.cancel()
        work = nil
        note = "等太久了，没有收到回应"
        await finish(.failed, gen)
    }

    // MARK: 冷启动接回

    /// app 被划掉再打开时，灵动岛上可能还挂着一个。
    /// **这一轮的数据源（那个网络请求）已经随进程没了**，接不回来 ——
    /// 所以这里不是"续上"，是**老实收摊**。
    ///
    /// 🔴 别只把本地状态清掉就完事：不 `end()` 的话，那张卡会一直挂在
    /// 锁屏上显示"正在回复"，而根本没有人在回。
    func reattach() async {
        guard activity == nil, let live = Activity<ReplyAttributes>.activities.first
        else { return }
        await live.end(.init(state: .init(phase: .failed, preview: live.content.state.preview,
                                          updatedAt: Date(), note: "app 重启了，这一轮断了"),
                             staleDate: nil),
                       dismissalPolicy: .immediate)
    }
}
