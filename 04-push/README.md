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

## 九堵墙

### 1. SwiftUI 里拿 device token 只有一个入口

SwiftUI 没有 `AppDelegate`，但 device token 只从 `AppDelegate` 的回调来。
唯一的桥是 `@UIApplicationDelegateAdaptor`。

### 2. 🔴 token 会变，所以每次启动都要上报

重装、从备份恢复、系统升级 —— device token 都会变。

**别只在"第一次授权时"上报。** 每次启动都报一次，服务端按 token 做主键 upsert。
省下来的那点流量，换来的是"有时候收不到推送"。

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

---

## 顺带：VoIP 推送是另一套

来电那种"锁屏全屏弹出来"的推送走的是 **PushKit**，
token 跟这里的 device token **完全是两个东西**，
topic 要加 `.voip` 后缀，`apns-push-type` 也不一样。

见 [02 · 打电话](../02-calls/README.md)。
