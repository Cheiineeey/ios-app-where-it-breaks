<!-- SPDX-License-Identifier: CC-BY-NC-4.0 -->

# 06 · 让角色真的动起来

把一组透明 PNG 做成 **OpenType SVG 彩色字体**，再借系统计时文本在灵动岛和桌面小组件里播：
我们在自己的 app 真机跑到过**灵动岛 4 fps、桌面小组件 8 fps**。

> 多层计时器 + 闪烁遮罩的办法来自
> [Bryce Bostwick 的 WidgetAnimation](https://github.com/brycebostwick/WidgetAnimation)（MIT）。
> 这一章在他的公开做法上补了彩色 SVG 字形、真机偏移、两种叠层、体积控制和故障取证。

![三个自制动作的示例帧](frames/preview.png)

示例是一团用代码画出来的小果冻：`idle`、`happy`、`sleep` 各 12 帧，透明底、四种颜色。
它只用来证明整条链会动、会显示彩色；换角色不需要改 Swift。

## 状态：哪些跑过，哪些还没有

| 项目 | 状态 |
|---|---|
| OpenType `SVG ` 彩色字形 + 秒数连字 | ✅ **2026-11-09，在我们自己的 app 真机跑通** |
| 灵动岛 4 fps、桌面小组件 8 fps | ✅ **2026-11-29 用本章的示例帧和 `Swift/` 在 iPhone 真机跑通**（接在 01 工程里） |
| `STEPS.md` 的十一堵墙 | ✅ **来自自用 app 的真机现象与实际约束**；只有下面的 `overlap` 例外 |
| 本章示例帧、1/4/8 fps 字体生成、离线结构检查 | ✅ **本仓库命令跑通** |
| `Swift/` 五个文件 | ✅ **iPhoneOS application-extension typecheck 通过** |
| 01 工程默认接好这套示例 | ✅ **灵动岛 idle / happy / sleep、桌面 idle 真机看过在动**；⚠️ 桌面上 happy / sleep 还没看过 |
| `exclusive` 的 `overlap = 1/30` 秒 | ⚠️ **还没有真机验证**；它是针对偶发空帧的待验缓冲 |

上面的 ⚠️ 不会因为“能编译”就改成“跑通了”。

## 五分钟路径

需要 Python 3、Pillow 和 fontTools。建议把依赖关在这一章自己的虚拟环境里：

```bash
cd 06-animated-character
python3 -m venv .venv
.venv/bin/python -m pip install Pillow fonttools

.venv/bin/python -I tools/make_sample_frames.py
.venv/bin/python -I tools/framefont.py --fps 1 --frames frames --template third_party/WidgetAnimation/CatFont0-Regular.ttf --out fonts idle,happy,sleep
.venv/bin/python -I tools/framefont.py --fps 4 --frames frames --template third_party/WidgetAnimation/CatFont0-Regular.ttf --out fonts idle,happy,sleep
.venv/bin/python -I tools/framefont.py --fps 8 --frames frames --template third_party/WidgetAnimation/CatFont0-Regular.ttf --out fonts idle,happy,sleep
.venv/bin/python -I tools/check_fonts.py
```

**只想先看它动：**不用跑上面这些。01 工程已经接好了这套示例（`01-live-activity/Widget/Animation/`），
打开 01、装到真机，点「让它待在灵动岛上」就能看到。

换成你自己的帧：生成字体后替换 `01-live-activity/Widget/Animation/` 里的 ttf；
动作名变了就同步改 `PetAction.swift`。完整的 Xcode 接线写在 [STEPS.md](STEPS.md)。

## 换成你自己的角色

1. 把 PNG 放进 `frames/`，透明底、同一动作同一画布大小。
2. 命名为 `{动作}_{两位序号}.png`，例如 `wave_00.png`、`wave_01.png`。
3. 把命令最后的动作列表换成你的：

```bash
.venv/bin/python -I tools/framefont.py --fps 8 --frames frames --template third_party/WidgetAnimation/CatFont0-Regular.ttf --out fonts idle,wave,sleep
```

默认会做一次紧凑帧筛选：和上一张保留帧相比，像素差不到本动作最大相邻差的 45% 就跳过。
如果你要逐帧保留，加 `--all-frames`。生成的**文件名就是 PostScript 名**，不要再手动改文件名。

## Swift 怎么放

灵动岛用 4 fps、黑底盖住透明帧下方的旧层：

```swift
ZStack {
    Image("Pet") // 字体没注册上时的静态保底
    FrameAnimation(
        family: "Frame", action: "happy", fps: 4, size: 42,
        exclusive: false, loose: false, bg: .black
    )
}
```

桌面小组件背景不一定是黑的，用 `exclusive` 让每层只露自己的时间片，并放宽裁切：

```swift
FrameAnimation(
    family: "Frame", action: "idle", fps: 8, size: 72,
    exclusive: true, loose: true
)
```

需要省资源的地方用一个字体、一个计时器：

```swift
FrameAnimation1(family: "Frame", action: "sleep", size: 42)
```

小组件走不走高帧率要像上面这样**显式传**，不要按格子高度猜。

## 它为什么会动

WidgetKit / ActivityKit 里你的 `Timer`、`TimelineView`、`repeatForever` 都不会持续跑。
系统会自己刷新的东西里，`Text(date, style: .timer)` 最有用：它每秒换一次末尾两位秒数。

1. **帧进字体的 `SVG ` 表。** PNG 先转成合并过的彩色 SVG 矩形，再放进字形。
   我们试过的 `sbix`、`COLR`、`glyf` 在目标真机链路里都是空白；`SVG ` 能显示彩色。
2. **连字只吃两位秒数。** `00`、`01`……换成帧字形；数字、空格和冒号有宽度但没有轮廓，冒号不参与连字。
3. **快于 1 fps 靠叠层。** `f` fps 生成 `2f` 个字体，字体 `i` 装第 `i`、`i+2f`、`i+4f`……帧；
   `2f` 个计时器依次错开 `1/f` 秒，再由一秒亮、一秒灭的遮罩轮流放行。
4. **最后一个字始终靠右。** `0:09` 变 `0:10` 时文本会变宽，所以先给九格宽，再把最后一格贴到右边；
   这比依赖固定左移在真机和 Mac 两边都稳。
5. **灵动岛用上层盖下层。** 旧层还在，系统偶尔晚刷只会多停一帧；透明帧会重影，所以岛上垫黑。
6. **桌面用 exclusive。** “自己的闪烁”再与“下一层闪烁的反相”取交集，每层只亮 `1/f` 秒；
   任意背景都不需要实底，代价是两道闸同时翻时可能偶发空一下。
7. **30 秒必须接回整数遍。** `L = 2f`；生成器用 `reps = round(15L/n)` 均匀重采样，避免整圈接头突然跳回第一帧。
8. **每个动作共用所有帧的并集外框。** 裁空白后撑满 em，但保留真机偏移需要的边；同一动作不逐帧裁，所以不会抖。

模板的 60 条两位秒数规则落到 15 个连字目标字形，每个目标维持两秒；叠层把这两秒切成 `2f` 个时间片。

## 目录

```text
frames/      自制示例 PNG 与预览图
fonts/       已生成的 1/4/8 fps 示例字体
tools/       画帧、生成字体、离线检查
Swift/       可拖进 widget target 的五个文件
third_party/ WidgetAnimation 模板、遮罩字体与 MIT LICENSE
```

## License

- `Swift/`、`tools/`：本仓库的 [PolyForm Noncommercial 1.0.0](../LICENSE)。
- `README.md`、`STEPS.md`、`frames/` 和 `Frame*` 字体里的示例角色内容：
  [CC BY-NC 4.0](../LICENSE-CONTENT)；字体中来自模板的部分仍保留原 MIT 条款。
- `third_party/WidgetAnimation/`：Bryce Bostwick 的 MIT 许可，见该目录的 `LICENSE`。

商业使用须另行取得书面授权；完整口径见 [LICENSING.md](../LICENSING.md)。
