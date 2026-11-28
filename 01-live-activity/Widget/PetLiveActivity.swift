import ActivityKit
import SwiftUI
import WidgetKit

/// 桌宠的四种形态。
///
/// **这是整个工程里你最该改的一个文件** —— 换成你自己的角色，主要就动这儿。
struct PetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PetAttributes.self) { context in
            // ── 锁屏 / 通知中心 ──
            HStack(spacing: 14) {
                pet(52)
                VStack(alignment: .leading, spacing: 3) {
                    Text(context.attributes.name).font(.headline)
                    Text(context.state.mood)
                        .font(.subheadline).foregroundStyle(.secondary)
                        .lineLimit(2)
                    // 系统自己画的相对时间，不要钱、不用 update（见 PetAttributes 的注释）
                    Text(context.state.since, style: .relative)
                        .font(.caption2).foregroundStyle(.tertiary)
                }
                Spacer(minLength: 0)
            }
            .padding()
            .activityBackgroundTint(.black.opacity(0.45))

        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    animatedPet(44, mood: context.state.mood)
                        .frame(maxHeight: .infinity)
                        .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.attributes.name)
                            .font(.caption2).foregroundStyle(.secondary)
                        Text(context.state.mood)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    // 🔴 相对时间会把能占的宽度全占掉 —— 不给它定宽，
                    // 它会飘到中间，把左边的字挤到圆角外面去。
                    Text(context.state.since, style: .relative)
                        .font(.caption2).monospacedDigit()
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .frame(width: 60, alignment: .trailing)
                        .frame(maxHeight: .infinity)
                        .padding(.trailing, 6)
                }
            } compactLeading: {
                animatedPet(18, mood: context.state.mood)
            } compactTrailing: {
                // 🔴 **紧凑态别放心情那句话** —— 放不下，会被砍成半句。
                // 桌宠在紧凑态只需要证明一件事：**它还在。**
                // 什么都不放也行（胶囊会收窄），这里放一颗小小的"心跳"。
                Image(systemName: "heart.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.pink.opacity(0.9))
            } minimal: {
                animatedPet(18, mood: context.state.mood)
            }
            .keylineTint(.pink)
        }
    }

    /// 你的角色。
    ///
    /// ## 换成自己的：往 **widget target** 的 Assets 里丢一张叫 `Pet` 的图
    ///
    /// 代码一个字都不用改。没放的话退回一个系统图标（爪印）。
    ///
    /// ### 🔴 图要放进 widget 的 bundle，不是 app 的
    ///
    /// `UIImage(named:)` 在 widget extension 里找的是**extension 自己的 bundle**。
    /// 拖文件进 Xcode 时只勾了 app target 的话，widget 完全看不见它 ——
    /// **不报错、不警告、不崩，就是不显示**（见 STEPS.md 坑 12）。
    ///
    /// ### 🔴 像素画要关插值
    ///
    /// `.interpolation(.none).antialiased(false)` —— 少这两行，
    /// 你那只像素小动物会被系统平滑成模糊的一坨。
    /// （画风不是像素的话，去掉这两行更好看。）
    ///
    /// ### 它为什么会动
    ///
    /// 没放 `Pet` 图的时候，灵动岛上是 `Animation/` 里那只会动的示例小果冻（4 fps），
    /// 动作跟着心情换（见 `PetAction.swift`）。
    /// Live Activity 里你**没法自己播动画** —— 代码不在那儿跑；
    /// 它是把彩色帧做成 OpenType SVG 字形、再叠系统计时文本换帧。
    /// 换成你自己的动画角色：照 06-animated-character 生成字体，替换 `Animation/` 里的 ttf。
    /// 灵动岛上的角色：放了 `Pet` 图就用你的；没放就是会动的示例，字体缺了退回爪印。
    /// 紧凑态和展开态共用**同一套 4 fps** —— 两处各挂一套 8 fps，
    /// widget 进程会被系统按内存上限杀掉（06 STEPS 第 1 堵墙）。
    @ViewBuilder
    private func animatedPet(_ size: CGFloat, mood: String) -> some View {
        let action = petAction(for: mood)
        if UIImage(named: "Pet") == nil,
           FrameFonts.ready("Frame4\(action.capitalized)0-Regular") {
            FrameAnimation(
                family: "Frame", action: action, fps: 4, size: size,
                exclusive: false, loose: false, bg: .black
            )
        } else {
            pet(size)
        }
    }

    @ViewBuilder
    private func pet(_ size: CGFloat) -> some View {
        if let img = UIImage(named: "Pet") {
            Image(uiImage: img)
                .resizable()
                .interpolation(.none)
                .antialiased(false)
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Image(systemName: "pawprint.fill")
                .font(.system(size: size * 0.8))
                .foregroundStyle(.pink)
        }
    }
}
