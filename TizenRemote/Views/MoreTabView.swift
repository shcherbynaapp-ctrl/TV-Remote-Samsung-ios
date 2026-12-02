import SwiftUI

/// Typing, number pad, media controls and the coloured keys.
struct MoreTabView: View {
    @EnvironmentObject var model: AppModel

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
    }

    private var keyboard: some View {
        VStack(spacing: 8) {
            SectionLabel(text: "Type on TV")
            Button { model.showKeyboard = true } label: {
                HStack(spacing: 12) {
                    Image(systemName: "keyboard")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Neon.cyan)
                    Text("Search or text…")
                        .font(.system(size: 16))
                        .foregroundStyle(Neon.muted)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "paperplane.fill")
                        .foregroundStyle(Neon.gradient)
                }
                .padding(.horizontal, 16)
                .frame(minHeight: 50)
                .background(GlassSurface(pressed: model.keyboardOpenOnTV, glow: Neon.ok, cornerRadius: 16))
                .contentShape(Rectangle())
            }
            .buttonStyle(SqueezeStyle())
            .accessibilityLabel(Text("Type on TV"))
            Text(model.keyboardOpenOnTV ? LocalizedStringKey("The TV keyboard is open. Text goes straight to it.")
                                         : LocalizedStringKey("Open a search field on the TV first, then type here."))
                .font(.system(size: 12))
                .foregroundStyle(model.keyboardOpenOnTV ? Neon.ok : Neon.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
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
                Button { model.press(.rewind) } label: { Image(systemName: "backward.fill") }
                    .buttonStyle(GlassKeyStyle(height: 48))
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
                Button { model.press(.fastForward) } label: { Image(systemName: "forward.fill") }
                    .buttonStyle(GlassKeyStyle(height: 48))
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
}
