import SwiftUI

/// Apps installed on the TV (or popular ones until the TV sends its list).
struct AppsTabView: View {
    @EnvironmentObject var model: AppModel
    @State private var appeared = false

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    SectionLabel(text: model.appsFromTV ? LocalizedStringKey("On your TV") : LocalizedStringKey("Popular apps"))
                    Button { model.refreshApps() } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Neon.muted)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(Text("Refresh"))
                }

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(Array(model.apps.enumerated()), id: \.element.id) { index, app in
                        Button { model.open(app) } label: { AppTile(app: app) }
                            .buttonStyle(SqueezeStyle())
                            .opacity(appeared ? 1 : 0)
                            .offset(y: appeared ? 0 : 16)
                            .animation(.spring(response: 0.5, dampingFraction: 0.8).delay(Double(min(index, 12)) * 0.03),
                                       value: appeared)
                    }
                }

                if !model.appsFromTV {
                    Text("Your TV’s own app list appears here after connecting.")
                        .font(.system(size: 13))
                        .foregroundStyle(Neon.muted)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .scrollIndicators(.hidden)
        .onAppear { appeared = true }
    }
}

private struct AppTile: View {
    let app: TVApp

    var body: some View {
        VStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(LinearGradient(colors: app.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(height: 76)
                .overlay(
                    Text(app.short)
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.3), radius: 4)
                )
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.15)))
                .shadow(color: app.colors[0].opacity(0.35), radius: 12, y: 4)
            Text(app.name)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Neon.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(app.name))
        .accessibilityAddTraits(.isButton)
    }
}
