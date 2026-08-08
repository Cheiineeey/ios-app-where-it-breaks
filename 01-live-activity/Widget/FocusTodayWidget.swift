import SwiftUI
import WidgetKit

/// 桌面上那块：今天专注了多少分钟。
///
/// 它跟灵动岛是**两种完全不同的东西**，只是住在同一个 target 里：
/// - 灵动岛（Live Activity）：app 主动起、主动更新、会结束。**是一件正在发生的事。**
/// - 桌面小组件（Widget）：系统按时间线来问你要内容。**是一个状态。**
struct FocusTodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: FocusShared.todayWidgetKind,
                            provider: TodayProvider()) { entry in
            VStack(spacing: 2) {
                Text("\(entry.minutes)")
                    .font(.system(size: 34, weight: .light))
                    .monospacedDigit()
                Text("分钟")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            // iOS 17 起小组件必须声明背景容器，不然上架会被拦
            .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("今天的专注")
        .description("看看今天坐住了多久。")
        .supportedFamilies([.systemSmall])
    }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    let minutes: Int
}

struct TodayProvider: TimelineProvider {
    /// 占位（画廊里预览、还没数据的那一瞬间）。**别在这儿读真数据**，
    /// 它要求立刻返回。
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: Date(), minutes: 42)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(TodayEntry(date: Date(), minutes: FocusShared.todayMinutes))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let entry = TodayEntry(date: Date(), minutes: FocusShared.todayMinutes)
        // 🔴 **小组件不会自己发现 App Group 里的值变了。**
        // 两条路让它更新：app 里主动 `WidgetCenter.reloadTimelines`（见 FocusSession.finish），
        // 或者像这儿给一个"下次什么时候再来问我"。
        // 这里让它明天零点再来（跨天要清零），平时靠 app 主动叫。
        let tomorrow = Calendar.current.startOfDay(for: Date().addingTimeInterval(86400))
        completion(Timeline(entries: [entry], policy: .after(tomorrow)))
    }
}
