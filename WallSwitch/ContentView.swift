import AppKit
import SwiftUI

struct ContentView: View {
    let model: AppModel
    let preferences: Preferences

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 24) {
                WallpaperColumn(
                    mode: .light,
                    slot: model.light,
                    choose: { model.chooseImage(for: .light) },
                    remove: { model.removeImage(for: .light) }
                )
                WallpaperColumn(
                    mode: .dark,
                    slot: model.dark,
                    choose: { model.chooseImage(for: .dark) },
                    remove: { model.removeImage(for: .dark) }
                )
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)

            // Fixed-height line so showing an error never resizes the window.
            Group {
                if let issue = model.applyIssue {
                    Label(issue, systemImage: "exclamationmark.triangle")
                } else {
                    Text(" ")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .frame(height: 18, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28)
            .padding(.top, 2)

            Divider()
                .padding(.horizontal, 28)
                .padding(.vertical, 14)

            HStack(alignment: .center, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle(
                        "Open at login",
                        isOn: Binding(
                            get: { preferences.openAtLogin },
                            set: { preferences.setOpenAtLogin($0) }
                        )
                    )
                    Toggle(
                        "Show icon in Dock",
                        isOn: Binding(
                            get: { preferences.showDockIcon },
                            set: { preferences.setShowDockIcon($0) }
                        )
                    )
                    Toggle(
                        "Show icon in menu bar",
                        isOn: Binding(
                            get: { preferences.showMenuBarIcon },
                            set: { preferences.setShowMenuBarIcon($0) }
                        )
                    )
                }
                .toggleStyle(.switch)
                .controlSize(.small)

                Spacer(minLength: 0)

                Button("Quit WallSwitch") {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 28)

            Text(preferences.loginIssue ?? " ")
                .font(.caption)
                .foregroundStyle(.red)
                .lineLimit(1)
                .help(preferences.loginIssue ?? "")
                .frame(height: 16, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 28)
                .padding(.top, 8)
        }
        .padding(.bottom, 24)
        .frame(width: 552)
        .onAppear {
            model.start()
        }
    }
}

private struct WallpaperColumn: View {
    let mode: AppearanceMode
    let slot: AppModel.Slot
    let choose: () -> Void
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(mode.title)
                .font(.headline)

            WallpaperPreview(
                url: slot.isUnavailable ? nil : slot.wallpaper?.url,
                isConfigured: slot.wallpaper != nil,
                isUnavailable: slot.isUnavailable
            )
            .frame(height: 150)

            Group {
                if let error = slot.importError {
                    Text(error)
                        .foregroundStyle(.red)
                        .help(error)
                } else {
                    Text(slot.wallpaper?.displayName ?? "No image selected")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.caption)
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 12) {
                Button("Choose Image…", action: choose)
                    .accessibilityLabel("Choose image for \(mode.title)")

                if slot.wallpaper != nil {
                    Button("Remove", action: remove)
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Remove image for \(mode.title)")
                }

                if slot.isBusy {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .disabled(slot.isBusy)
        }
        .frame(width: 236, alignment: .leading)
    }
}

private struct WallpaperPreview: View {
    let url: URL?
    let isConfigured: Bool
    let isUnavailable: Bool

    @State private var phase: Phase = .idle

    private enum Phase {
        case idle
        case loading
        case loaded(NSImage)
        case failed
    }

    var body: some View {
        ZStack {
            Color(nsColor: .controlBackgroundColor)

            if url != nil {
                switch phase {
                case .loaded(let image):
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                case .failed:
                    placeholder(symbol: "exclamationmark.triangle", text: "Image unavailable")
                case .idle, .loading:
                    ProgressView()
                        .controlSize(.small)
                }
            } else if isUnavailable {
                placeholder(symbol: "exclamationmark.triangle", text: "Image unavailable")
            } else if isConfigured {
                placeholder(symbol: "photo", text: "Preview unavailable")
            } else {
                Image(systemName: "photo")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
        }
        .task(id: url) {
            await load()
        }
    }

    private func placeholder(symbol: String, text: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .regular))
            Text(text)
                .font(.caption)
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
