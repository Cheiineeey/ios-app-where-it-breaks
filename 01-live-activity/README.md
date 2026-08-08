# FocusTimer — 小组件 + 灵动岛的最小可用示例

一个专注计时器：开始 / 暂停 / 结束，灵动岛上跑倒计时，桌面小组件显示今天累计的分钟数。

代码不到 400 行，**能装到真机上跑**。写它是为了回答两个问题：
「小组件怎么做」和「灵动岛怎么做」。

## 这个仓库跟别的教程有什么不一样

**它记的是墙，不是路。**

[STEPS.md](STEPS.md) 前半是六步照做的流程，后半是**十一个坑** ——
每一个都写清楚三件事：现象长什么样、报错说了什么、真正的原因是什么。
因为这类活儿真正花时间的从来不是"怎么写"，是**卡住的时候完全不知道卡在哪**。

它们大多是**静默失败**：编译过、签名过、装机过，然后什么都没发生，
或者报一个跟真实原因毫无关系的错。举几个这里面最贵的：

- 灵动岛卡住不动、数字冻在 `0:00`、上面盖一个转圈 —— **唯一的症状就是那个转圈**，
  日志里一个字都没有。真相是 widget extension 崩了（坑 9）
- 小组件永远显示 0，不报任何错 —— App Group ID 三处填得不一致（坑 3）
- 一堆"你的描述文件没有 App Groups 权限" —— 真相是**这个名字被别人注册走了**（坑 11）
- 编译签名全过，**装机时才被拒** —— widget 的 Info.plist 缺一层嵌套字典（坑 8）

## 跑起来

需要一台 Mac + Xcode，和一台 iPhone。
**免费 Apple ID 就够**——灵动岛和小组件本身不要钱，付费才需要的是"用推送更新灵动岛"，
这个示例不涉及。

⚠️ **先改标识符，照抄跑不起来。** 仓库里所有 ID 都写成 `com.yourname.focustimer`，
这是**故意的**：App Group ID 全球唯一、先到先得，示例不可能给你一个能直接用的值。
把 `yourname` 换成你自己的，**一共三处**：

| 改哪儿 | 在哪 |
|---|---|
| `appGroup` 常量 | `Shared/FocusAttributes.swift` |
| app target 的 App Groups | Signing & Capabilities |
| widget target 的 App Groups | Signing & Capabilities |

三处填得不一致**不会报错**，只会让桌面小组件永远显示 0。

然后照 [STEPS.md](STEPS.md) 走一遍。

## 文件

```
Shared/FocusAttributes.swift    两个 target 共用的数据结构（必须两个都勾）
App/FocusSession.swift          灵动岛的完整生命周期：起、暂停、继续、结束、接回
App/ContentView.swift           界面
Widget/FocusLiveActivity.swift  锁屏卡片 + 灵动岛四种形态
Widget/FocusTodayWidget.swift   桌面小组件
```

最值得先看的是 `FocusLiveActivity.swift` 里的 `countdown()`：
**灵动岛里跑不了计时器** —— 你的代码不在那儿运行，系统只是拿着你给的数据画一张图。
想让秒数自己跳，只能把"截止时刻"交出去。这一条决定了整个数据结构怎么设计。

## 状态

- 代码、真机、灵动岛四种形态、桌面小组件：**都跑通了**
- STEPS.md 里 Xcode 图形界面那六步：**没有人从零照着点过一遍**
  （工程文件是手写的 `project.pbxproj`，我是从命令行构建绕过去的）。
  如果你照着做卡住了，那就是这份文档该补的地方 —— 欢迎提 issue 告诉我卡在第几步。
