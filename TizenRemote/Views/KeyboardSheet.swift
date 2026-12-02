import SwiftUI

/// Typing on the TV from the iPhone keyboard.
///
/// It opens by itself when a text field opens on the TV (for example the
/// YouTube search), or from the keyboard button at the top. Send puts the text
/// into the TV field and confirms it, so the TV starts the search.
struct KeyboardSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            NeonBackground()
            ScrollView {
                VStack(spacing: 14) {
                    header
                    field
                    status
                    actions
                    if !model.recentTexts.isEmpty { recent }
                }
                .padding(.horizontal, 20)
                .padding(.top, 22)
                .padding(.bottom, 16)
            }
            .scrollIndicators(.hidden)
        }
        .onAppear {
            if text.isEmpty { text = model.textOnTV }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { focused = true }
            AppAnalytics.log("keyboard_opened", ["auto": model.keyboardOpenOnTV ? 1 : 0])
        }
        .onChange(of: model.textOnTV) { new in
            if text.isEmpty { text = new }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "keyboard.fill")
                .font(.system(size: 20))
                .foregroundStyle(Neon.gradient)
                .frame(width: 42, height: 42)
                .background(Circle().fill(Neon.cyan.opacity(0.12)))
            Text("Type on TV")
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(Neon.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(GlassKeyStyle(cornerRadius: 20, height: 40))
            .frame(width: 40)
            .accessibilityLabel(Text("Close"))
        }
    }

    private var field: some View {
        HStack(spacing: 10) {
            TextField(text: $text, prompt: Text("Search or text…").foregroundStyle(Neon.muted)) {
                Text("Text to send")
            }
            .focused($focused)
            .submitLabel(.send)
            .onSubmit(send)
            .autocorrectionDisabled()
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(Neon.ink)
            .padding(.horizontal, 16)
            .frame(minHeight: 54)
            .background(GlassSurface(pressed: focused, cornerRadius: 18))
            .overlay {
                if focused {
                    SpinningBorder(shape: RoundedRectangle(cornerRadius: 18, style: .continuous), lineWidth: 1.4)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: focused)

            Button(action: send) {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(text.isEmpty ? Neon.muted : Neon.base)
                    .frame(width: 54, height: 54)
                    .background(Circle().fill(text.isEmpty ? AnyShapeStyle(Neon.panel) : AnyShapeStyle(Neon.gradient)))
                    .shadow(color: Neon.cyan.opacity(text.isEmpty ? 0 : 0.5), radius: 12)
            }
            .buttonStyle(SqueezeStyle())
            .disabled(text.isEmpty)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: text.isEmpty)
            .accessibilityLabel(Text("Send"))
        }
    }

    private var status: some View {
        HStack(spacing: 8) {
            Image(systemName: model.keyboardOpenOnTV ? "checkmark.circle.fill" : "info.circle")
                .foregroundStyle(model.keyboardOpenOnTV ? Neon.ok : Neon.muted)
            Text(model.keyboardOpenOnTV ? LocalizedStringKey("The TV keyboard is open. Text goes straight to it.")
                                         : LocalizedStringKey("Open a search field on the TV first, then type here."))
                .font(.system(size: 13))
                .foregroundStyle(model.keyboardOpenOnTV ? Neon.ok : Neon.muted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .animation(.easeInOut, value: model.keyboardOpenOnTV)
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button {
                if let pasted = UIPasteboard.general.string { text += pasted }
                Haptics.tick()
            } label: {
                Label("Paste", systemImage: "doc.on.clipboard").font(.system(size: 15, weight: .medium))
            }
            .buttonStyle(GlassKeyStyle(height: 44))

            Button {
                withAnimation(.easeOut(duration: 0.2)) { text = "" }
                Haptics.tick()
            } label: {
                Label("Clear", systemImage: "delete.left").font(.system(size: 15, weight: .medium))
            }
            .buttonStyle(GlassKeyStyle(height: 44))
            .disabled(text.isEmpty)

            Button { model.press(.back) } label: {
                Image(systemName: "arrow.uturn.backward").font(.system(size: 16, weight: .semibold))
            }
            .buttonStyle(GlassKeyStyle(height: 44))
            .frame(width: 56)
            .accessibilityLabel(Text("Back"))
        }
    }

    private var recent: some View {
        VStack(spacing: 8) {
            HStack {
                SectionLabel(text: "Recent")
                Button { withAnimation(.spring()) { model.clearRecentTexts() } } label: {
                    Text("Clear")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Neon.muted)
                        .frame(minHeight: 32)
                }
            }
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(model.recentTexts, id: \.self) { item in
                        Button {
                            text = item
                            Haptics.tick()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "clock.arrow.circlepath").font(.system(size: 12))
                                Text(item).lineLimit(1)
                            }
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Neon.ink)
                            .padding(.horizontal, 14)
                            .frame(height: 36)
                            .background(Capsule().fill(Neon.panel))
                            .overlay(Capsule().stroke(Neon.line))
                        }
                        .buttonStyle(SqueezeStyle())
                        .transition(.scale.combined(with: .opacity))
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func send() {
        guard !text.isEmpty else { return }
        model.sendText(text)
        text = ""
        if model.keyboardOpenOnTV { dismiss() }
    }
}
