import AppKit
import SwiftUI

struct ContentView: View {
    let model: AppModel
    let preferences: Preferences

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage =
        .system

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.top, 10)
                .padding(.horizontal, 24)

            GlassGroup {
                HStack(alignment: .top, spacing: 16) {
                    WallpaperCard(
                        mode: .light,
                        slot: model.light,
                        isActive: model.currentMode == .light,
                        choose: { model.chooseImage(for: .light) },
                        remove: { model.removeImage(for: .light) }
                    )
                    WallpaperCard(
                        mode: .dark,
                        slot: model.dark,
                        isActive: model.currentMode == .dark,
                        choose: { model.chooseImage(for: .dark) },
                        remove: { model.removeImage(for: .dark) }
                    )
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 18)

            // Fixed-height line so showing an error never resizes the window.
            statusLine(model.applyIssue)
                .padding(.horizontal, 24)
                .padding(.top, 6)

            settingsCard
                .padding(.horizontal, 24)

            Group {
                if let issue = preferences.loginIssue {
                    Label(issue, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .help(issue)
                } else {
                    Text(verbatim: " ")
                }
            }
            .font(.system(size: 11, weight: .medium))
            .lineLimit(1)
            .frame(height: 16, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 26)
            .padding(.top, 6)

            footer
                .padding(.horizontal, 24)
        }
        .padding(.bottom, 20)
        .frame(width: 600)
        .background {
            WindowBackdrop(colorScheme: colorScheme)
        }
        .onAppear {
            model.start()
        }
        .environment(\.locale, language.locale ?? .autoupdatingCurrent)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 40, height: 40)
                .shadow(
                    color: .black.opacity(colorScheme == .dark ? 0.45 : 0.18),
                    radius: 10,
                    y: 4
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "WallSwitch")
                    .font(.system(size: 18, weight: .semibold))
                Text("Follows your system appearance")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
    }

    private var settingsCard: some View {
        VStack(spacing: 0) {
            SettingRow(
                icon: "power",
                title: "Open at login",
                isOn: Binding(
                    get: { preferences.openAtLogin },
                    set: { preferences.setOpenAtLogin($0) }
                )
            )

            SettingsDivider()

            SettingRow(
                icon: "dock.rectangle",
                title: "Show icon in Dock",
                isOn: Binding(
                    get: { preferences.showDockIcon },
                    set: { preferences.setShowDockIcon($0) }
                )
            )

            SettingsDivider()

            SettingRow(
                icon: "menubar.rectangle",
                title: "Show icon in menu bar",
                isOn: Binding(
                    get: { preferences.showMenuBarIcon },
                    set: { preferences.setShowMenuBarIcon($0) }
                )
            )

            SettingsDivider()

            LanguageSettingRow(language: $language)
        }
        .glassCard(cornerRadius: 20)
    }

    private var footer: some View {
        HStack(alignment: .center) {
            if let version {
                Text("Version \(version)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 0)

            quitButton
        }
        .frame(height: 30)
    }

    @ViewBuilder
    private var quitButton: some View {
        if #available(macOS 26.0, *) {
            Button(action: quit) {
                quitLabel
            }
            .buttonStyle(.glass)
        } else {
            Button(action: quit) {
                quitLabel
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
        }
    }

    private var quitLabel: some View {
        Label("Quit WallSwitch", systemImage: "power")
            .font(.system(size: 12, weight: .semibold))
    }

    private var version: String? {
        guard
            let version = Bundle.main.object(
                forInfoDictionaryKey: "CFBundleShortVersionString"
            ) as? String,
            !version.isEmpty
        else {
            return nil
        }
        return version
    }

    private func quit() {
        NSApp.terminate(nil)
    }

    @ViewBuilder
    private func statusLine(_ issue: LocalizedStringResource?) -> some View {
        Group {
            if let issue {
                Label(issue, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            } else {
                Text(verbatim: " ")
            }
        }
        .font(.system(size: 11, weight: .medium))
        .lineLimit(1)
        .frame(height: 18, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Wallpaper card

private struct WallpaperCard: View {
    let mode: AppearanceMode
    let slot: AppModel.Slot
    let isActive: Bool
    let choose: () -> Void
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: mode.symbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(mode.accent)
                    .frame(width: 24, height: 24)
                    .background(mode.accent.opacity(0.15), in: Circle())
                    .overlay {
                        Circle()
                            .strokeBorder(
                                mode.accent.opacity(0.18),
                                lineWidth: 0.5
                            )
                    }

                Text(mode.title)
                    .font(.system(size: 13, weight: .semibold))

                Spacer(minLength: 0)

                if isActive {
                    ActiveBadge()
                }
            }

            WallpaperPreview(
                mode: mode,
                url: slot.isUnavailable ? nil : slot.wallpaper?.url,
                isConfigured: slot.wallpaper != nil,
                isUnavailable: slot.isUnavailable,
                revision: slot.revision
            )
            .frame(height: 144)

            Group {
                if let error = slot.importError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .help(error)
                } else if slot.isUnavailable {
                    Label(
                        "Image unavailable",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .foregroundStyle(.orange)
                    .help("Image unavailable")
                } else if let wallpaper = slot.wallpaper {
                    Text(wallpaper.displayName)
                        .foregroundStyle(.secondary)
                        .help(wallpaper.displayName)
                } else {
                    Text("No image selected")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.system(size: 11))
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 16, alignment: .leading)

            HStack(spacing: 8) {
                Button(action: choose) {
                    HStack(spacing: 6) {
                        Image(systemName: "photo.badge.plus")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(mode.accent)
                        Text("Choose Image…")
                    }
                }
                .buttonStyle(GlassPillButtonStyle())
                .accessibilityLabel("Choose image for \(mode.title)")

                if slot.isBusy {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 30, height: 30)
                } else if slot.wallpaper != nil || slot.isUnavailable {
                    RemoveButton(
                        label: "Remove image for \(mode.title)",
                        action: remove
                    )
                }
            }
            .frame(height: 32)
            .disabled(slot.isBusy)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 22)
    }
}

private struct ActiveBadge: View {
    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(Color(red: 0.20, green: 0.78, blue: 0.45))
                .frame(width: 5, height: 5)
            Text("Active")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Color.primary.opacity(0.06), in: Capsule())
        .overlay {
            Capsule()
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Currently active appearance")
    }
}

private struct WallpaperPreview: View {
    let mode: AppearanceMode
    let url: URL?
    let isConfigured: Bool
    let isUnavailable: Bool
    let revision: Int

    @Environment(\.colorScheme) private var colorScheme
    @State private var phase: Phase = .idle

    private enum Phase {
        case idle
        case loading
        case loaded(NSImage)
        case failed
    }

    private struct LoadID: Hashable {
        let url: URL?
        let revision: Int
    }

    private var isEmpty: Bool {
        url == nil && !isConfigured && !isUnavailable
    }

    var body: some View {
        ZStack {
            if isEmpty {
                mode.placeholderGradient
            } else {
                Color.primary.opacity(colorScheme == .dark ? 0.06 : 0.04)
            }

            if url != nil {
                switch phase {
                case .loaded(let image):
                    GeometryReader { proxy in
                        Image(nsImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(
                                width: proxy.size.width,
                                height: proxy.size.height
                            )
                            .clipped()
                    }
                case .failed:
                    placeholder(
                        symbol: "exclamationmark.triangle",
                        text: "Image unavailable"
                    )
                case .idle, .loading:
                    ProgressView()
                        .controlSize(.small)
                }
            } else if isUnavailable {
                placeholder(
                    symbol: "exclamationmark.triangle",
                    text: "Image unavailable"
                )
            } else if isConfigured {
                placeholder(symbol: "photo", text: "Preview unavailable")
            } else {
                Image(systemName: mode.symbolName)
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(mode.accent.gradient)
                    .shadow(color: mode.accent.opacity(0.35), radius: 12, y: 2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(
                    Color.white.opacity(colorScheme == .dark ? 0.16 : 0.40),
                    lineWidth: 1
                )
        }
        .shadow(
            color: .black.opacity(colorScheme == .dark ? 0.30 : 0.10),
            radius: 8,
            y: 3
        )
        .task(id: LoadID(url: url, revision: revision)) {
            await load()
        }
    }

    private func placeholder(
        symbol: String,
        text: LocalizedStringResource
    ) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
            Text(text)
                .font(.system(size: 11, weight: .medium))
        }
        .foregroundStyle(.secondary)
    }

    private func load() async {
        guard let url else {
            phase = .idle
            return
        }

        phase = .loading
        let thumbnail = await Task.detached(priority: .userInitiated) {
            PreviewLoader.loadThumbnail(for: url)
        }.value

        guard !Task.isCancelled else { return }
        phase = thumbnail.map { .loaded($0.image) } ?? .failed
    }
}

private struct RemoveButton: View {
    let label: LocalizedStringResource
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "trash")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(isHovered ? Color.red : Color.secondary)
                .frame(width: 30, height: 30)
                .background {
                    Circle()
                        .fill(Color.primary.opacity(isHovered ? 0.10 : 0.05))
                }
                .overlay {
                    Circle()
                        .strokeBorder(
                            Color.primary.opacity(isHovered ? 0.14 : 0.08),
                            lineWidth: 1
                        )
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .accessibilityLabel(label)
        .help(label)
    }
}

// MARK: - Settings

private struct SettingRow: View {
    let icon: String
    let title: LocalizedStringResource
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 10) {
            SettingIcon(icon: icon)

            Text(title)
                .font(.system(size: 13, weight: .medium))

            Spacer(minLength: 8)

            Toggle(isOn: $isOn) {
                Text(title)
            }
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.regular)
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }
}

private struct LanguageSettingRow: View {
    @Binding var language: AppLanguage

    var body: some View {
        HStack(spacing: 10) {
            SettingIcon(icon: "globe")

            Text("Language")
                .font(.system(size: 13, weight: .medium))

            Spacer(minLength: 8)

            Picker("Language", selection: $language) {
                Text("System Default")
                    .tag(AppLanguage.system)
                Text(verbatim: "English")
                    .tag(AppLanguage.english)
                Text(verbatim: "Français")
                    .tag(AppLanguage.french)
                Text(verbatim: "Español")
                    .tag(AppLanguage.spanish)
                Text(verbatim: "Deutsch")
                    .tag(AppLanguage.german)
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }
}

private struct SettingIcon: View {
    let icon: String

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(width: 26, height: 26)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        Color.primary.opacity(0.06),
                        lineWidth: 0.5
                    )
            }
    }
}

private struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.07))
            .frame(height: 1)
            .padding(.leading, 50)
            .padding(.trailing, 14)
    }
}

// MARK: - Backdrop and glass styles

private struct WindowBackdrop: View {
    let colorScheme: ColorScheme

    var body: some View {
        ZStack {
            VisualEffectBackdrop()

            RadialGradient(
                colors: [
                    Color(red: 0.98, green: 0.84, blue: 0.62)
                        .opacity(colorScheme == .dark ? 0.10 : 0.28),
                    .clear,
                ],
                center: .topLeading,
                startRadius: 0,
                endRadius: 420
            )

            RadialGradient(
                colors: [
                    Color(red: 0.42, green: 0.46, blue: 0.86)
                        .opacity(colorScheme == .dark ? 0.22 : 0.16),
                    .clear,
                ],
                center: .bottomTrailing,
                startRadius: 0,
                endRadius: 460
            )
        }
        .ignoresSafeArea()
    }
}

private struct VisualEffectBackdrop: NSViewRepresentable {
    final class BackdropView: NSVisualEffectView {
        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }
    }

    func makeNSView(context: Context) -> BackdropView {
        let view = BackdropView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ view: BackdropView, context: Context) {}
}

private struct GlassGroup<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 0) {
                content
            }
        } else {
            content
        }
    }
}

private struct GlassPillButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background {
                Capsule(style: .continuous)
                    .fill(fill)
            }
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(stroke, lineWidth: 1)
            }
            .shadow(
                color: .black.opacity(colorScheme == .dark ? 0.20 : 0.08),
                radius: 3,
                y: 1
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.45)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }

    private var fill: LinearGradient {
        if colorScheme == .dark {
            LinearGradient(
                colors: [Color.white.opacity(0.22), Color.white.opacity(0.10)],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            LinearGradient(
                colors: [Color.white.opacity(0.85), Color.white.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var stroke: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(colorScheme == .dark ? 0.45 : 0.95),
                Color.white.opacity(colorScheme == .dark ? 0.10 : 0.30),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

extension View {
    @ViewBuilder
    fileprivate func glassCard(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(
            cornerRadius: cornerRadius,
            style: .continuous
        )
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self
                .background(.regularMaterial, in: shape)
                .overlay {
                    shape.strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.12), radius: 16, y: 8)
        }
    }
}

extension AppearanceMode {
    fileprivate var symbolName: String {
        switch self {
        case .light: "sun.max.fill"
        case .dark: "moon.stars.fill"
        }
    }

    fileprivate var accent: Color {
        switch self {
        case .light: Color(red: 0.95, green: 0.60, blue: 0.16)
        case .dark: Color(red: 0.53, green: 0.59, blue: 0.97)
        }
    }

    fileprivate var placeholderGradient: LinearGradient {
        switch self {
        case .light:
            LinearGradient(
                colors: [
                    Color(red: 1.0, green: 0.78, blue: 0.42).opacity(0.30),
                    Color(red: 1.0, green: 0.90, blue: 0.66).opacity(0.10),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .dark:
            LinearGradient(
                colors: [
                    Color(red: 0.30, green: 0.34, blue: 0.72).opacity(0.42),
                    Color(red: 0.10, green: 0.12, blue: 0.28).opacity(0.22),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Main Window") {
    ContentView(
        model: AppModel.preview(currentMode: .light),
        preferences: Preferences.preview(
            openAtLogin: false,
            showMenuBarIcon: false
        )
    )
    .background(Color(nsColor: .windowBackgroundColor))
    .preferredColorScheme(.light)
}

#Preview("Main Window — Issues") {
    ContentView(
        model: AppModel.preview(
            light: AppModel.Slot(
                isUnavailable: true
            ),
            dark: AppModel.Slot(
                importError: "This image format isn't supported."
            ),
            currentMode: .light,
            applyIssue: "The wallpaper couldn't be changed."
        ),
        preferences: Preferences.preview(
            loginIssue: "Move WallSwitch to Applications to enable open at login."
        )
    )
    .background(Color(nsColor: .windowBackgroundColor))
    .preferredColorScheme(.light)
}
#endif
