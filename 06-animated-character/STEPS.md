<!-- SPDX-License-Identifier: CC-BY-NC-4.0 -->

# 06 · 接入步骤与十一堵墙

这份是给 AI / 要照着做的人看的。先跑生成器和离线检查，再碰 Xcode；
不要先把几十个字体拖进去，最后才发现帧名少了一张。

## 一、生成你自己的帧和字体

### 1. 准备帧

每个动作至少两张 PNG，透明底、同一画布大小，命名 `{动作}_{两位序号}.png`：

```text
frames/
  idle_00.png
  idle_01.png
  happy_00.png
  happy_01.png
```

不要逐帧裁紧。生成器会先取**同一动作所有帧的并集外框**，再统一缩放；
否则角色会随着每张图的外框左右跳。

仓库里的示例帧可以重新生成：

```bash
python3 -I tools/make_sample_frames.py
```

### 2. 生成 1 / 4 / 8 fps 字体

```bash
python3 -I tools/framefont.py --fps 1 --frames frames --template third_party/WidgetAnimation/CatFont0-Regular.ttf --out fonts idle,happy,sleep
python3 -I tools/framefont.py --fps 4 --frames frames --template third_party/WidgetAnimation/CatFont0-Regular.ttf --out fonts idle,happy,sleep
python3 -I tools/framefont.py --fps 8 --frames frames --template third_party/WidgetAnimation/CatFont0-Regular.ttf --out fonts idle,happy,sleep
python3 -I tools/check_fonts.py
```

`check_fonts.py` 会查：

- 每个字体都有 `SVG ` 表；
- 两位秒数有 60 条规则，4/8 fps 的规则落到 15 个连字字形；
- 1/4/8 fps 的层数分别是 1、8、16；
- 文件名和 PostScript 名一致；
- 三个 4 fps 动作的字体总量仍低于 2 MiB，给观察到的约 2.5 MB 实时活动归档上限留余量。

### 3. 把文件加入 01 的 widget target

把下面这些拖进 `01-live-activity/FocusTimer.xcodeproj`：

- `Swift/` 下五个 `.swift`；
- `fonts/` 下你真的会用到的字体；
- `third_party/WidgetAnimation/Blink-Regular.otf`。

在 Xcode 的 File Inspector 里确认 **Target Membership 勾的是 FocusWidget**。
不要只勾 app target：实时活动的渲染进程看的是 widget extension 自己的 bundle。

`FrameFonts.ready` 会在扩展进程里手动注册字体；如果你还要依赖 `UIAppFonts` 自动注册，
Info.plist 里写的也必须是实际文件名。生成器已经让文件名 = PostScript 名。

## 二、换掉 01 的静态角色

> 01 工程**已经按下面这样接好了**（`Widget/Animation/`、`PetLiveActivity.swift`、`PetHomeWidget.swift`），
> 这一节可以直接对着代码看；接到你自己的工程时照抄。

### 4. 灵动岛：4 fps + 静态保底

在 `PetLiveActivity.swift` 里：用户放了自己的 `Pet` 图就用图；没放、字体也在，才播动画；
字体缺了退回原来的静态图标。

```swift
@ViewBuilder
private func animatedPet(_ size: CGFloat, mood: String) -> some View {
    let action = petAction(for: mood)   // 心情 → idle / happy / sleep
    if UIImage(named: "Pet") == nil,
       FrameFonts.ready("Frame4\(action.capitalized)0-Regular") {
        FrameAnimation(
            family: "Frame", action: action, fps: 4, size: size,
            exclusive: false, loose: false, bg: .black
        )
    } else {
        pet(size) // 原来的静态图 / 爪印
    }
}
```

别把静态图垫在动画下面：帧四周是透明的，垫底的图会从缝里透出来。

紧凑态和展开态都引用**同一套 4 fps 字体**。不要给两种形态各准备一套 8 fps；
ActivityKit 会把多个区域一起归档和渲染，屏幕上当时只露一块不等于其余块没有成本。

### 5. 桌面小组件：8 fps + exclusive

在 `PetHomeWidget.swift` 里显式选择高帧率：

```swift
FrameAnimation(
    family: "Frame", action: "idle", fps: 8, size: 72,
    exclusive: true, loose: true
)
```

`loose` 不裁最后一格，并把遮罩放大到 1.6 倍；这是给真机字形偏移留空间。
不要根据小组件高度猜该不该动画，调用处自己传 `fps` 和 `exclusive`。

### 6. 低成本位置：1 fps

不值得挂 8/16 层的地方用：

```swift
FrameAnimation1(family: "Frame", action: "sleep", size: 42)
```

它只有一个字体和一个计时器。1 fps 字体直接给 `00`–`59` 各写一条两位数字连字规则，冒号不参与。

### 7. 手表 Smart Stack 保留静帧

`.supplementalActivityFamilies([.small])` 的手表视图拿不到 iPhone app 的自定义字体，动画会空白。
给手表画一张打进归档的静帧 PNG，不要复用 `FrameAnimation`。

这个 modifier 要 iOS 18；`WidgetConfiguration` 的结果构建器里不能随手塞一个 `if #available`。
部署目标低于 iOS 18 时，把配置拆开或把最低版本提到 18，再决定是否加它。

## 三、十一堵墙

### 1. 🔴 灵动岛只挂一套叠层，而且先锁在 4 fps

**你会撞上什么：** 小态和展开态各挂一套 8 fps 时，岛跳出来一下就没了；
小态 8 fps、展开 4 fps 也可能让 widget 扩展被 jetsam 以 `per-process-limit` 杀掉。

**为什么：** 一套 8 fps 已经是 16 个字体、17 组计时文本/遮罩。动态岛的各区域不是四个互不相干的小程序。

**怎么办：** 紧凑态和展开态共用一套 4 fps 字体；桌面小组件再单独用 8 fps。
这种 jetsam 在 `systemCrashLogs` 里可能没有普通崩溃文件，要看第 11 条的统一日志。

### 2. 🔴 实时活动整体归档观察到约 2.5 MB 上限

**你会撞上什么：** 编译、请求都成功，但整张实时活动静默不显示；日志里有 `archiveTooLarge`。

**为什么：** ActivityKit 归档里用到的字体也算体积。我们真机那套 4 fps / 8 字体约 0.5–0.6 MB；
动作越多、SVG 越碎，越容易越线。

**怎么办：** 每次生成后跑 `check_fonts.py`；只把会用的动作字体放进 widget target。
本章三个 4 fps 动作合计约 0.75 MiB，但这不是让你把剩余空间也塞满的许可。

### 3. 🔴 真机上的计时字形会相对格子偏，Mac 量不出来

**你会撞上什么：** 角色左边或脚底少一截；垫底、裁切和遮罩跟角色对不上。

**为什么：** Mac `ImageRenderer` 画出的计时文本位置不能复现设备上的偏移。

**怎么办：** 字形四边留足余量；桌面开 `loose`，不裁格子并放大遮罩；不要靠一块精确贴边的底色修对齐。

### 4. 🔴 重影不是帧坏了，是多层同时可见

**你会撞上什么：** 尾巴、手或 `z` 同时出现两份。

**为什么：** “上层盖下层”模式会让旧层常亮；新帧周围透明，旧帧就从透明处透出来。

**怎么办：** 灵动岛背景固定黑，用 `bg: .black`；桌面背景不固定，用 `exclusive: true`。
`exclusive` 的两道遮罩交集让每层只露 `[i/f, (i+1)/f)`。

### 5. 🔴 `UIAppFonts` 不够，实时活动要手动注册

**你会撞上什么：** 主屏小组件会动，灵动岛和锁屏实时活动却空白或退回静态图。

**为什么：** 主屏的渲染进程可能照 Info.plist 注册字体，实时活动那条进程没有稳定照做。

**怎么办：** 先用 `UIFont(name:size:)` 查，找不到就从 widget bundle 取 URL，调用：

```swift
CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
```

`FrameFonts.ready` 已经这样做。字体文件必须属于 widget target。

### 6. 🔴 手表 Smart Stack 不带自定义字体

**你会撞上什么：** iPhone 上有角色，手表 `.small` 上是空白。

**为什么：** 手表那份归档没有拿到 app 自定义字体。

**怎么办：** 手表用静帧 PNG。PNG 画进归档能显示，自定义字体不要赌。

### 7. 🔴 “不动”先分是真没刷新，还是动作看不出来

**你会撞上什么：** 字体、计时器都正常，肉眼仍像一张静图。

**为什么：** 呼吸动作相邻帧只差几像素，1 fps 每秒走一小步，视觉上等于没动。

**怎么办：** 先换 `happy` 这种位移大的动作；录屏一分钟拆帧，或把相邻秒截图放大对比。
链路确认后再回去调动作。默认紧凑帧序也会跳过几乎没变的帧。

### 8. 🔴 高帧率必须由调用处显式决定

**你会撞上什么：** 某个小号桌面组件忽然退回静帧，另一个尺寸正常。

**为什么：** 用视图高度猜“这是桌面还是锁屏”时，设计一改尺寸就跨过门槛。

**怎么办：** 调用处显式传 `fps: 8` / `exclusive: true`；锁屏和 accessory 明确走静帧或 1 fps。

### 9. 🔴 30 秒一圈必须正好走整数遍

**你会撞上什么：** 平时都顺，固定每 30 秒突然跳回第一帧。

**为什么：** 模板是 15 个连字字形、每个维持两秒；动作帧数除不尽 `15L` 时，尾巴接不上头。

**怎么办：** 生成器用：

```text
reps = round(15L / n)
idx  = keep[(L·g + i) · reps · n // (15L) mod n]
```

这样一圈内均匀走完整数遍，再接回第一帧。

### 10. 🔴 `start()` 先 request 实时活动，再拉网络

**你会撞上什么：** 用户点开始后立刻划走 app，活动请求报 `Requester is not foreground`。

**为什么：** 你把网络请求放在 `Activity.request(...)` 前，等网络回来时 app 已经不在前台。

**怎么办：** 点击后先用本地状态 request 出活动，再异步拉网络；结果回来后 `activity.update()`。

### 11. 🔴 出怪事先取证，不要靠多装几版猜

普通崩溃列表看不到所有 widget jetsam。用你自己的设备标识和扩展名：

```bash
sudo log collect --device-udid <你的UDID> --last 15m --output ~/Desktop/island.logarchive
log show ~/Desktop/island.logarchive \
  --predicate 'process CONTAINS[c] "Widget" OR process == "liveactivitiesd" OR process == "chronod" OR eventMessage CONTAINS[c] "jetsam"'
```

重点找 `archiveTooLarge`、`per-process-limit`、字体注册失败和活动请求时间。
“偶尔闪一下”这种时间问题，录屏至少一分钟再逐帧量；一次肉眼没看见不是证据。

## 四、两种叠层的取舍

### 上层盖下层（灵动岛）

前半层常亮叠放，后半层整组再套反相闪烁。系统晚刷时最多多停一帧，不会整只消失；
透明区域会透旧层，所以需要与岛背景一致的实底。

### exclusive（桌面小组件）

第 `i` 层亮在 `[i/f, i/f+1)`；下一层“不亮”的区间等价于
`[(i+1)/f-1, (i+1)/f)`，两者交集正好是 `[i/f, (i+1)/f)`。
因此任何时刻理论上只有一层，不重影、不要底色。

两道计时器在同一瞬间翻时，系统若只晚刷其中一道，可能短暂没有层通过。
代码里的 `overlap = 1/30` 让相邻层多叠一点来兜这个空档，**但这一项尚未真机验证**；
看到重影先改回 0，看到空帧再小步增加，不要把它写成已解决。

## 五、验收清单

```bash
python3 -I tools/make_sample_frames.py
python3 -I tools/framefont.py --fps 1 --frames frames --template third_party/WidgetAnimation/CatFont0-Regular.ttf --out fonts idle,happy,sleep
python3 -I tools/framefont.py --fps 4 --frames frames --template third_party/WidgetAnimation/CatFont0-Regular.ttf --out fonts idle,happy,sleep
python3 -I tools/framefont.py --fps 8 --frames frames --template third_party/WidgetAnimation/CatFont0-Regular.ttf --out fonts idle,happy,sleep
python3 -I tools/check_fonts.py
```

再做三件事：

1. `xcrun swiftc -typecheck` 过 `Swift/*.swift`，目标是 iPhoneOS application extension；
2. 跑仓库根目录的隐私 grep，应该零输出；
3. 真机分别看灵动岛 4 fps、桌面 8 fps、静态保底和手表静帧。第 3 条没做完，就只写“能编译”，别写“跑通”。
