# 从零做一个小组件 + 灵动岛

（文章初稿。Xcode 26.6 / iOS 26。**带 ⌨️ 的是要在 Xcode 里点鼠标的，
带 📄 的是把这个仓库里的文件放进去。**）

---

## 前置条件

- 一台 Mac + Xcode
- 一台 iPhone（灵动岛要 Pro 机型才看得见那个胶囊；**普通机型也能跑**，
  只是只有锁屏卡片没有胶囊）
- **免费 Apple ID 就够**。灵动岛和小组件本身不需要付费账号 ——
  要付费的是"用推送去更新灵动岛"，这篇不涉及。
  （免费签名的代价：描述文件 7 天过期，到期要重新装一次。）

> 作者注：我们自己用的是付费账号，因为主 app 要推送。
> 免费能走到哪一步，**我没有实测过**，别只听我的。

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

| 文件 | FocusTimer | FocusWidgetExtension |
|---|:---:|:---:|
| `Shared/FocusAttributes.swift` | ✅ | ✅ |
| `App/FocusTimerApp.swift` | ✅ | |
| `App/ContentView.swift` | ✅ | |
| `App/FocusSession.swift` | ✅ | |
| `Widget/FocusWidgetBundle.swift` | | ✅ |
| `Widget/FocusLiveActivity.swift` | | ✅ |
| `Widget/FocusTodayWidget.swift` | | ✅ |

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
