# 04 · 推送：让服务器能主动找到这台手机（APNs）

**这一篇没有配套代码** —— 推送必然涉及一台服务器和一个只能你自己去拿的密钥。

> ⚠️ 需要**付费开发者账号**（99 美元/年）。这是免费账号真正的分界线：
> **"服务器主动找上手机"这件事，苹果要认得你是谁。**
>
> 💡 **先别急着掏钱 —— 有一条不用账号的路。**
> iOS 16.4 起支持 **Web Push**：一个 PWA（添加到主屏幕的网页）就能收到
> 锁屏横幅、通知中心、声音震动，**不需要 APNs 证书、不需要上架**。
> 做法见 [**ios-web-push**](https://github.com/Cheiineeey/ios-web-push)。
>
> 那这一篇还有什么用？**两件 Web Push 给不了的事**：
> ① **VoIP 推送**（锁屏全屏来电界面，见 [02-calls](../02-calls/)）；
> ② **实时活动的远程更新**（app 关着也能刷新灵动岛）。
> 只为了"发条通知"的话，走 Web Push 就够了。

---

## 先去拿那把钥匙（只能下载一次）

developer.apple.com → Certificates, Identifiers & Profiles → **Keys** → ＋
→ 勾 **Apple Push Notifications service (APNs)** → 下载 `.p8`

🔴 **那个 `.p8` 只能下载一次。** 关掉页面就再也拿不到了，只能作废重建。
下载完立刻找个地方存好，同时记下：

- **Key ID**（文件名里就有：`AuthKey_XXXXXXXXXX.p8`）
- **Team ID**（开发者账号页面右上角）
- **Bundle ID**

建 key 的时候有两个下拉，**存了不能改**：

- **Environment 选「Sandbox & Production」** —— 只选 Sandbox 的话，
  将来走 TestFlight 或上架就得重建一把
- Key Restriction 按需要，不确定就选不限制

---

## 链路

```
app 启动
  │ ① 要通知权限
  │ ② registerForRemoteNotifications()
  ▼
系统回调给你一个 device token
  │ ③ POST 给你自己的服务器，入库
  ▼
服务器要发消息时：用 .p8 签一个 JWT → HTTP/2 打给 Apple → Apple 送到手机
```

---

## 十二堵墙

### 1. SwiftUI 里拿 device token 只有一个入口

SwiftUI 没有 `AppDelegate`，但 device token 只从 `AppDelegate` 的回调来。
唯一的桥是 `@UIApplicationDelegateAdaptor`。

### 2. 🔴 token 会变，所以每次启动都要上报

重装、从备份恢复、系统升级 —— device token 都会变。

**别只在"第一次授权时"上报。** 每次启动都报一次，服务端按 token 做主键 upsert。
省下来的那点流量，换来的是"有时候收不到推送"。
Apple 的当前文档也是这个口径：
[每次 app 启动都重新向 APNs 注册并取得 token](https://developer.apple.com/documentation/usernotifications/registering-your-app-with-apns)。

### 3. 🔴🔴 沙盒和生产是**两台不同的服务器**

Xcode 直接装到手机上的 app，拿到的是 **sandbox** token。
把它发到生产环境的 APNs → **400 BadDeviceToken**。

- 开发（Xcode 直装）：`api.sandbox.push.apple.com`
- TestFlight / App Store：`api.push.apple.com`

**同一台手机、同一个 app，换个安装方式 token 就换一套。**

**做法**：token 入库时带上 `environment` 字段，发送时照着选 host。
不要在代码里写死一个。

### 4. JWT 要缓存，但别缓存太久

APNs 用 ES256 签的 JWT 鉴权。两条约束：

- Apple 要求**至少 20 分钟**才能换一个新的，换太勤会 **429**
- 但也不能永久用

我们缓存 45 分钟，实测稳定。

### 5. 🔴 该删 token 的时候要删，但**别看状态码，要看 `reason`**

APNs 的错误响应体里有一个 `reason` 字段，**那才是判断依据**。
`400` 底下塞了一大堆完全不同的原因：topic 写错、payload 太大、
请求头不对、路径不对……**这些跟 token 有没有失效毫无关系**，
一律删 token 只会把好端端的设备删掉。

完整状态码与 `reason` 表见 Apple 的
[APNs 响应文档](https://developer.apple.com/documentation/usernotifications/handling-notification-responses-from-apns)。

| reason | 什么意思 | 该怎么办 |
|---|---|---|
| `Unregistered`（410） | 用户卸载了 | **删** |
| `ExpiredToken` | token 对这个 topic 失效了 | **删** |
| `BadDeviceToken` | token 跟当前环境对不上 | **先查是不是把 sandbox token 发到生产了**（见坑 3）—— 那种情况 token 本身是好的 |
| 其他 400 | 你的请求写错了 | 改代码，别动 token |

不该删的删了，用户就再也收不到推送，而且你无从发现 ——
ta 只会觉得"这 app 的通知时好时坏"。

### 6. 🔴 推送失败**永远不能反过来搞崩调用方**

推送是"附加动作"，不是主流程。

真事：某个主推送接口里先发 Web Push、再发 APNs。
Web Push 那一路因为订阅失效抛了异常 —— **后面的 APNs 就整个没执行**。
症状是"网页端有时候能收到，app 端一直收不到"，而两边代码看起来都没问题。

**两条规矩**：
- 推送模块**永远不抛异常**，内部消化完，最多返回一个成功与否
- 多路推送时，**把最重要的那一路放最前面**（顺序即优先级）

### 7. 前台也要弹横幅

默认情况下，app 在前台时推送**不显示**。

但很多场景恰恰是"用户开着 app 在等这条消息"。
在 `userNotificationCenter(_:willPresent:)` 里返回 `.banner`（和 `.sound`）。

### 8. ✅ `aps-environment` 会自动签

跟 WeatherKit、HealthKit background-delivery 一样，
`-allowProvisioningUpdates` 会自动把 App ID 的 Push capability 开好。
不用去开发者后台手动点。

（验证：`codesign -d --entitlements - YourApp.app`。）

### 9. 🔴 "明明人在网页，手机还是响了" = 两个数字对不上

这条不是 APNs 的坑，是所有推送系统都会撞的：

判断"用户在不在线、要不要推"的时候，**写入活跃时间的地方和读取的地方
必须是同一个口径**。一个写的是 UTC 秒、一个读的是本地毫秒，
或者一个写"最后请求时间"、一个读"最后心跳时间" ——
结果就是明明人在，还是给 ta 推了。

**做法**：活跃判定收敛成一个函数，只有它能读那个时间戳。

还有一个更笨、也更常见的版本：客户端每 25 秒报一次 presence，
服务端却在 20 秒没收到时就判离线。两次心跳之间**必然**有 5 秒窗口会误推。
心跳间隔必须明显短于离线阈值；我们最后用 15 秒心跳、45 秒阈值，留三倍余量。

### 10. 🔴🔴 APNs 返回 200，只代表 Apple 接受了请求

**它不代表**：手机展示了通知、app 被唤醒、业务代码执行了、数据已经落库。
Apple 把 `200` 定义为这次 APNs 请求成功；后续投递本身仍是
[尽力而为](https://developer.apple.com/documentation/usernotifications/sending-notification-requests-to-apns)。

我们第一条普通推送就是这样：服务器拿到 200 和 `apns-id`，手机却什么都没显示。
当时通知权限弹窗刚出现，用户还没点允许；请求在服务端完全成功，设备端直接不展示。

所以推送链路要拆开留证：

```text
服务器准备发送
  → APNs 接受（status + reason + apns-id）
  → 设备收到
  → app handler 开始
  → 业务动作完成 / 落库
```

前两层能从服务端得到；如果后面两层对你很重要，就让 app 用同一个业务 ID 回报
`received` / `handled`。**不要拿一个 200 替四层宣布成功。**

### 11. 🔴 通知权限会变，token 表里也要记授权状态

用户可以在第一次弹窗拒绝，也可以几天后去系统设置关闭通知。
device token 还在、APNs 仍可能接受请求，但用户看不到横幅。

每次启动或回前台时读取：

```swift
UNUserNotificationCenter.current().getNotificationSettings { settings in
    print(settings.authorizationStatus)
}
```

把 `authorizationStatus` 和 token 一起上报。上报去重不能只看 token：
同一个 token 从 `.authorized` 变成 `.denied`，也是一次必须写进服务器的新状态。

这样“Apple 接受但用户没看到”时，服务端至少能区分：

- 权限已关；
- app 在前台但 `willPresent` 没返回 banner；
- 请求是静默推送，本来就没有界面；
- 权限正常，问题在设备接收或业务 handler。

### 12. 🔴 静默推送是尽力而为，不是远程执行按钮

静默推送的正确形状：

```text
apns-push-type: background
apns-priority: 5
payload: {"aps":{"content-available":1}}
```

不要带 `alert`、`sound`、`badge`。普通通知的 `priority: 10` 也不能照搬到 background。

即使 APNs 返回 200，iOS 仍然可以因为后台预算、电量、使用习惯而不唤醒 app；
用户手动强制退出 app 后，更不能指望静默推送把它拉回来。
这不是经验猜测：Apple 明确写着后台通知优先级低、不保证送达，
[app 被强制退出后也不会靠它重新启动](https://developer.apple.com/documentation/usernotifications/pushing-background-updates-to-your-app)。

我们用它补 HealthKit 上传时，真机发了 4 次，只观察到 1 次 app 在后台自己上传。
所以它适合“有机会就刷新”，不适合“服务器现在按一下，手机必须执行”。
那次完整证据和 HealthKit 锁屏边界写在 [03 · 权限与健康](../03-permissions/README.md#15--静默推送能补一拍但不是可靠的健康同步通道)。

---

## 顺带：VoIP 推送是另一套

来电那种"锁屏全屏弹出来"的推送走的是 **PushKit**，
token 跟这里的 device token **完全是两个东西**，
topic 要加 `.voip` 后缀，`apns-push-type` 也不一样。

见 [02 · 打电话](../02-calls/README.md)。
