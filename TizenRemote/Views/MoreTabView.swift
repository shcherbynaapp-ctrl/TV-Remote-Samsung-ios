import SwiftUI

/// Typing, number pad, media controls and the coloured keys.
struct MoreTabView: View {
    @EnvironmentObject var model: AppModel
    @State private var text = ""
    @FocusState private var typing: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                keyboard
                numbers
                media
                colours
                extras
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    private var keyboard: some View {
        VStack(spacing: 8) {
            SectionLabel(text: "Type on TV")
            HStack(spacing: 10) {
                TextField(text: $text, prompt: Text("Search or text…").foregroundStyle(Neon.muted)) {
                    Text("Text to send")
                }
                .focused($typing)
                .submitLabel(.send)
                .onSubmit(send)
                .foregroundStyle(Neon.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(GlassSurface(pressed: typing, cornerRadius: 16))

                Button(action: send) { Image(systemName: "paperplane.fill") }
                    .buttonStyle(GlassKeyStyle(height: 48))
                    .frame(width: 56)
                    .disabled(text.isEmpty)
                    .accessibilityLabel(Text("Send"))
            }
            Text(model.keyboardOpenOnTV ? LocalizedStringKey("The TV keyboard is open. Text goes straight to it.")
                                         : LocalizedStringKey("Open a search field on the TV first, then type here."))
                .font(.system(size: 12))
                .foregroundStyle(model.keyboardOpenOnTV ? Neon.ok : Neon.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(.easeInOut, value: model.keyboardOpenOnTV)
        }
    }

    private var numbers: some View {
        VStack(spacing: 8) {
            SectionLabel(text: "Numbers")
            let rows = [[1, 2, 3], [4, 5, 6], [7, 8, 9]]
            VStack(spacing: 10) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 10) {
                        ForEach(row, id: \.self) { n in digit(n) }
                    }
                }
                HStack(spacing: 10) {
                    Button { model.press(.channelList) } label: { Image(systemName: "list.bullet") }
                        .buttonStyle(GlassKeyStyle(height: 48))
                        .accessibilityLabel(Text("Channel list"))
                    digit(0)
                    Button { model.press(.previousChannel) } label: { Image(systemName: "arrow.uturn.left.circle") }
                        .buttonStyle(GlassKeyStyle(height: 48))
                        .accessibilityLabel(Text("Previous channel"))
                }
            }
        }
    }

    private func digit(_ n: Int) -> some View {
        Button { model.press(.digit(n)) } label: {
            Text("\(n)").font(.system(size: 22, weight: .semibold, design: .rounded))
        }
        .buttonStyle(GlassKeyStyle(height: 48))
    }

    private var media: some View {
        VStack(spacing: 8) {
            SectionLabel(text: "Playback")
            HStack(spacing: 10) {
                HoldKey(key: .rewind, height: 48) { Image(systemName: "backward.fill") }
                    .accessibilityLabel(Text("Rewind"))
                Button { model.press(.play) } label: { Image(systemName: "play.fill") }
                    .buttonStyle(GlassKeyStyle(height: 48))
                    .accessibilityLabel(Text("Play"))
                Button { model.press(.pause) } label: { Image(systemName: "pause.fill") }
                    .buttonStyle(GlassKeyStyle(height: 48))
                    .accessibilityLabel(Text("Pause"))
                Button { model.press(.stop) } label: { Image(systemName: "stop.fill") }
                    .buttonStyle(GlassKeyStyle(height: 48))
                    .accessibilityLabel(Text("Stop"))
                HoldKey(key: .fastForward, height: 48) { Image(systemName: "forward.fill") }
                    .accessibilityLabel(Text("Fast forward"))
            }
            .environment(\.layoutDirection, .leftToRight)
        }
    }

    private var colours: some View {
        HStack(spacing: 10) {
            colourKey(.red, Color(red: 1, green: 0.25, blue: 0.3), "Red")
            colourKey(.green, Color(red: 0.2, green: 0.95, blue: 0.45), "Green")
            colourKey(.yellow, Color(red: 1, green: 0.85, blue: 0.2), "Yellow")
            colourKey(.blue, Color(red: 0.25, green: 0.55, blue: 1), "Blue")
        }
    }

    private func colourKey(_ key: SamsungKey, _ color: Color, _ name: LocalizedStringKey) -> some View {
        Button { model.press(key) } label: {
            Capsule().fill(color).frame(width: 30, height: 8).shadow(color: color, radius: 6)
        }
        .buttonStyle(GlassKeyStyle(glow: color, height: 44))
        .accessibilityLabel(Text(name))
    }

    private var extras: some View {
        HStack(spacing: 10) {
            labelled("Guide", "calendar", .guide)
            labelled("Info", "info.circle", .info)
            labelled("Subtitles", "captions.bubble", .subtitles)
            labelled("Tools", "slider.horizontal.3", .tools)
        }
    }

    private func labelled(_ title: LocalizedStringKey, _ icon: String, _ key: SamsungKey) -> some View {
        Button { model.press(key) } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 18))
                Text(title).font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .buttonStyle(GlassKeyStyle(height: 60))
    }

    private func send() {
        model.sendText(text)
        text = ""
    }
}
