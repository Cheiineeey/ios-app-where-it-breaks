# 00 · 入门：把一个 app 装到自己手机上

**目标只有一个：你写的东西，出现在你自己手机的桌面上。**

在此之前的所有教程都会告诉你"打开 Xcode 新建工程"，然后跳过真正会卡住你的部分：
账号要不要钱、签名是什么、为什么装上去七天就打不开了、
为什么同一份代码在你这儿签不下来。

这一篇没有配套代码 —— 它讲的是**在写第一行代码之前，你会撞到的那几堵墙**。

---

## 先回答那个最贵的问题：要不要交 99 美元

**大部分情况：不用。**

网上一堆教程开口就是"你需要一个付费开发者账号"，这句话劝退了很多人，而且它是错的。

| 你想做的事 | 免费 Apple ID 够不够 |
|---|:---:|
| 写个 app 装到自己手机上 | ✅ 够 |
| 桌面小组件 | ✅ 够 |
| 灵动岛 / 实时活动 | ✅ 够 |
| **App Groups**（app 和小组件共享数据） | ❓ **我们不知道，见下** |
| 读健康数据（HealthKit） | ❌ 用 Xcode 直接签被挡（**实测撞过**）；❓ 有人说换第三方签名工具（iLoader / Sideloadly / AltStore 这类，同样是免费 Apple ID、七天）能开，我们没验过 |
| 推送通知（APNs） | ❌ 要付费 |
| 不走 APNs，让服务器的新话弹上锁屏、刷新灵动岛 | ✅ 见柴和柴夫的 [island-without-push](https://github.com/Minkuuuuuuu/island-without-push)（⚠️ 我们没验过） |
| VoIP 推送叫醒 app 来电 | ❌ 要付费 |
| app 醒着时弹系统来电界面（CallKit） | ❓ 按接口规矩应该可以，我们没验过 |
| 上架 App Store / TestFlight 给别人装 | ❌ 要付费 |

**免费账号的真正代价不是功能，是七天。**

免费签名（Personal Team）签出来的 app，**七天后过期**，点开就闪退。
解决办法是插上线再 Run 一次，续七天。不麻烦，但你得记得。

分界线是：**要不要苹果的推送服务（APNs）**。
推送、VoIP 来电叫醒 —— 这些是苹果服务器要替你送东西，所以要认得你是谁，所以要钱。
不走 APNs 的话，app 自己醒着去问服务器、自己弹本地通知，免费也能做（代价是耗电、被划掉就断）。

> **⚠️ 这张表要看清楚哪些是实测、哪些是推断。**
>
> - **实测过的只有一行**：HealthKit 在 Personal Team 上确实被挡了。
>   但那是**用 Xcode 直接签**；第三方签名工具注册权限的路子可能不一样，有人说用它们（iLoader / Sideloadly / AltStore 这类，同样是免费 Apple ID、七天）能开，我们没验过。
> - **小组件和灵动岛那两个 ✅ 是推断的** —— 我们整个项目都是在付费账号上做的。
> - 而那个 ❓ 不是偷懒：**它是我们真的去查了官方、发现官方自己两页对不上**
>   （下一节写了查证过程）。
>
> 换句话说，**这张表本身就是"别只听我的"最好的例子。**
> 撞到了欢迎开 issue，我们照着改。

> 🔴 **如果你打算用免费账号 fork [01](../01-live-activity/) 那个示例，先看这条：**
>
> 那个工程**用到了 App Groups**（小组件要读 app 写的数据），
> 也就是上表里那个 ❓。所以：
>
> - **模拟器不受影响** —— 模拟器不做真签名，直接就能跑（这条我们验过）
> - **装真机 + 免费账号** —— 可能会卡在 App Groups 这一步，**我们没验证过**
>
> 真被挡了的话，那不是你的问题，是这一行还没人验。请开个 issue 告诉我们。

### 🔴 顺带一条重要的：苹果那张能力清单，**不能拿来预测免费签名**

你会搜到这张表：[Supported capabilities (iOS)](https://developer.apple.com/support/app-capabilities/)。
它有三列，最后一列叫 **Apple Developer**，看起来就是"免费账号"，
而且 App Groups、推送、HealthKit 在那一列**全是 ✓**。

**别信这张表能预测你的情况**，两个原因：

1. **那一列不是 Xcode 里的 Personal Team。** "Apple Developer" 指的是
   同意了开发者协议、能进 developer.apple.com 后台的免费账号；
   而你拿日常 Apple ID 在 Xcode 里直接签名，用的是 Personal Team。
   **苹果那张表里根本没有 Personal Team 这一列。**
2. **我们有反例。** HealthKit 在那张表的免费列上是 ✓，
   但我们在真机上就是被 Personal Team 挡住了。

而另一页 [Choosing a Membership](https://developer.apple.com/support/compare-memberships/)
又把"**Advanced app capabilities and services**"整个划给付费会员，
不说具体是哪些。**两页对不上，而且都不回答你真正想问的那个问题。**

苹果对免费签名唯一说清楚的只有这三条：
App ID 最多 10 个 / 每平台最多 3 台设备 / 描述文件 **7 天过期**。

> **结论：免费账号能不能开某个能力，只能自己试。**
> 试的顺序是"能少加就少加"—— 先把最小的那个跑通，
> 再一个一个加 capability，这样报错才指得出是哪一个。

---

## 如果你确实要那个付费账号：申请时的四堵墙

上面那张表如果落在"要付费"那一栏，才需要看这一节。
**整个流程大概 2–3 天，两道审核**，而卡住的地方基本都不在你以为的地方。

### 🔴 1. 那个 Apple ID 必须是**邮箱**为主要登录方式的

手机号为主要登录方式的 Apple ID **申请不下来**。

而它的报错是「**账户不符合资格**」—— 这句话完全不提登录方式，
你会以为是自己身份信息填错了、或者地区不支持，然后反复重试。

**真因就是这个。** 用一个以邮箱登录的 Apple ID 从头来。

### 2. 填的地址必须跟你选的那份证件一致

用身份证就填身份证上的地址，别填现住址、别填其他证件上的。
第一道审核卡的多半是这一条。

### 🔴 3. 审核失败之后，**别在同一台设备上换个号再申请**

会被污染 —— 后面那个号也跟着废。

失败了先弄清原因（多半是上面第 1 或第 2 条），
**在原来那个号上改对再提交**，不要换设备、不要换号硬试。

### 4. 两道审核，中间还夹着付款

1. **第一道**：注册后会收到一封认证邮件（国区很容易收到，正常），
   点进去填姓名、证件、地址
2. **付款**
3. **第二道**：付款之后还有一次审核

> 💡 **不买年费的话，第二道审核根本不需要** ——
> 免费签名走的是七天一续那条路（见上面那张表）。
> 这也是为什么这个仓库一直劝你先别掏钱。

### 顺带：地区和价格

价格按 Apple ID 所在地区走，不是固定的 99 美元：
**国区 ¥688/年**，美区 $99/年。英区据反馈有额外税费；
美区如果你的地址对不上，第一道审核就会卡住。

**用你自己实际能提供证件的那个地区**，别为了便宜去挑区。

---

## 装到手机上：最短路径

1. Xcode → 顶部 Signing & Capabilities → **Team 选你自己的 Apple ID**
   （没有就点 Add an Account，用日常那个 Apple ID 登录就行，不用注册开发者）
2. 手机插上线，Xcode 左上角设备选你的手机
3. ⌘R

第一次会多两步，两步都在**手机上**不在电脑上：

- 手机弹「不受信任的开发者」→ 设置 → 通用 → VPN与设备管理 → 点你的账号 → 信任
- iOS 16 起还要开：设置 → 隐私与安全性 → **开发者模式** → 打开 → 重启手机

> 🔴 **这两步都不会有任何提示告诉你去哪儿开。**
> Xcode 只会说安装失败，或者干脆装上了但点开闪退。

---

## 第一堵墙：Xcode 装完还不能用

Xcode 26 起，**iOS 的平台组件是分开下的**，大概 8.5 GB。
不下的话你连模拟器都跑不了，而报错不会说"你缺组件"。

```bash
xcodebuild -downloadPlatform iOS
```

（图形界面里在 Settings → Components。命令行这条更快。）

---

## 第二堵墙：签名相关的报错，全都在说谎

这是整个 iOS 开发最劝退的地方：**签名失败的报错，几乎从不指向真实原因。**

同一堆报错我们撞过**两次，两个完全不同的根因**：

```
error: Provisioning profile "iOS Team Provisioning Profile: *"
       doesn't include the App Groups capability.
```

**第一次的真相**：命令行 `xcodebuild` 默认**不会**替你去苹果后台注册
App ID 和 capability，Xcode 图形界面是偷偷帮你做了。加一个参数就好：

```bash
xcodebuild ... -allowProvisioningUpdates build
```

**第二次的真相**（见 [01 的坑 11](../01-live-activity/STEPS.md)）：
那个 App Group 的名字**被别人注册走了**。报错里一个字都没提这件事。

> **教训：签名报错不要照着搜。** 它描述的是"结果"（描述文件里没有这个权限），
> 不是"原因"（为什么没有）。

### 好消息：大部分 capability 会自动开

我们一度以为每加一个能力都要去 developer.apple.com 点一遍。**不用。**
加上 `-allowProvisioningUpdates` 之后，这些都是自动注册下来的，全部实测过：

- `com.apple.developer.healthkit` 及 `.background-delivery`
- `com.apple.developer.weatherkit`
- `aps-environment`（推送）
- App Groups

（验证方法：`codesign -d --entitlements - YourApp.app` 看包里到底有什么。
**别信 Xcode 界面上的勾，信包里的。**）

---

## 第三堵墙：`INFOPLIST_KEY_*` 不是万能的

现在的 Xcode 工程默认 `GENERATE_INFOPLIST_FILE = YES` ——
没有 Info.plist 文件，配置写成 build setting，比如：

```
INFOPLIST_KEY_NSMicrophoneUsageDescription = "需要麦克风"
```

**但它不是什么键都认。** 我们撞到过一次：写进去的键**根本没进最终的包**，
代价是好几个小时。

⚠️ 说明一下边界：我没有找到苹果公开文档明确列出"哪些 `INFOPLIST_KEY_*` 受支持"，
所以**这一条我只敢写成"我们这份工程里发生过"**，不敢写成通用定律。
但下面那个验证方法是通用的 —— **无论如何都该去包里确认一遍。**

```
INFOPLIST_KEY_UIBackgroundModes = "audio voip remote-notification"
```

编译过、签名过、装机过。然后 `PKPushRegistry` **永远拿不到 VoIP token**，
日志上一个错都没有。真相是这个键**根本没进包**。

验证方法（记住这一条，它能省你很多时间）：

```bash
plutil -p /path/to/YourApp.app/Info.plist
```

**你以为写进去的东西，去包里确认一遍。**

需要它的时候，就老老实实放一个真的 `Info.plist`：
只写那几个特殊的键，`INFOPLIST_FILE` 指过去，
`GENERATE_INFOPLIST_FILE` 保持 YES（自动生成的键会合并进来）。

> ⚠️ **别把这个 Info.plist 放在 Xcode 16+ 的"同步文件夹组"里面**
>（就是那种蓝色的、引用整个文件夹的组）。
> 它会被当成资源再打包一次：`Multiple commands produce .../Info.plist`。
> **放工程根目录。**

---

## 第四堵墙：源码可以放 iCloud，构建产物不行

报错长这样，**完全看不出跟 iCloud 有关**：

```
.../YourApp.appex: resource fork, Finder information,
or similar detritus not allowed
Command CodeSign failed with a nonzero exit code
```

真相：iCloud 会给同步范围内的文件挂扩展属性
（`com.apple.FinderInfo` 之类），而 `codesign` **拒绝签任何带这类属性的东西**。

而且 `xattr -cr` 清掉没用 —— **文件一生成，iCloud 立刻又打上**。

```bash
xcodebuild ... SYMROOT=/tmp/Build OBJROOT=/tmp/Build build
```

（Xcode 图形界面默认把产物放在 `~/Library/Developer/Xcode/DerivedData`，
本来就在 iCloud 外面，所以只有命令行构建会撞上。）

---

## 命令行装机（不用开 Xcode）

代码改一行就要点一次 ⌘R 很烦。这两条命令能全干完：

```bash
# 看设备 UDID
xcrun devicectl list devices

# 装
xcrun devicectl device install app --device <UDID> /tmp/Build/Debug-iphoneos/YourApp.app
```

---

## 最后一条，也是最该记住的一条

**做 app 给别人用的时候，那个人手里没有 Xcode。**

我们有过一次：通话里"听不到你说话"，代码里**三处 `print` 写得明明白白** ——
全打给了一个当时根本不存在的控制台。
使用者那一侧看到的只有一条不动的波形线，和一个不说话的 app。

`print` 只在你插着线的时候存在。

> **规矩：诊断信息要有第二个出口，而且出口得在使用者那一侧。**
> 后来的做法是：状态写进一个可观察的盒子，界面上留一行
> **正常时一个字都不显示**的提示；三秒收不到音频自己重启，
> 七秒还没有就直接在屏幕上说「我听不到你」。

这条不只对做给别人用的 app 成立。**你自己三个月后也是"别人"。**
