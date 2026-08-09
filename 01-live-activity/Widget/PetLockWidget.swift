import SwiftUI
import WidgetKit

/// 🔴🔴 **锁屏小组件才是"桌宠"真正的答案。**
///
/// 实时活动（灵动岛）有寿命：系统会结束它、用户会划掉它、重启会没
/// （见 STEPS.md 坑 29）。想让角色"一直在"，它天生就不合适。
///
/// **锁屏小组件是常驻的**：加一次就在那儿，不会被系统结束、不用续、
/// 重启也还在。你的角色就住在锁屏上。
///
/// 灵动岛适合"有事发生的时候说一声"，锁屏小组件适合"一直在那儿"。
/// **两个一起用**才是那种"她一直陪着我"的效果。
struct PetLockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: FocusShared.petLockWidgetKind,
                            provider: PetLockProvider()) { entry in
            PetLockView(entry: entry)
        }
        .configurationDisplayName("桌宠")
        .description("让它待在锁屏上。")
        // 🔴 **锁屏这三种叫 accessory family，跟桌面那几种是两套。**
        // 不在这个列表里声明，长按锁屏加小组件时**根本找不到它** ——
        // 不报错，就是列表里没有。
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct PetLockEntry: TimelineEntry {
    let date: Date
    let mood: String
}

struct PetLockProvider: TimelineProvider {
    func placeholder(in context: Context) -> PetLockEntry {
        PetLockEntry(date: Date(), mood: "在你旁边")
    }
    func getSnapshot(in context: Context, completion: @escaping (PetLockEntry) -> Void) {
        completion(PetLockEntry(date: Date(), mood: FocusShared.petMood))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PetLockEntry>) -> Void) {
        // 🔴 小组件**不会自己知道 App Group 里的值变了**（同坑 3）——
        // app 里换了心情要调 `WidgetCenter.shared.reloadTimelines(ofKind:)`。
        // 这里再给一个兜底：一小时后系统自己来问一次。
        let entry = PetLockEntry(date: Date(), mood: FocusShared.petMood)
        completion(Timeline(entries: [entry],
                            policy: .after(Date().addingTimeInterval(3600))))
    }
}

struct PetLockView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PetLockEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            // 那个小圆圈。**只放得下一张图**，别放字。
            pet(28)
                .containerBackground(.clear, for: .widget)

        case .accessoryRectangular:
            HStack(spacing: 8) {
                pet(30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("小家伙").font(.headline)
                    Text(entry.mood).font(.caption).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .containerBackground(.clear, for: .widget)

        case .accessoryInline:
            // 🔴 inline 只能是**一行文字 + 最多一个 SF Symbol**。
            // 放自定义图片、改颜色、加布局，全都无效（不报错，就是不生效）。
            Label(entry.mood, systemImage: "pawprint.fill")

        default:
            pet(28).containerBackground(.clear, for: .widget)
        }
    }

    /// 你的角色。往 **widget target** 的 Assets 里丢一张叫 `Pet` 的图，代码不用改。
    ///
    /// ## 🔴🔴 锁屏小组件是**单色**的，这是最容易被打脸的一条
    ///
    /// 锁屏上的小组件默认走 **vibrant 渲染** —— 系统会把你的图
    /// **整个去色**，压成一层半透明的白。你精心画的彩色角色，
    /// 放上去就是一团灰白的剪影。
    ///
    /// 这不是 bug，是锁屏的设计（为了在任何壁纸上都能看清）。
    ///
    /// 两条路：
    /// 1. **接受它** —— 那就把角色画成**剪影友好**的：轮廓清楚、别靠颜色区分部位。
    ///    实际上大部分锁屏桌宠看着是灰的，就是这个原因。
    /// 2. **iOS 18+ 可以要求保留原色**：`.widgetAccentedRenderingMode(.fullColor)`。
    ///    低于 18 的系统上这个修饰符不存在，所以要用 `#available` 包起来。
    @ViewBuilder
    private func pet(_ size: CGFloat) -> some View {
        if let img = UIImage(named: "Pet") {
            // ⚠️ `widgetAccentedRenderingMode` **只存在于 `Image` 上**。
            // 一旦接了 `.scaledToFit()`（返回 `some View`）就调不到了，
            // 报错是"value of type 'some View' has no member" —— 看着像
            // 版本不支持，其实是**接的位置不对**。所以先留着 Image 类型。
            let base = Image(uiImage: img)
                .resizable()
                .interpolation(.none)      // 像素画别被抹平
                .antialiased(false)
            Group {
                if #available(iOS 18.0, *) {
                    base.widgetAccentedRenderingMode(.fullColor).scaledToFit()
                } else {
                    base.scaledToFit()
                }
            }
            .frame(width: size, height: size)
        } else {
            Image(systemName: "pawprint.fill")
                .font(.system(size: size * 0.7))
        }
    }
}
