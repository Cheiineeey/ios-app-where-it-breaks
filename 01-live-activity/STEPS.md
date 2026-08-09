# 从零做一个小组件 + 灵动岛

（文章初稿。Xcode 26.6 / iOS 26。**带 ⌨️ 的是要在 Xcode 里点鼠标的，
带 📄 的是把这个仓库里的文件放进去。**）

---

## 前置条件

- 一台 Mac + Xcode
- 一台 iPhone（灵动岛要 Pro 机型才看得见那个胶囊；**普通机型也能跑**，
  只是只有锁屏卡片没有胶囊）
- **一个 Apple ID。** 灵动岛和小组件本身不需要付费账号 ——
  要付费的是"用推送去更新灵动岛"，这篇不涉及。
  （免费签名的代价：描述文件 7 天过期，到期要重新装一次。）

> 🔴 **作者注：我们自己用的是付费账号，免费能走到哪一步没有实测过。**
>
> 具体的变数是第三步那个 **App Groups** —— 它在 Personal Team 上能不能签下来，
> **苹果官方自己两页对不上**（查证过程见
> [00](../00-getting-started/README.md#-顺带一条重要的苹果那张能力清单不能拿来预测免费签名)）。
>
> **想零成本先试：走模拟器**，不用改任何标识符，也不签名（这条验过）。
> 真机 + 免费账号被挡了，请开 issue —— 这一行就能从"没验过"变成事实。

---

## 一、建工程

⌨️ Xcode → File → New → Project → iOS → App
- Product Name: `FocusTimer`
- Interface: **SwiftUI**
- Language: **Swift**
- 存到哪儿都行

⌨️ 选中最上面那个蓝色的工程图标 → TARGETS 里选 `FocusTimer`
→ **Signing & Capabilities** → Team 选你自己的 Apple ID

---

## 二、加 Widget Extension

⌨️ File → New → **Target** → iOS → **Widget Extension**
- Product Name: `FocusWidget`
- **「Include Live Activity」要勾上**（就是这一个勾决定了它能不能上灵动岛）
- 「Include Configuration Intent」**不用勾**
- 建完 Xcode 会问 “Activate scheme?” → **Cancel**
  （激活了之后运行的是 widget 而不是 app，会让人一头雾水）

> 🔴 这一步 Xcode 会自动生成几个模板文件，里面有一个带 `@main` 的
> `FocusWidgetBundle.swift`。**下面我们要用自己的替换掉它** ——
> 不替换的话会有两个 `@main`，编译报
> 「'main' attribute can only apply to one type」，
> 而且它指的那一行是你新加的，很容易以为是自己写错了。

---

## 三、开 App Group（两个 target 都要）

⌨️ TARGETS → `FocusTimer` → Signing & Capabilities → 左上角 **+ Capability**
→ 搜 **App Groups** → 双击 → 点 **+** 加一个：

```
group.com.yourname.focustimer
```

⌨️ **`yourname` 换成你自己的**，随便什么都行，只要没被人占过。

> 🔴 **别照抄 `com.example.*`** —— App Group ID 是**全球唯一**的，
> 而这个写法是所有教程的默认值，早就被人注册走了。见坑 11：
> 它的报错完全不提"这名字被占了"，只说你的描述文件没有 App Groups 权限，
> 你会一路去查账号和证书。

⌨️ **同样的事在 `FocusWidgetExtension` 上再做一遍**，ID 一个字符都不能差。

> 🔴 ID 填错不会报错，只会让小组件永远显示 0。
> 这类"静默失败"是这一整篇里最贵的东西。
> 改 ID 的时候记得改 `FocusAttributes.swift` 里的 `appGroup` 常量 ——
> **一共三处**（这一行、app target、widget target），少一处就是显示 0。

---

## 四、开灵动岛的开关

⌨️ TARGETS → `FocusTimer` → **Info** 标签页 → 鼠标悬停任意一行点 **+**
- Key: `Supports Live Activities`（原始键名 `NSSupportsLiveActivities`）
- Type: Boolean → 值 **YES**

> 漏了这一条，`Activity.request` 会抛错，而错误信息不会告诉你缺的是这个。

---

## 五、把文件放进去

📄 从这个仓库拷过去，**注意 Target Membership**（右边 File Inspector 那一栏）：

> 🔴 **整张表都要拷，一个都不能少。**
> `FocusTimerApp.swift` 里三个 tab 互相引用，少拷一个就是
> 「Cannot find 'PetView' in scope」——
> 而那个报错指着 app 入口，你会以为是入口写错了。

| 文件 | FocusTimer | FocusWidgetExtension |
|---|:---:|:---:|
| **共用的（两个都要勾）** | | |
| `Shared/FocusAttributes.swift` | ✅ | ✅ |
| `Shared/PetAttributes.swift` | ✅ | ✅ |
| `Shared/ReplyAttributes.swift` | ✅ | ✅ |
| **app 那边** | | |
| `App/FocusTimerApp.swift` | ✅ | |
| `App/PetView.swift` / `App/PetCompanion.swift` | ✅ | |
| `App/ContentView.swift` / `App/FocusSession.swift` | ✅ | |
| `App/ReplyView.swift` / `App/ReplySession.swift` | ✅ | |
| **widget 那边** | | |
| `Widget/FocusWidgetBundle.swift` | | ✅ |
| `Widget/PetLiveActivity.swift` | | ✅ |
| `Widget/PetLockWidget.swift` / `Widget/PetHomeWidget.swift` | | ✅ |
| `Widget/FocusLiveActivity.swift` | | ✅ |
| `Widget/ReplyLiveActivity.swift` | | ✅ |
| `Widget/FocusTodayWidget.swift` | | ✅ |

> **只想要桌宠、不想要那两个 demo？** 那就只拷 `Pet*` 和 `FocusAttributes`
>（`FocusShared` 那些常量在里面），然后把 `FocusTimerApp.swift` 里
> `TabView` 中间那两个 tab 删掉，`FocusWidgetBundle` 里对应两行也删掉。

⌨️ **删掉 Xcode 生成的那几个模板文件**（`FocusWidget.swift`、
`FocusWidgetBundle.swift`、`FocusWidgetLiveActivity.swift` 之类）。

> 🔴 **第一行那个共享文件两个都要勾** —— 这是最常撞的一堵墙。
> 漏勾的话 widget 那边报「Cannot find type 'FocusAttributes' in scope」，
> 你会去检查 import、检查拼写，其实是**这个文件对 widget 根本不存在**。

---

## 六、跑

⌨️ 左上角 scheme 选 **FocusTimer**（不是 FocusWidgetExtension）→ 选你的手机 → ⌘R

- 点「开始专注」→ 锁屏和灵动岛上应该出现倒计时
- 长按灵动岛 → 展开的样子
- 点「结束」→ 桌面小组件上的分钟数该变
  （小组件要先长按桌面 → + → 找到 FocusTimer 加上去）

**先选 1 分钟那一档试**，不然要等 25 分钟才看得到结束的样子。

---

## 踩过的坑（这一节才是这篇文章的理由）

### 1. 灵动岛里跑不了计时器

最容易写错的是「存剩余秒数，然后每秒 update 一次」。
**Live Activity 里没有你的代码在运行** —— 系统只是拿着你给的数据画一张图。
所以：**存"截止时刻"，让 `Text(timerInterval:countsDown:)` 去画。**
自己 update 的话会撞两堵墙：更新被系统限流（秒数一卡一卡）、
以及 app 被划掉之后彻底不动。

**但这一条本身就有个陷阱，而且我自己踩进去了 —— 见坑 9。**

### 2. 紧凑态的宽度是硬上限

灵动岛收起来那一小条大概只放得下四五个字符。塞多了系统直接砍掉。
所以那儿只放 `mm:ss`，标题和进度条留给展开态。

### 3. 小组件不会自己知道数据变了

App Group 里的值改了，桌面上那块**不会自己刷新**。
要么 app 里主动 `WidgetCenter.shared.reloadTimelines(ofKind:)`，
要么在 timeline 里给一个"下次什么时候再来问我"。

### 4. app 重开要把还活着的那个接回来

`Activity.activities` 里躺着还没结束的。不接的话：灵动岛上挂着一个，
app 里以为什么都没发生，用户再按一次开始 → 屏幕上出现两个。

### 5. 用户能在设置里关掉实时活动

`ActivityAuthorizationInfo().areActivitiesEnabled`。
关了的时候按钮该说话，**别按下去没反应** —— 那会让人以为是 bug。

---

## 命令行构建的两个坑（2026-08-08 实撞）

写这篇的时候我没在 Xcode 里点，而是直接手写了 `project.pbxproj` 从命令行构建。
撞出两条 GUI 教程里永远不会提的：

### 6. `-allowProvisioningUpdates` 不加，App Group 就没人去注册

命令行 `xcodebuild` 默认**不会**替你去苹果后台注册 App ID 和 App Group，
于是报六条：

```
Provisioning profile "iOS Team Provisioning Profile: *"
doesn't include the App Groups capability.
```

看起来像"我没权限"，其实是"没人替我去登记"。加上这个参数就好了：

```bash
xcodebuild ... -allowProvisioningUpdates build
```

**Xcode 图形界面是偷偷帮你做了这件事的** —— 所以照着 GUI 教程做的人
一旦改成命令行/CI，就会撞上这堵墙，还以为是账号问题。

### 7. 🔴 工程放在 iCloud 同步的文件夹里，签名会失败

报错长这样，**完全看不出跟 iCloud 有关**：

```
.../FocusWidget.appex: resource fork, Finder information,
or similar detritus not allowed
Command CodeSign failed with a nonzero exit code
```

真相：iCloud 会给同步范围内的文件挂扩展属性
（`com.apple.FinderInfo`、`com.apple.fileprovider.fpfs`），
而 `codesign` **拒绝签任何带这类属性的东西**。

而且 `xattr -cr` 清掉没用 —— **文件一生成 iCloud 立刻又打上**。

解法：让构建产物落在 iCloud 外面。

```bash
xcodebuild ... SYMROOT=/tmp/FocusBuild OBJROOT=/tmp/FocusBuild build
```

（Xcode 默认用 `~/Library/Developer/Xcode/DerivedData`，本来就在 iCloud 外，
所以在图形界面里不会撞上。只有命令行 `-target` 那种会把产物丢进 `./build/`。）

**通用教训：源码可以放 iCloud，构建产物不行。**

### 8. 🔴 `INFOPLIST_KEY_NSExtensionPointIdentifier` 是不够的

编译能过、签名能过，**装机的时候被拒**：

```
Appex bundle ... does not define an NSExtension dictionary in its Info.plist
(MIInstallerErrorDomain error 39) AppexBundleMissingNSExtensionDict
```

widget extension 的 Info.plist 里必须有一个**真正的嵌套字典**：

```xml
<key>NSExtension</key>
<dict>
    <key>NSExtensionPointIdentifier</key>
    <string>com.apple.widgetkit-extension</string>
</dict>
```

而 `GENERATE_INFOPLIST_FILE` + `INFOPLIST_KEY_NSExtensionPointIdentifier`
生成的是个**顶层的键**，不是嵌套的。所以 widget target 得老老实实给一份
`INFOPLIST_FILE`。（Xcode 的模板本来就给了，手写工程才会漏。）

**这一条最阴**：三道关口过了两道，最后一道才拦下来，而错误信息出现在手机上不在编译器里。

---

## 装到真机上才撞的两个坑（2026-08-08 夜）

### 9. 🔴 `Text(timerInterval:)` 的区间不能拿 `Date()` 当开头

上面坑 1 说"把截止时刻交给系统"。照着写，很自然会写成这样：

```swift
Text(timerInterval: Date()...state.endsAt, countsDown: true)
```

编译过、装机过、点开始也确实在倒数。**然后在归零那一秒炸掉。**

`ClosedRange` 要求 `lowerBound <= upperBound`。倒计时一到零，
`Date()` 就大过 `endsAt`，这不是显示错误，是 **fatalError** ——
整个 widget extension 当场死掉。

真正贵的是**它死掉之后的样子**：

- 灵动岛不会消失，也不会变红、不会弹任何东西
- 数字**冻在 0:00**（那是最后一帧成功渲染的快照）
- 系统在上面盖一个**转圈的加载占位**
- Xcode 里什么都没有，设备日志里什么都没有

看起来完全像"卡住了 / 没启动起来"，于是你会去查 App Group、查 entitlement、
查 Info.plist —— 全都是对的，因为它们本来就没坏。

**唯一的症状是一个转圈。** 这是这篇文章里最贵的一次静默失败。

写法改成两头都用固定时刻：

```swift
Text(timerInterval: context.attributes.startedAt...context.state.endsAt,
     countsDown: true)
```

两个都是存下来的值，永远不会反转；过了 upperBound 系统自己停在 0:00。

> 顺带一条经验：**看到"转圈"先别当成加载慢。**
> 灵动岛/小组件里的转圈，十次有九次是渲染进程挂了，系统在替你兜底。

### 10. 倒计时归零的时候，没有任何人在场

这一条是坑 9 的另一半，而且**修好崩溃也不会自动解决**。

系统在画秒数，你的代码不在那儿跑；app 在后台也不会被叫醒。
所以时间到了之后：那张卡就一直挂在锁屏上，数字停在 0:00，
没人去 `end()` 它，没人去记这一笔账。

ActivityKit 没有"到点自动结束"的回调。能做的是回前台时自己查一次：

```swift
.onChange(of: scenePhase) { _, phase in
    if phase == .active { session.reattach(); session.checkExpiry() }
}
```

**还有一个连带的账要算对**：`reattach()` 接回来的时候，
内存里那个 `plannedMinutes` 早就随着 app 被划掉而退回默认值了。
不从 `endsAt - startedAt` 算回来的话，一次 1 分钟的专注会被记成 25 分钟 ——
**同样没有任何报错**。

### 11. 🔴 别用 `com.example.*` —— 它被占了，而报错指向完全错误的方向

写这份文档的时候我给的示范 App Group 是 `group.com.example.focustimer`。
把仓库里的代码也统一成它、重新构建，撞出这个：

```
error: Communication with Apple failed. An Application Group with Identifier
'group.com.example.focustimer' is not available. Please enter a different string.
```

**App Group ID 跟域名一样是全球唯一、先到先得的**，而 `com.example.*`
是每一份教程的默认写法 —— 早就被别人注册走了。

真正要命的是它同时还吐出这三条：

```
error: Provisioning profile "iOS Team Provisioning Profile: *"
       doesn't include the App Groups capability.
error: Provisioning profile ... doesn't support the group.com.example.focustimer App Group.
error: Provisioning profile ... doesn't include the com.apple.security.application-groups entitlement.
```

**这三条一个字都没提"这个名字被占了"。** 它们看起来是"你的账号没有这个权限"，
于是你会去开发者后台翻证书、翻描述文件、怀疑自己要不要交那 99 刀 ——
而真相只是**换个名字就好了**。

（同一堆报错在坑 6 里是真的权限问题，解法是 `-allowProvisioningUpdates`。
**同样的错误信息，两个完全不同的根因** —— 这就是为什么"照着报错搜索"经常没用。）

所以这个仓库里所有 ID 都写成 `com.yourname.focustimer`：
**它故意是跑不起来的**，逼你改成自己的。一共三处 ——
`FocusAttributes.swift` 的 `appGroup` 常量、app target、widget target。

> 通用教训：**示例代码里的唯一标识符，宁可给一个明显跑不通的占位，
> 也别给一个"看起来能用"的。** 后者会让人以为照抄就行，
> 然后在一个跟真实原因毫无关系的报错里困半天。

---

## 换成你自己的角色

倒计时只是个壳。大部分人真正想要的是**自己的图标待在灵动岛上**。

### 静态的：丢一张图就行

往 **widget target** 的 Assets 里加一张叫 `IslandIcon` 的图，
代码一个字都不用改 —— 放了就用你的，没放就退回系统的 `timer` 图标
（`FocusLiveActivity.swift` 里的 `icon(_:)`）。

两个坑：

### 12. 🔴 图要放进 widget 的 bundle，不是 app 的

`UIImage(named:)` 在 widget extension 里找的是 **extension 自己的 bundle**。
把图拖进 Xcode 的时候如果只勾了 app target，widget 完全看不见它 ——
**不报错、不警告、不崩，就是不显示。**

跟坑 3（App Group ID 填错）和**第五步那个「共享文件漏勾 target」**是同一族：
**Xcode 里"这个文件属于谁"这件事，错了从来不会有声音。**

所以 `icon(_:)` 写成 `UIImage(named:)` + `if let`，而不是直接 `Image("IslandIcon")`：
后者找不到图时画一个空白占位，你分不清是没找到还是画错了。
**判一次空，就把"没找到"变成了一个看得见的行为。**

### 13. 像素画会被系统抹平

默认插值会把像素画糊成一团，锯齿边全没了。

```swift
Image(uiImage: img)
    .resizable()
    .interpolation(.none)      // ← 这两行是像素风的命根子
    .antialiased(false)
    .scaledToFit()
```

（画风不是像素的话，这两行去掉更好看。）

---

## 让角色动起来（进阶）

> ⚠️ **这一节是路线图，不是可直接跑的代码。**
> 方法本身在另一个真机项目上验证过，但**这个示例工程里没有附字体文件** ——
> 做一套十帧的字体要用字体编辑工具，不在这篇的范围里。
> 下面写的是**怎么做**和**已知的四堵墙**，不是"照抄就能跑"。

### 为什么不能直接写动画

**在 Live Activity 里你没法自己播动画。**
`TimelineView`、`withAnimation(.repeatForever)`、`Timer`、`onReceive` ——
一个都不会跑。你的代码不在那个进程里，系统只是拿着你给的数据画一张静态的图。

所以"会动的角色"看起来根本不可能。

### 唯一的缝：系统会一直刷新计时文本

系统不会替你跑代码，**但它会一直重画 `Text(date, style: .timer)`** ——
那是它自己的事，跟你无关。

于是有了这条路：

1. 把动画的**十帧画成一个字体的 `0`–`9` 十个字形**（一帧一个数字）
2. 在灵动岛里放一个计时文本，字体设成它
3. **只裁出秒的个位数那一格**（右对齐 + `.clipped()`）
4. 系统每秒把数字从 `3` 换成 `4` —— 你看到的就是角色换了个姿势

**系统在替你播动画，而它以为自己只是在报时。**

```swift
Text(timerStart, style: .timer)
    .font(.custom(fontName, size: height))
    .environment(\.locale, Locale(identifier: "en_US_POSIX"))
    .fixedSize()
    .frame(width: height * 0.78, height: height, alignment: .trailing)
    .clipped()
```

### 四堵墙（都是真撞过的）

**14. 上限就是 1 fps。** 系统计时文本只到秒。22ms 那种流畅动画不可能，
别去承诺做不到的事。

**15. 只能单色。** 彩色字体（COLR）那条路试过，**失败了**。
所以是单色轮廓字形 + `foregroundStyle` 统一上色 ——
你的角色在灵动岛上其实是**一个颜色**的。

**16. widget extension 不会稳定注册 `UIAppFonts`。**
得自己塞进渲染进程，否则字体在真机上时有时无：

```swift
CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
```

**17. 用 `Text(date, style: .timer)`，别用 `Text(timerInterval:)`。**
后者在某些系统版本上**会把自定义字形丢掉** —— 退回系统数字，
你的角色直接变回一串数字。

### 还要留一层保底

字体没注册上、姿态名字对不上、帧数算错 —— 这些都会让画面变成空白或者卡在第一帧。
**永远在 `ZStack` 底下垫一张静态图**：动画那层没起来，角色至少还在，
而不是灵动岛上开个天窗。

---

## 另一半：不是倒计时的东西怎么办（状态类）

前面整篇讲的都是**时间**：存一个截止时刻，系统自己画秒数，你不用管。

但大部分人真正想做的是另一半 —— **「我发了条消息，ta 在不在回？」**
在想？开始说了？说完了？还是断了？

这一类**系统一点忙都帮不上**：它不可能知道你的服务器怎么样了。
每一帧都得你亲手 `activity.update()` 推上去。

工程里第二个 tab（`ReplyView` / `ReplySession` / `ReplyLiveActivity`）就是这个。
挂的是个假后端（逐字吐一段写死的话），**`ReplyBackend` 那个协议就是留给你的接口** ——
换成你自己的服务，每来一段调一次 `onChunk` 就行。

### 先说清楚前提：app 得活着

**app 被划掉之后，没有任何人能更新那张卡。** 它会永远停在最后一帧。

想让 app 不运行时还能更新，只有 ActivityKit 推送一条路，**那要付费账号**。

好在"等回复"这个场景天然满足前提 —— 你就在等着呢，人就在手机上。
**所以这是一个免费账号也能做的状态类灵动岛。**

### 18. 🔴 状态要显式，别拿"字符串空不空"去猜

最容易写成这样：

```swift
preview.isEmpty ? "在想" : "在说"      // ← 会错
```

因为很多模型**第一波吐出来的是思考过程，正文还一个字都没有**。
界面上于是显示"在想"，而它其实早开始了。反过来也一样：
正文吐完了、收尾还没到，字是满的但其实已经结束。

**界面该说什么，取决于一个明确的状态字段，不取决于某个字段是不是空的。**

### 19. 🔴 `preview` 要在存进去之前截断

`ContentState` 每次 update 都会被**完整编码一遍**送给系统。
而灵动岛紧凑态只有四五个字符的宽度 ——
把一整段回复塞进去，唯一的效果是让每次更新都更贵。

### 20. 🔴🔴 节流，但**状态变化不能被节流吃掉**

每来一个字就 update 一次不行：会被系统限流，而且屏幕上根本看不出区别。

但如果无脑按时间节流，**"在想"变成"在说"那一下也会被压住** ——
要等到下一个窗口才更新。而那恰恰是最该立刻反应的一下：
用户盯着灵动岛等的就是**"ta 到底开口了没有"**。

```swift
guard force || now.timeIntervalSince(lastPushAt) > 0.6 else { return }
//    ^^^^^ 状态换了就强推，不看时间
```

> **规矩：节流只节流"内容又多了一点"，不节流"状态换了"。**

### 21. 🔴🔴🔴 必须有超时保底 —— 不要假设"结束"一定会来

**这条是拿一次真事故换的。**

服务端进程在生成到一半时被重启，那一轮的任务状态**永远停在"运行中"**，
没有任何人去收尾 —— 进程是被杀的，它没机会写。
客户端一直信它，于是「正在回复…」亮了**十二分钟**，
用户后面说的每一句都被排队等一个永远不会到来的结束。

**服务端一条错误日志都没有。**

只要你的界面上有一个"进行中"的状态，就必须有人负责在没人说话的时候把它敲醒：

```swift
// 有字在吐就把看门狗往后推；超过这么久一点动静都没有，自己判失败、自己收尾
private func armWatchdog() {
    watchdog?.cancel()
    watchdog = Task { try? await Task.sleep(...); /* 收尾 */ }
}
```

⚠️ **`staleDate` 不是超时。** 它只是告诉系统"过了这个点这些字别当真"（画成灰），
**它不会替你结束这个 activity。**

### 22. 🔴 冷启动要真的 `end()`，不是把本地状态清掉就完事

app 重开时，上一轮那张卡可能还挂在锁屏上。
而**那一轮的数据源（那个网络请求）已经随进程没了**，接不回来。

这时候要做的不是"续上"，是**老实收摊** —— 调 `end()`。
只清本地变量的话，锁屏上那张卡会一直显示"正在回复"，
而根本没有任何人在回。

### 23. 紧凑态放不下正文，别试

四五个字符的宽度，塞半句话进去只会被砍成乱码。
紧凑态只回答一个问题：**ta 在动吗。**

### 24. 🔴 状态点别让四个状态共用一颗灰点

真事：某一版把「在想 / 在说 / 完成 / 断了」画成同一颗点，只有旁边的文字在变。
而灵动岛紧凑态**根本没地方放那行文字** ——
于是四个完全不同的处境，在屏幕上长得一模一样。

**颜色是那么小一块地方里唯一带宽足够的通道，别浪费掉。**

### 25. 有字就给字

状态文案（"正在回复…"）远不如**已经吐出来的那半句话**。

它证明的不是"系统在转"，是**"对面真的在说话"**。
这是等待里最想要的那个东西。

### 26. ⚠️ 截图会抓到转场中间帧，别当成布局 bug

灵动岛上的状态切换（比如「在想」→「在说」）**系统会做转场动画**。
截图很容易正好抓在中间那一帧 —— 看起来像**第二个字被裁掉了一半**。

真机验证的时候我们就误判过一次：看到半个字，第一反应是
"紧凑态放不下两个中文字"，还差点为此把文案改成一个字、
把文档里的宽度结论也改了。**实际上宽度完全够，只是动画正演到一半。**

> **判断规则：看稳定之后的那一帧，不要看正在变的那一帧。**
> 拿不准就多截几张，或者让状态停在那儿别动再看。

这跟坑 9 那个"转圈"是同一族的毛病：
**灵动岛上看到的异常，先分清它是「正在变」还是「真的坏了」。**
两者在一张静态截图上长得一模一样。

### 27. 🔴🔴 系统帮你画秒数，但它**不帮你收尾**

真机上的样子：一分钟的倒计时跑到零，屏幕锁着 ——
灵动岛上那个 `0:00` **就一直挂在那儿**，不消失。
必须打开 app 它才收掉。

**ActivityKit 没有"到点了叫我一下"的回调。** 归零那一刻不会有任何人被叫醒。
系统只负责把秒数画到零，之后那张卡就是一具没人认领的尸体，
直到有人（只能是你的 app）去 `end()` 它。

这是"时间类"灵动岛**省心背后的代价**：你不用管它怎么走，
但也正因为你不用管，它走完了也没人告诉你。

能做的只有三层，**一层比一层弱**：

| app 的状态 | 谁来收尾 |
|---|---|
| 还活着（前台 / 刚切走） | 起 activity 时就挂一个定时任务，准点 `end()` |
| 被系统挂起过 | 回前台时 `checkExpiry()` 补收 |
| 被用户划掉了 | **没人能救它** —— 只能靠 `staleDate` 让系统画灰，等下次开 app 收摊 |

```swift
// 第一层：起的时候就安排好收尾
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
```

⚠️ **这个定时任务在四个地方都要管**：起、暂停（撤掉）、继续（按新的截止时刻重设）、
结束（撤掉）。少管一处就是"暂停了它还自己结束"或者"改了时长它按老时间收"。
**接回来的那一轮也要挂** —— 这处最容易漏，因为它不在 `start()` 里。

想要"app 关了也准点消失"，只有 ActivityKit 推送一条路，那要付费账号。
**这个限制没法用更聪明的代码绕过去，只能承认它。**

### 28. `staleDate` 别给余量

顺带一条：`staleDate` 的意思是"过了这个点，卡上这些数就别当真了" ——
到点之后 ActivityKit 把这个活动的状态标成 `.stale`。

⚠️ **它保证的是状态，不是"一定会画成灰"这个视觉效果。**
具体怎么呈现随系统版本和显示位置变，别把界面逻辑压在这上面。

倒计时归零之后那个 `0:00` **恰恰就是不该再被当真的东西** ——
它既可能是"刚刚结束"，也可能是"两小时前就结束了，只是没人来收"。
**画灰是这两种情况唯一诚实的表达。**

原来我们给了 60 秒余量（`endsAt + 60`），等于让一个已经作废的数字再"新鲜"一分钟。
改成正好等于 `endsAt`。

---

## 桌宠：让角色一直待着（主角）

前面所有例子都是"有事发生的时候出现一下，事情完了就消失"。
**桌宠不一样 —— 它不该有"结束"。**

`PetAttributes` / `PetCompanion` / `PetLiveActivity` 就是这个。
换成你自己的角色：往 **widget target** 的 Assets 里丢一张叫 `Pet` 的图，代码不用改。

### 29. 🔴 不存在"永久常驻"，别去写那种代码

实时活动是有寿命的。它会因为**三件跟你无关的事**消失：

- 系统到点自己把它结束了
- 用户在锁屏上把它划掉了
- 手机重启了

⚠️ **这里原来写的是"这三件事都不会通知你的 app、没有任何事件"——那句话是错的。**
ActivityKit 提供 `activityStateUpdates` 异步序列，会吐出 `.ended` / `.dismissed` / `.stale`。

**但它有个前提：那会儿你的进程还得在跑。**
app 被挂起、被划掉、手机重启之后没有任何代码在执行，事件自然接不到；
等你再打开 app，那些事件早就过去了。

所以"常驻"要两条腿：**在场时听事件，回来时核对事实。**

```swift
// 腿一：在场的时候听着
for await state in activity.activityStateUpdates {
    if state == .ended || state == .dismissed { /* 它没了 */ }
}
```

腿二是下面这个 —— 回前台自己核对一遍：

```swift
.onChange(of: scenePhase) { _, p in
    if p == .active { Task { await pet.recheck() } }
}
```

能做到的上限是：**只要用户还在用这个 app，它就一直在。**
想要"从来不打开 app 也永远在"——做不到，别去找绕过去的办法。

### 30. 🔴 "我以为它在" ≠ "它真的在"

`recheck()` 里那个判断是这一节的核心：

```swift
let live = Activity<PetAttributes>.activities.first   // 事实
if live == nil, settled {                             // settled 是"我以为"
    await settle()                                    // 不一致，以事实为准
}
```

本地那个 `settled` 只是你自己记的一笔账，而用户划掉活动这件事**从不经过你的代码**。
两者不一致的时候永远以 `Activity.activities` 为准。

> 这条在本仓库里反复出现（坑 4 的"app 重开要接回来"、
> 状态类那边的"别信内存里的标记"）。
> **凡是系统或用户能背着你改的东西，你内存里那份必然会过期。**

### 31. 挂上去的方法必须能被反复调用

`settle()` 同时承担三件事：第一次挂上、app 重开时接回来、被结束后重新挂。

写成"只在按按钮时调一次"的话，用户划掉之后就再也回不来了 ——
而用户划掉是**最常见**的那种消失。

里面第一件事就是查有没有已经活着的，有就接回来：
**不查的话灵动岛上会出现两只。**

### 32. 桌宠不要设 `staleDate`

`staleDate` 的意思是"过了这个点，卡上的内容就别当真了"，系统会画灰。

倒计时该设（归零之后那个 `0:00` 确实作废了，见坑 28），
**但桌宠没有"作废"这回事** —— 它就是在那儿待着。设了只会让它无缘无故变灰。

### 33. 存"从什么时候开始"，不要存"待了多久"

```swift
let since: Date        // ✅ 交给 Text(_:style:.relative)，系统自己画
// let duration: Int   // ❌ 这个数字永远不会自己变
```

跟倒计时那条（坑 1）是同一个道理，反过来用而已：
**只要你想显示的东西能表达成"一个时刻"，就把它交给系统，别自己 update。**

### 34. 紧凑态别放那句心情话

放不下，会被砍成半句。桌宠在紧凑态只需要证明一件事：**它还在。**
一个小图标就够了。

### 35. 🔴🔴 「时间类」和「状态类」不是二选一 —— **混用才是最优解**

这一整篇前面把灵动岛分成两类：时间类（系统自己画）和状态类（每帧你推）。
**分类是对的，但"选一个"是错的。**

真实场景里最好的做法是**同一张卡上两类一起用**：

| 显示什么 | 交给谁 | 花不花 update |
|---|---|:---:|
| 在想 / 在说 / 说完 | **你推** | 花 |
| **已经等了多久** | **系统画** | **不花** |

为什么这一条值钱，有两个原因：

**① 信息量。** 「在想」只说了 ta 在想，没说想了多久。
而"等了 4 秒"和"等了 4 分钟"是完全不同的两件事 —— 后者你该去查是不是卡了。

**② 它证明这一轮还活着。** 一个不动的「在想」，
跟一个**已经死掉但没人收尾**的「在想」，在屏幕上长得一模一样
（就是坑 21 那次事故的样子）。
而一个**自己在走的秒数**是活的证据 —— 它一停，你立刻知道出事了。

```swift
} compactTrailing: {
    if 进行中 {
        Text(context.attributes.startedAt, style: .timer)   // 系统画，免费
    } else {
        Image(systemName: "checkmark.circle.fill")          // 结束了就定格
    }
}
```

> **通用原则：任何"从某个时刻开始，一直在进行"的东西，
> 都可以把时间那一半白送给系统。**
> 你只需要推那些系统不可能知道的部分。

⚠️ 结束之后记得**别让它继续走** —— 换成定格的图标。
一个已经结束的任务还在那儿计时，比不显示更让人困惑。

---

## 锁屏小组件：桌宠真正该住的地方

灵动岛适合"有事发生的时候说一声"。但你想要的多半是**它一直在** ——
那件事灵动岛做不好（坑 29：系统会结束它、用户会划掉它、重启就没）。

**锁屏小组件是常驻的**：加一次就在那儿，不会被系统结束、不用续、重启也还在。
`PetLockWidget.swift` 就是这个。

**两个一起用**才是完整的效果：角色住在锁屏上，有事的时候灵动岛再说一声。

### 36. 🔴 锁屏那三种 family 要单独声明，不声明就"找不到"

桌面小组件和锁屏小组件是**两套 family**：

```swift
.supportedFamilies([.accessoryCircular,     // 小圆圈
                    .accessoryRectangular,  // 一小条（图 + 两行字）
                    .accessoryInline])      // 时间上面那一行
```

不写这一行的话，长按锁屏 → 自定义 → 加小组件时，**列表里根本没有你的 app**。
不报错、不警告 —— 又一个"什么都没发生"。

### 37. 🔴🔴 锁屏小组件是**单色**的，你的彩色角色会变成灰白剪影

这条最容易被打脸：你放上去一张精心画的彩色图，锁屏上显示出来是**一团半透明的白**。

**这不是 bug，是锁屏的设计** —— 系统走 vibrant 渲染，把所有内容压成单色，
好让它在任何壁纸上都能看清。

**所以：先接受它，再画图。** 把角色画成**剪影友好**的 ——
轮廓清楚、别靠颜色区分部位、别用细线条。
你看到的大部分锁屏桌宠是灰的，不是他们不想上色。

想要彩色的正脸，放**桌面小组件**（坑 40），那边不会被去色。

> ⚠️ **一条我自己想当然、后来撤掉的"解法"**：
> 曾经在这里写过 `widgetAccentedRenderingMode(.fullColor)`，说 iOS 18+ 能保住原色。
> **那是错的** —— 那个修饰符管的是 **accented（染色）模式**，
> 而锁屏走的是 **vibrant** 渲染，两回事。我也没有实测过它能改变锁屏的表现。
> 已经从示例里删掉了：**宁可承认做不到，也不给一个看起来像解法的东西。**

### 38. `accessoryInline` 只能是一行文字 + 一个 SF Symbol

时间上面那一行（inline）限制最死：**放自定义图片、改颜色、加布局，全都无效**。
不报错，就是不生效。

能用的只有 `Label("文字", systemImage: "…")` 这种形状。
所以角色的"样子"只能靠圆形和矩形那两种。

### 39. 小组件不会自己知道 App Group 里的值变了

跟坑 3 同一条，这里再撞一次：app 里换了桌宠那句话，
**锁屏上还是旧的**，直到系统下次自己来问。

```swift
FocusShared.petMood = line
WidgetCenter.shared.reloadTimelines(ofKind: FocusShared.petLockWidgetKind)
```

`kind` 必须跟 `StaticConfiguration(kind:)` 里写的**一字不差**，写错了不报错、
只是永远不刷新。

### 40. 桌面小组件是**彩色**的，锁屏那块不是 —— 角色的正脸放桌面

同一张角色图，放两个地方会长得完全不一样：

| | 颜色 | 适合放什么 |
|---|---|---|
| **桌面小组件** | **彩色**，你放什么色就是什么色 | 角色的大头照、一句话、一个数字 |
| **锁屏小组件** | **单色剪影**（坑 37） | 小小的轮廓，扫一眼知道它还在 |
| **灵动岛** | 彩色，但地方极小 | 有事发生的时候说一声 |

三个一起用才是完整的"它一直陪着我"：
桌面看得清、锁屏一直在、灵动岛有事说话。

### 41. 🔴 iOS 17 起小组件必须用 `containerBackground`

直接在最外层写 `.background(...)`，在桌面上会有一圈对不齐的边；
而且待机显示、锁屏那些场景下系统没法替你把背景抽掉，
某些位置会变成纯白底。

**编译不报错，只是难看** —— 所以很容易一直不知道自己写错了。

```swift
.containerBackground(for: .widget) { 你的背景 }
```

### 42. 🔴 小组件读不到实时活动的 `attributes`，别在两处各写一份名字

实时活动能从 `context.attributes.name` 拿到角色名字，
**但小组件读不到那个** —— 它们是两套完全独立的东西。

于是很自然会在锁屏小组件里直接写死一个字符串。结果是：
你在 app 里把名字改了，**锁屏上还是老的，而且不报错**。

同一个事实存了两份，早晚会分岔。名字和心情一样，走 App Group：

```swift
static var petName: String {
    get { store?.string(forKey: "pet.name") ?? "小家伙" }
    set { store?.set(newValue, forKey: "pet.name") }
}
```

> **这是本仓库第三次撞同一条**：坑 3（App Group ID 两处填不一致）、
> 坑 30（本地 `settled` 和 `Activity.activities` 不一致）、
> 加上这一条。
> **凡是同一个事实被抄了两份，就等着它们分岔。**
