import SwiftUI
import WidgetKit

/// 🔴 **`@main` 在这儿，而且整个 extension 只能有一个。**
///
/// 建 Widget Extension 的时候 Xcode 会生成一个模板文件，里面也有 `@main`。
/// 你如果自己再加一个，编译会报「'main' attribute can only apply to one type」——
/// 而报错指的那一行往往是你新写的这个，让人以为是自己写错了。
/// **把模板那份删掉，或者把内容并进来。**
@main
struct FocusWidgetBundle: WidgetBundle {
    var body: some Widget {
        FocusTodayWidget()      // 桌面上那块
        PetHomeWidget()         // ★ 桌宠在桌面上（彩色大图）
        PetLockWidget()         // ★ 桌宠住在锁屏上（单色剪影，常驻）
        PetLiveActivity()       // 桌宠上灵动岛（有事发生时说一声）
        FocusLiveActivity()     // 锁屏卡片 + 灵动岛（倒计时：系统自己画）
        ReplyLiveActivity()     // 等一个回复（状态类：每一帧都是你推的）
    }
}
