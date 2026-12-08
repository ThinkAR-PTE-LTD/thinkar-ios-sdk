import AVKit
import SwiftUI
import ThinkARKit

/// Photos and videos copied from the glass to this phone (``GlassCapability/album``).
/// The glass deletes each file it sends, so the copies in Documents/Glass album are
/// the only ones. The network is kept in memory only.
struct AlbumView: View {
    @Environment(ObservableGlass.self) private var glass
    @State private var networkName = ""
    @State private var password = ""
    @State private var counts: GlassAlbumCounts?
    @State private var progress: GlassAlbumCopyProgress?
    @State private var lastResult: GlassAlbumCopyResult?
    @State private var files: [GlassAlbumFile] = []
    @State private var copying: Task<Void, Never>?
    @State private var opened: GlassAlbumFile?
    @State private var call = CallStatus()

    private var album: GlassAlbum { glass.client.album }
    private var isCopying: Bool { copying != nil }

    var body: some View {
        Form {
            Section {
                TextField("Network name", text: $networkName)
                    .textContentType(.none)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                SecureField("Password", text: $password)
            } header: {
                Text("Wi-Fi")
            } footer: {
                Text("The glass needs a 2.4 GHz network, and this phone must be on the same one.")
            }

            Section("On the glass") {
                if let counts {
                    LabeledContent("Photos", value: "\(counts.photos)")
                    LabeledContent("Videos", value: "\(counts.videos)")
                } else {
                    Text("Waiting for the glass…").foregroundStyle(.secondary)
                }
            }

            Section {
                if isCopying {
                    CopyProgressRow(progress: progress)
                    Button("Stop", role: .destructive) { copying?.cancel() }
                } else {
                    Button("Copy to this phone", action: startCopy)
                        .disabled(networkName.isEmpty)
                }
                if let lastResult, !isCopying {
                    Text(Self.summary(of: lastResult))
                        .foregroundStyle(lastResult.stop == nil ? Theme.good : Theme.busy)
                }
            } footer: {
                Text("The glass deletes each file once it has sent it.")
            }

            if !files.isEmpty {
                Section("On this phone") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: Theme.Size.albumTile), spacing: Theme.Spacing.small)],
                              spacing: Theme.Spacing.small) {
                        ForEach(files, id: \.file) { file in
                            Button { opened = file } label: { AlbumTile(file: file) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, Theme.Spacing.small)
                }
            }

            CallErrorRow(status: call)
        }
        .navigationTitle("Album")
        .sheet(item: $opened) { file in AlbumFileSheet(file: file) }
        // ThinkARKit keeps the counts up to date, after a copy too, and clears them when the glass goes.
        .task { for await update in album.countUpdates { counts = update } }
        .onDisappear { copying?.cancel() }
    }

    private func startCopy() {
        let network = GlassWifiNetwork(name: networkName, password: password)
        progress = nil
        lastResult = nil
        copying = Task {
            await call.run {
                // The callbacks arrive on the main actor.
                let result = try await album.copyToPhone(
                    into: Self.folder,
                    over: network,
                    onCopied: { file in Task { @MainActor in files.append(file) } },
                    progress: { step in Task { @MainActor in progress = step } }
                )
                lastResult = result
            }
            copying = nil
        }
    }

    private static var folder: URL {
        URL.documentsDirectory.appendingPathComponent("Glass album", isDirectory: true)
    }

    private static func summary(of result: GlassAlbumCopyResult) -> String {
        var text = "Copied \(result.files.count) of \(result.total)."
        if result.failed > 0 { text += " \(result.failed) failed." }
        if let stop = result.stop { text += " Stopped: \(reason(stop))." }
        return text
    }

    private static func reason(_ stop: GlassAlbumCopyStop) -> String {
        switch stop {
        case .wifiRefused: "the glass would not join the network"
        case .noAddress: "the glass got no address; check the password and that it is 2.4 GHz"
        case .phoneWifiNotTaken: "the glass did not take the phone's Wi-Fi"
        case .socket: "this phone could not reach the glass; is it on the same network?"
        case .linkLost: "the link dropped"
        case .storage: "this phone could not save a file; is it full?"
        case .cancelled: "you stopped it"
        @unknown default: "something went wrong"
        }
    }
}

extension GlassAlbumFile: @retroactive Identifiable {
    public var id: URL { file }
}

/// Which file of how many, and how far through it.
private struct CopyProgressRow: View {
    let progress: GlassAlbumCopyProgress?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            Text(label)
            if let progress, progress.phase == .copying, progress.fileSize > 0 {
                ProgressView(value: Double(progress.fileBytes), total: Double(progress.fileSize))
            } else {
                ProgressView().frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var label: String {
        guard let progress else { return "Starting…" }
        switch progress.phase {
        case .connecting: return "Glass joining Wi-Fi…"
        case .listing: return "Listing the files…"
        case .copying: return "Copying \(min(progress.done + 1, progress.total)) of \(progress.total)"
        case .converting: return "Converting video \(min(progress.done + 1, progress.total)) of \(progress.total)"
        @unknown default: return "Working…"
        }
    }
}

/// A square picture of the file: the photo, or the video's cover with its length.
private struct AlbumTile: View {
    let file: GlassAlbumFile

    var body: some View {
        Color(.secondarySystemBackground)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image = UIImage(contentsOfFile: (file.kind == .photo ? file.file : file.cover)?.path ?? "") {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: file.kind == .photo ? "photo" : "video").foregroundStyle(.secondary)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
            .overlay(alignment: .bottomLeading) {
                if let duration = file.duration {
                    Label(duration.formatted(.time(pattern: .minuteSecond)), systemImage: "play.fill")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(Theme.Spacing.small)
                        .shadow(radius: Theme.Size.tileShadow)
                }
            }
            .overlay(alignment: .topTrailing) {
                if !file.intact || !file.playable {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Theme.busy)
                        .padding(Theme.Spacing.small)
                        .shadow(radius: Theme.Size.tileShadow)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var text = file.kind == .photo ? "Photo" : "Video"
        text += ", " + file.takenAt.formatted(date: .abbreviated, time: .shortened)
        if !file.intact { text += ", not all of it arrived" }
        if !file.playable { text += ", cannot be played" }
        return text
    }
}

/// One copied file, large, with what the glass said about it.
private struct AlbumFileSheet: View {
    let file: GlassAlbumFile
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if file.kind == .video, file.playable {
                        VideoPlayer(player: AVPlayer(url: file.file))
                            .aspectRatio(Theme.Size.videoAspect, contentMode: .fit)
                    } else if let image = UIImage(contentsOfFile: (file.kind == .photo ? file.file : file.cover)?.path ?? "") {
                        Image(uiImage: image).resizable().scaledToFit()
                    }
                }
                .listRowInsets(EdgeInsets())
                Section {
                    LabeledContent("Taken", value: file.takenAt.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent("Size", value: Int64(file.size).formatted(.byteCount(style: .file)))
                    if let width = file.width, let height = file.height {
                        LabeledContent("Picture", value: "\(width) × \(height)")
                    }
                    LabeledContent("Glass name", value: file.name)
                    if !file.intact {
                        Label("Not all of it arrived. Kept anyway: the glass has deleted its copy.",
                              systemImage: "exclamationmark.triangle")
                            .foregroundStyle(Theme.busy)
                    }
                    if !file.playable {
                        Label("This video could not be turned into an MP4. The glass's own file is kept.",
                              systemImage: "exclamationmark.triangle")
                            .foregroundStyle(Theme.busy)
                    }
                }
                Section {
                    ShareLink(item: file.file) { Label("Share or save", systemImage: "square.and.arrow.up") }
                }
            }
            .navigationTitle(file.kind == .photo ? "Photo" : "Video")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
