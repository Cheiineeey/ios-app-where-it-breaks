<!-- SPDX-License-Identifier: CC-BY-NC-4.0 -->

# 07 · 看得见，为什么按不动（SwiftUI 命中区与手势）

按钮画在那儿，不等于手指落在它身上。

SwiftUI 同时维护两棵很容易被混在一起的东西：**你看见的渲染结果**，以及
**系统拿来分发触摸的命中树**。背景可以被裁掉但仍然盖住半页；页面可以视觉上缩回去了，
命中位置却还停在变形后的坐标；一个什么都不做的手势，也仍然是一个会抢触摸的手势。

这一篇没有配套工程。下面的七堵墙和取证法，来自同一批真机与模拟器故障：
几个开关按不动、往下滑直接退出、长按菜单卡一下、预览变成贯穿整屏的窄条。

## 状态：哪些在哪里验过

| 项目 | 状态 |
|---|---|
| 溢出背景图吞命中区、zoom 下拉关闭、手势状态卡半路 | ✅ **真机复现并修复** |
| 父手势抢子 Button；整行单 Button 的替代写法 | ✅ **模拟器真实点击并核对持久化结果** |
| 实时玻璃的 context menu 卡顿、preview 宽度丢失 | ✅ **真机现象复现，替代 preview 验过** |
| 位置差分、global frame、window 触摸旁听 | ✅ **用于锁定上述根因** |
| 附：UITableView 里 SwiftUI 格子吃安全区、行高忽高忽矮 | ✅ **真机复现并修复**（逐行打点锁定） |
| `System Events click at` | ❌ **不作为证据**；它会受 AX 树和窗口焦点影响 |

这篇最重要的不是七个修法，是：**几个控件同时失灵时，先找它们共同的祖先和共同的位置，
不要先改每颗按钮。**

---

## 七堵墙

### 1. 🔴🔴 装饰背景图看不见了，命中区还盖着半页

**症状**：页面上方几个按钮都按不动，往下滚之后，同一个按钮到了屏幕下方又能按。
按钮代码没有变，只有它所在的 y 坐标变了。

真凶是一张放在顶部预览里的竖图：

```swift
Image(uiImage: image)
    .resizable()
    .scaledToFill()
```

`scaledToFill` 为了填满横向框，把图片自己的布局尺寸撑到了七八百点高。
画面看起来已经被圆角裁在小卡片里，但那张透明的“触摸毯子”仍然向下盖着滚动内容。

**`clipShape` / `clipped()` 裁的是像素，不保证替你裁掉命中区。**

装饰背景的安全写法是让一个固定尺寸的容器说了算，并明确关掉命中：

```swift
.background {
    Color.clear
        .overlay {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        }
        .clipped()
        .allowsHitTesting(false)
}
```

`Color.clear` 锁住布局尺寸，`clipped()` 只管画面，`allowsHitTesting(false)` 才真正告诉系统：
**这块东西只是装饰，永远没有资格接住手指。**

### 2. 🔴 空实现不等于没有手势

为了让开关“整行都能按”，很容易在公共行组件外面加：

```swift
.onTapGesture {
    guard let binding else { return }
    binding.wrappedValue.toggle()
}
```

没有 binding 时闭包会立刻 return，但手势识别器已经装上去了。
如果这行外面还有 `NavigationLink`，或者里面本来就有 `Button` / `Toggle`，
父手势会和子控件抢；我们实际撞到的是**两边都不响应**。

两条规矩：

1. 需要手势和不需要手势时，必须是两棵不同的视图，而不是同一个空闭包；
2. 一个点击目标只留一个负责人。

整行可点时，把整行本身做成一个 `Button`，里面的开关只负责画：

```swift
Button {
    value.toggle()
} label: {
    HStack {
        Text(title)
        Spacer()
        ToggleDrawing(isOn: value)
            .allowsHitTesting(false)
    }
    .contentShape(Rectangle())
}
```

`contentShape` 能扩大**这个 Button 自己**的命中形状；它救不了上面另有一张图挡着的情况。

### 3. 🔴 手势取消不走 `onEnded`，页面会永远卡在半次变形里

有个边缘返回手势用 `@State progress` 记录拖动进度：

```swift
.scaleEffect(1 - progress * 0.12, anchor: .bottomTrailing)
.offset(x: progress * 18)
```

手指移出区域、ScrollView 中途抢走触摸、系统打断手势时，`onEnded` 不一定执行。
于是 `progress` 永远停在 0.3：页面看起来缩着、偏着，命中位置也跟画面错开。

这类“只活在当前手势期间”的值要用 `@GestureState`：

```swift
@GestureState private var progress: CGFloat = 0
```

手势正常结束或被取消，它都会自动回初始值。
需要完成转场时，把最终值另存成一次性的 frozen 状态，不要让临时 progress 兼任页面状态。

我们那次“上面几个按钮坏、下面的正常”，真因就是整页以右下角为锚点卡在半次 transform：
离锚点越远，视觉位置和命中位置偏得越多。按钮本身从头到尾都没坏。

### 4. 🔴 zoom 转场是连续可交互的，会跟竖向滚动抢

iOS 18 的 `.navigationTransition(.zoom(...))` 不只负责播放一段动画。
Apple 把 zoom 定义为
[连续可交互的转场](https://developer.apple.com/videos/play/wwdc2024/10145/?time=586)，
用户可以抓住并拖动它。在我们真机所用的 presentation 形态里，
从页面正中向下拖会把整个 cover 缩回来源视图。

如果里面是一张竖向 `ScrollView`，滚到顶部后继续往下拉，手势就可能被 zoom 接走。
用户以为自己在滚页面，结果整个功能退回桌面。

不需要这条系统交互时：

```swift
.interactiveDismissDisabled()
```

这不会自动删掉你自己的返回键或边缘右滑；分别验证那些明确出口仍然能用。
不要看到“下滑退出”就先改自定义返回手势，我们用从屏幕正中纯竖拖的取证，才排除了左边缘手势。

### 5. 🔴 `path.isEmpty` 不等于“当前就在根页面”

如果 `NavigationStack(path:)` 的 path 只装某一类页面，但另一些子页用普通 `NavigationLink` 进入，
进入那些子页时 path 仍然是空的。

拿 `path.isEmpty` 当“是否允许把整个模块滑走”的判断，就会出现：人在设置子页里，
模块级退出手势却仍然开着，一滑把整块功能收掉。

做法是让所有路由都进同一份导航状态，或者为那些不在 path 里的子页维护明确的 `inSubPage`。
**一个数组能代表栈深度的前提，是所有入栈路径都写它。**

### 6. 🔴 长按菜单卡一下，是系统在给实时玻璃拍快照

`.contextMenu` 没有自定义 `preview:` 时，SwiftUI 会把被按住的视图离屏渲染成浮起预览。
如果气泡背后是 `.glassEffect`、`.ultraThinMaterial` 再加阴影，
按下到菜单弹出之间那一下卡顿，就是系统在烤这张实时效果图。

给一张内容和排版一致、但去掉模糊和阴影的便宜 preview：

```swift
.contextMenu {
    actions
} preview: {
    FlatBubble(content: content) // 同样的文字与 padding，不画 glass / shadow
}
```

菜单本来就浮在虚化背景上，preview 少一层实时材质通常看不出来；触感却会直接变快。

### 7. 🔴 `preview:` 是另一棵树，不继承调用点外面的尺寸

我们给长消息加了扁平 preview 后，真机上浮起来的不是气泡，
而是一条横贯屏幕、两端还被切掉的窄条。

气泡的限宽 `.frame(maxWidth: …)` 写在 `.contextMenu` 外面；
`preview:` 闭包会重新画一棵树，拿不到调用点后面那些 modifier。

所以宽度要在 preview 内再说一遍：

```swift
} preview: {
    FlatBubble(content: content)
        .frame(maxWidth: bubbleMaxWidth, alignment: .leading)
}
```

同一形状也会出现在 `.draggable`、拖放预览等“另画一份”的 API 上：
**内容可以复用，外部布局不会自动继承。**

---

## 真正管用的取证顺序

### 1. 先做位置差分，不改代码

让同一个控件出现在两个不同 y 坐标再点：一个位置坏、另一个位置好，
控件实现就不是第一嫌疑人；去找覆盖层、safe-area inset 和祖先 transform。

### 2. 让控件报告 global frame

```swift
.background {
    GeometryReader { proxy in
        Color.clear
            .onAppear {
                print(proxy.frame(in: .global))
            }
    }
}
```

把真实触摸坐标和 frame 对起来，先分“没有点中”还是“点中了、action 没执行”。

### 3. 需要旁听时，在 window 层看，不要抢

用 `UITapGestureRecognizer`，设 `cancelsTouchesInView = false`，
delegate 允许 simultaneous recognition。它只记录坐标，不取消原有触摸。

在 ZStack 最底下垫 `Color.clear.onTapGesture` 没用：ScrollView 内容在它上面，
触摸根本到不了那层。

### 4. 一次构建摆多个变体

把纯文字 Button、有无 `contentShape`、公共行组件等变体同时放在一张调试卡里。
四种一起坏，立刻排除“四种控件实现都恰好写错”这条路；不要每次构建只换一个猜想。

### 5. 先试零成本状态变化

移除背景图偏好、关闭转场、临时关掉一个 overlay，比改公共组件更有信息量。
我们删除背景图设置后，四个开关同时恢复，才锁定那张不可见的图。

---

## 模拟器里怎样做“真的点了一下”

AX 能直接点到元素时很好用，但坐标点击要小心：Simulator 窗口左边可能有工具栏，
窗口坐标不等于设备屏幕坐标。读取承载设备画面的 content group 的 position / size，
再按逻辑分辨率换算。

`System Events` 的 `click at` 依赖那个位置上正好存在 AX 元素；AX 树没准备好时会失败，
甚至把点击送给后面的 app。需要验证真实位置触摸时，用 CGEvent 发
`mouseMoved → leftMouseDown → leftMouseDragged → leftMouseUp`。

还有一条很笨但真实：窗口刚被激活的第一下可能只负责把 Simulator 置前，
被系统吃掉。先点一次空白处热身，再开始记录样本。

日志用 `NSLog` 配合：

```bash
xcrun simctl spawn booted log stream \
  --predicate 'eventMessage CONTAINS "你的调试标签"'
```

别在拖动的每一帧写 UserDefaults；探针本身会制造卡顿，最后你测到的是探针。

## 最后一条规矩

一次“几个按钮按不动”，我们曾连续改了八个构建，其中三个制造了新的手势故障，
因为一直盯着按钮，没看整张截图里页面其实已经缩小并偏到一边。

**没复现之前不要修。共同失灵先查共同祖先，位置相关先查覆盖层，整页歪了先查 transform。**
这三句比给每个 Button 再套一层 `contentShape` 值钱。

## 附：按得动，但行高在跳（UITableView + SwiftUI 格子）

这一条不是命中区，是同一套取证法顺手抓到的排版问题，先放在这里。

**症状**：聊天列表用 `UITableView` + `UIHostingConfiguration` 做格子。往上滑，
行与行之间突然空出一大截，或者两条消息叠在一起；弹一下键盘、整表重排之后又好了。

**原因**：行贴着屏幕上沿或下沿时，系统把刘海区和 Home 条的安全区算到了**这一格**头上，
`cell.safeAreaInsets` 变成非零；`UIHostingConfiguration` 照着这个值给 SwiftUI 内容垫边，
同一条消息在屏幕边上高、在中间矮。表按第一次量到的高度排，滑动时就对不上了。

**修法**：安全区由表自己管，格子不要。

```swift
final class HostingCell: UITableViewCell {
    // 停靠位由表管；格子拿到的安全区一律当 0
    override var safeAreaInsets: UIEdgeInsets { .zero }

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        insetsLayoutMarginsFromSafeArea = false
        contentView.insetsLayoutMarginsFromSafeArea = false
    }

    required init?(coder: NSCoder) { fatalError() }
}

// 表本身：
tableView.contentInsetAdjustmentBehavior = .never

// 格子里的 SwiftUI 内容：
cell.contentConfiguration = UIHostingConfiguration {
    MessageRow(message)
        .ignoresSafeArea(.container)
}
```

**怎么找到的**：每一行同时记两个数，格子实际高度和
`systemLayoutSizeFitting` 量出来的应有高度，一次性 dump 出来。
几百行里差值只出现两种：**34 和 62**，正好是 Home 条和刘海区的高度。

> **差值恰好等于某个系统常数时，先想安全区。**
> 这比盯着截图猜「是不是气泡算错了」快得多：我们按截图猜了四轮，打点之后一次就对上了。

同一张 dump 后来还抓到另一种形状：内容异步撑开（图片、卡片先出空壳再加载）后，
表不会自己重新量行高。那一条的修法还没在真机验完，验过再补。

## License

本文档采用 [CC BY-NC 4.0](../LICENSE-CONTENT)。
商业使用须另行取得书面授权；完整口径见 [LICENSING.md](../LICENSING.md)。
