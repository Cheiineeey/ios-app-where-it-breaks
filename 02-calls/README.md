# 02 · 打电话：系统级来电界面（CallKit + VoIP 推送）

让你的 app 能像微信语音那样**从锁屏全屏弹出来、响系统铃声、进系统通话记录**。

**这一篇没有配套代码** —— 一个能跑的 demo 需要服务器、APNs key、真机、
以及一个真的会响的东西。重写一份干净的成本远大于这些雷本身的价值。
下面是链路和**十二堵墙**，都是真机上撞出来的。

> ⚠️ 需要**付费开发者账号**（99 美元/年）。VoIP 推送走 APNs。
>
> 💡 **不想花这个钱？** 通话本身（录音、转写、TTS、留言）不需要原生 app ——
> [**callhome**](https://github.com/Cheiineeey/callhome) 是一套自建的语音通话栈，
> 声音不出你自己的服务器。
> 这一篇讲的是**在它上面再加一层系统级来电界面**：锁屏全屏弹出、系统铃声、
> 进系统通话记录。**先把通话做通，再考虑要不要这一层。**

---

## 先把预期说清楚（不然你会做错方向）

**CallKit 给的是"系统级来电界面"，它不负责通话内容。**

它做的事：锁屏全屏来电界面、系统铃声、进系统通话记录、和真电话互斥。
它**不做**的事：把声音传过去。音频链路是你自己的。

很多人以为 CallKit = 实时语音通话，然后花大力气找"怎么让 CallKit 传声音"。
**它不传。** 你要自己录音、自己传、自己播。

---

## 链路长什么样

```
服务器                              手机
  │  ① VoIP 推送 (APNs)
  ├────────────────────────────────► PKPushRegistry 回调
  │                                     │ ② 立刻 reportNewIncomingCall
  │                                     ▼
  │                                  系统来电界面（锁屏全屏、响铃）
  │                                     │ ③ 用户接听
  │  ④ POST /api/call/answer            ▼
  ◄──────────────────────────────── CXAnswerCallAction
                                        │ ⑤ 自己配 audio session
                                        ▼
                                     录音 → 上传 → 转写 → 回复 → TTS 播放
```

---

## 十二堵墙

### 1. 🔴 VoIP token 永远拿不到，而且没有任何报错

**症状**：`PKPushRegistry` 的 `didUpdate pushCredentials` 回调**一次都不来**。
不报错、不崩溃、不警告。

**真相**：`UIBackgroundModes` 里的 `voip` 没进包。

而如果你用的是现在 Xcode 默认的 `GENERATE_INFOPLIST_FILE`，
写成 build setting **是无效的**：

```
INFOPLIST_KEY_UIBackgroundModes = "audio voip remote-notification"   ← 被静默丢掉
```

`UIBackgroundModes` 不在 Xcode 认的那批 `INFOPLIST_KEY_*` 名单里。

**先去包里确认**：

```bash
plutil -p /path/to/YourApp.app/Info.plist | grep -i background
```

解法和那个"Info.plist 不能放同步文件夹组"的连带坑，见
[00 · 入门](../00-getting-started/README.md) 第三堵墙。

### 2. 🔴🔴 收到 VoIP 推送必须**当场**报来电，晚一点系统就吊销你的权限

iOS 13 起的死规矩：收到 VoIP 推送后，**必须在那个回调里同步调用
`reportNewIncomingCall`**。

- 晚了、或者干脆没报 → 系统**杀掉你的进程**
- 几次之后 → **吊销这个 app 的 VoIP 推送权限**

所以那个回调的第一件事就得是 report，别在前面塞任何网络请求、任何 `await`、
任何"先查一下这个来电是不是还有效"。**先把界面弹出来，再去想别的。**

被吊销之后的症状特别难查：**推送发出去了，Apple 返回 200，手机上什么都不发生。**

### 3. 🔴 VoIP token 和普通推送 token 是**两个完全不同的东西**

不是同一个 token 的两种用法，是两个 token。要分别注册、分别上报、分别入库。

拿普通 APNs token 去发 VoIP 推送 → 静默失败。

### 4. 🔴 VoIP 推送的 topic 要加 `.voip` 后缀

服务端发的时候：

- `apns-topic`: `com.yourname.app` **`.voip`** ← 后缀不能少
- `apns-push-type`: `voip`

**任何一样写错都是静默失败：Apple 照样返回 200，手机上什么都不会发生。**

这是这一篇里最贵的一条 —— 你会以为是手机的问题、是权限的问题、是网络的问题，
而服务端日志上是一片漂亮的 200。

### 5. 🔴 `AVAudioSession` 归 CallKit 管，别抢

**只 `setCategory`，不要自己 `setActive(true)`。**

系统会在 `provider(_:didActivate:)` 里把配好的 session 交给你。
抢着激活会跟系统打架，症状是**接起来没声音**。

### 6. 🔴 但也不能完全依赖 `didActivate`

上一条的例外，而且它们看起来矛盾：

`CXAnswerCallAction` 里要**在 `fulfill()` 之前**先把 audio session 配好
（苹果官方 Speakerbox 示例就是这个顺序）。

因为 VoIP 推送把 app 从后台拉起来的时候，**`didActivate` 那个回调不保证会来**。
完全依赖它的话，锁屏接起来是哑的。

**规矩：`setCategory` 自己做（在 `fulfill()` 之前），`setActive` 交给系统。**

### 7. 🔴🔴 单例上的状态没人清 = 一通全聋的电话

真事：静音标志位是单例上的一个属性，**没有任何人在通话开始时清它**。
某天试了一下静音键，那个 `true` 活到了第二天下午 ——
下一通电话接起来，音频处理的第一行 `if muted { return }`
把**波形和转写同时掐死**。

难查在哪：界面上那个划掉的麦克风图标就在屏幕上画着，
但没有人会把"这一通没声音"跟"上一通按过静音"联系起来。

> **通用规矩：单例上的每一位状态，都要问一句「下一次开始时谁负责清它」。**
> 跨会话残留的状态最阴。

### 8. 🔴🔴 通话记录消失 = 自己跟自己抢跑

挂断有两条路：系统来电界面上的挂断键，和你自己界面上的挂断键。

真事：自己界面那颗挂断键 `hangUp()` 里**先**把会话状态置成"结束"，
CallKit 的 `CXEndCallAction` 回调随后才到 —— 回调里用那个状态判断
"用户到底接没接过"，读到的已经是 `false`，于是走了**拒接**分支。
而服务端那条邀请已经是 `answered`，拒接也写不进去。
**两头都不写，聊天记录里干干净净，像这通电话从没发生过。**

> **通用规矩：跨模块的事实判据，不能读一个「界面也在写」的变量。**
> UI 为了手感一定会提前改状态，回调永远比它慢。
> 要另立一个只在真实事件发生时才写、且**不参与任何界面逻辑**的标志位。

### 9. 🔴 "我说完了"这类按钮，不能依赖那个正好坏掉的东西

如果你做的是"说一段 → 转写 → 回复"，多半会有个 VAD（自动判断说完没）。
然后你会加一个手动的「我说完了」按钮兜底。

**那个按钮不能去读 VAD 攒的缓冲。** VAD 一哑，按钮跟着哑，白装。

做法：另开一份**跟 VAD 完全无关、只要在收音就一直攒**的缓冲（比如 25 秒滚动）。
按钮优先用 VAD 的结果，不够就用这份。

还有：**按钮返回"缓冲里真的没声音"的时候，要当场告诉用户是麦克风的问题**，
而不是静静地什么都不做。

### 10. 音频缓冲要按帧分块存

滚动缓冲写成一根长数组的话，每帧 `removeFirst(2048)` 都是一次整体搬移 ——
在音频线程上会掉帧。存成 `[[Float]]`（帧的数组），丢就整块丢。

### 11. 🔴 别给 window / rootViewController.view 刷不透明色

这条不是 CallKit 独有，但我们是在接完电话之后撞上的：

为了消除某个转场白边，给 `rootViewController.view` 设了背景色。
结果**接完电话回到 app、换壁纸导致视图树重建** —— 只要 SwiftUI 内容有一瞬间
没画出来，露出的就是那一整块纯色。壁纸是黑的，看起来就是**整个屏幕黑掉**。

> **教训：给系统级容器刷不透明色，等于给"内容没画出来"的每一帧配了一块幕布。**
> 平时看不见，一出问题就是满屏。

### 12. 🔴🔴 `mode: .voiceChat` 不等于回声消除真的开了

**症状**：扬声器正在播放对方的 TTS，麦克风又把那段声音原样录回来。
转写结果前半截是对方刚说过的话，后半截才是用户真正说的内容。
它看起来像消息复读，其实是**声学回声污染了输入**。

我们一开始已经写了：

```swift
try session.setCategory(.playAndRecord, mode: .voiceChat)
```

看起来应该有 AEC（Acoustic Echo Cancellation）了，实际没有。
这只是 audio session 的模式；如果你用 `AVAudioEngine` 自己收音，
还要给 `inputNode` 明确打开 voice processing：

Apple 也把它单独做成了一个会抛错的开关：
[`setVoiceProcessingEnabled(_:)`](https://developer.apple.com/documentation/avfaudio/avaudioionode/setvoiceprocessingenabled(_:))。

```swift
let input = engine.inputNode

do {
    try input.setVoiceProcessingEnabled(true)
    print("voice processing:", input.isVoiceProcessingEnabled)
} catch {
    print("voice processing failed:", error)
}

// 必须在打开 voice processing 之后再取格式。
let format = input.outputFormat(forBus: 0)
```

两个顺序不能反：

1. **先** `setVoiceProcessingEnabled(true)`；
2. **再** `outputFormat(forBus:)` 和安装 tap。

打开 voice processing 会改变输入格式。先拿旧格式再开，后面的 tap 仍可能用着错误格式。

也不要写成 `try?`。某些蓝牙或特殊音频路由可能失败；把错误吞掉之后，
界面照常通话、录音照常跑，你只会再次得到一份混着回放声的转写。

#### 怎么算真的验过

不能只看配置代码，也不能只看 `isVoiceProcessingEnabled == true`。要两份证据同时成立：

1. 设备上报**实际输出路由**和 `isVoiceProcessingEnabled`；
2. 在扬声器播放一段清楚可辨的 TTS，再检查随后落库的用户转写，确认没有混入那段回放。

我们在 2026-10-14 用 Speaker 路由通过了这两项：系统报告 voice processing 已开，
同一通电话里的用户转写也没有收回扬声器正在播放的内容。
**蓝牙等其他路由没有因此自动通过**，每种路由都要重新看这两份证据。

顺带一个反直觉结果：AEC 开好以后，用户反而更容易在 TTS 播放时插话。
它削掉的是扬声器回放，不是用户自己的声音；比“播放时把录音阈值抬高”更不容易误伤插话。

---

## 顺带一条产品经验

来电有 CallKit 之后，**把你自己那套"补响通知"关掉**。

原来没有系统来电界面时，靠的是每 2 秒发一条通知、最多 10 条来模拟铃声。
iOS 不认 tag 替换，所以通知中心会堆一整串。
有了 CallKit，系统铃声自己会响，那一串补响纯属噪音。

**但要留自动降级**：VoIP 推送没成功（app 卸了、token 失效）时，
才回退到通知那一路。判断依据是发送结果，不是"我猜 ta 装了没"。
