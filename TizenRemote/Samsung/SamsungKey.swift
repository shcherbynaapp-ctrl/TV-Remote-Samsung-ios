import Foundation

/// Key codes understood by the Samsung Tizen remote-control channel.
/// The raw value is sent as `DataOfCmd` in an `ms.remote.control` message.
enum SamsungKey: String {
    case power = "KEY_POWER"
    case home = "KEY_HOME"
    case back = "KEY_RETURN"
    case exit = "KEY_EXIT"
    case menu = "KEY_MENU"
    case source = "KEY_SOURCE"
    case guide = "KEY_GUIDE"
    case info = "KEY_INFO"
    case tools = "KEY_TOOLS"

    case up = "KEY_UP"
    case down = "KEY_DOWN"
    case left = "KEY_LEFT"
    case right = "KEY_RIGHT"
    case enter = "KEY_ENTER"

    case volumeUp = "KEY_VOLUP"
    case volumeDown = "KEY_VOLDOWN"
    case mute = "KEY_MUTE"
    case channelUp = "KEY_CHUP"
    case channelDown = "KEY_CHDOWN"
    case channelList = "KEY_CH_LIST"
    case previousChannel = "KEY_PRECH"

    case play = "KEY_PLAY"
    case pause = "KEY_PAUSE"
    case stop = "KEY_STOP"
    case rewind = "KEY_REWIND"
    case fastForward = "KEY_FF"

    case red = "KEY_RED"
    case green = "KEY_GREEN"
    case yellow = "KEY_YELLOW"
    case blue = "KEY_CYAN"

    case subtitles = "KEY_CAPTION"
    case pictureMode = "KEY_PMODE"

    case num0 = "KEY_0", num1 = "KEY_1", num2 = "KEY_2", num3 = "KEY_3", num4 = "KEY_4"
    case num5 = "KEY_5", num6 = "KEY_6", num7 = "KEY_7", num8 = "KEY_8", num9 = "KEY_9"

    static func digit(_ n: Int) -> SamsungKey {
        [.num0, .num1, .num2, .num3, .num4, .num5, .num6, .num7, .num8, .num9][max(0, min(9, n))]
    }
}
