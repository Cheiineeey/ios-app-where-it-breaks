import SwiftUI
import WidgetKit

/// 桌面上那块。**角色的大头照就在这儿。**
///
/// 跟锁屏小组件（`PetLockWidget`）的关键区别：
/// **桌面小组件是彩色的。** 锁屏那边会被系统压成单色剪影（坑 37），
/// 桌面这边你放什么色就是什么色 —— 所以角色的"正脸"应该放在这里。
///
/// 一个常见的搭配：
/// - **桌面**：大图 + 一句话 + 一个数字（彩色，看得清）
/// - **锁屏**：小小的剪影（一直在，扫一眼就知道它还在）
/// - **灵动岛**：有事发生的时候说一声
struct PetHomeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: FocusShared.petHomeWidgetKind,
                            provider: PetHomeProvider()) { entry in
            PetHomeView(entry: entry)
        }
        .configurationDisplayName("桌宠")
        .description("把它放在桌面上。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct PetHomeEntry: TimelineEntry {
    let date: Date
    let mood: String
    /// 一个你想显示的数字。示例里放"今天陪了多少分钟"，
    /// 换成心情值、亲密度、连续天数……都行 —— **这一格是留给你自己的**。
    let count: Int
}

struct PetHomeProvider: TimelineProvider {
    func placeholder(in context: Context) -> PetHomeEntry {
        PetHomeEntry(date: Date(), mood: "在你旁边", count: 0)
    }
    func getSnapshot(in context: Context, completion: @escaping (PetHomeEntry) -> Void) {
        completion(current())
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PetHomeEntry>) -> Void) {
        completion(Timeline(entries: [current()],
                            policy: .after(Date().addingTimeInterval(3600))))
    }
    private func current() -> PetHomeEntry {
        PetHomeEntry(date: Date(), mood: FocusShared.petMood, count: FocusShared.todayMinutes)
    }
}

struct PetHomeView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PetHomeEntry

    var body: some View {
        switch family {
        case .systemMedium:
            HStack(spacing: 16) {
                animatedPet(96, mood: entry.mood)
                VStack(alignment: .leading, spacing: 6) {
                    Text(entry.mood)
                        .font(.title2.bold())
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    HStack(spacing: 6) {
                        Text("今天")
                            .font(.caption2).foregroundStyle(.secondary)
                        Image(systemName: "heart.fill")
                            .font(.caption2).foregroundStyle(.pink)
                        Text("\(entry.count)")
                            .font(.title3.bold()).monospacedDigit()
                    }
                }
                Spacer(minLength: 0)
            }
            .padding()
            .containerBackground(for: .widget) { background }

        default:
            VStack(spacing: 8) {
                animatedPet(72, mood: entry.mood)
                Text(entry.mood)
                    .font(.footnote.bold())
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
            }
            .padding(10)
            .containerBackground(for: .widget) { background }
        }
    }

    /// 🔴 **iOS 17 起小组件必须用 `containerBackground`。**
    ///
    /// 直接在最外层写 `.background(...)` 的话，在桌面上会有一圈对不齐的边，
    /// 而且待机显示 / 锁屏那些场景下系统没法替你把背景抽掉。
    /// 不写的话在某些位置会变成纯白底 —— **编译不报错，只是难看。**
    private var background: some View {
        LinearGradient(colors: [.black.opacity(0.85), .indigo.opacity(0.55)],
                       startPoint: .top, endPoint: .bottom)
    }

    /// 桌面上的角色：放了 `Pet` 图就用你的；没放就是会动的示例（8 fps）。
    /// 桌面背景是渐变，帧四周透明会透出下层 → 用 exclusive，任何时刻只露一层；
    /// `loose` 给真机上字形的偏移留边（见 06 STEPS）。
    @ViewBuilder
    private func animatedPet(_ size: CGFloat, mood: String) -> some View {
        let action = petAction(for: mood)
        if UIImage(named: "Pet") == nil,
           FrameFonts.ready("Frame8\(action.capitalized)0-Regular") {
            FrameAnimation(
                family: "Frame", action: action, fps: 8, size: size,
                exclusive: true, loose: true
            )
        } else {
            pet(size)
        }
    }

    /// 你的角色。往 **widget target** 的 Assets 里丢一张叫 `Pet` 的图。
    /// 桌面这边是**彩色**的，不会被系统去色 —— 大头照放这儿最合适。
    @ViewBuilder
    private func pet(_ size: CGFloat) -> some View {
        if let img = UIImage(named: "Pet") {
            Image(uiImage: img)
                .resizable()
                .interpolation(.none)      // 像素画别被抹平
                .antialiased(false)
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Image(systemName: "pawprint.fill")
                .font(.system(size: size * 0.6))
                .foregroundStyle(.pink)
        }
    }
}
