import Foundation

/// 心情那句话 → 示例小果冻的动作（字体在同一个目录：Frame{4,8}{Idle,Happy,Sleep}N）。
///
/// 不往 `ContentState` 里加字段：点桌宠页那排按钮换一句话，动作就跟着换。
/// 换成你自己的角色时，这里的动作名要跟你生成字体时给的名字一致。
func petAction(for mood: String) -> String {
    switch mood {
    case "睡了": return "sleep"
    case "在你旁边": return "happy"
    default: return "idle"
    }
}
