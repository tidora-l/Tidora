import SwiftUI

/// One photo the in-app media player can open (local file, remote URL, or asset).
struct MediaPhotoItem: Identifiable, Equatable, Hashable {
    let id: String
    var fileName: String?
    var photoURL: String?
    var assetName: String?
    var caption: String?

    init(
        id: String = UUID().uuidString,
        fileName: String? = nil,
        photoURL: String? = nil,
        assetName: String? = nil,
        caption: String? = nil
    ) {
        self.id = id
        self.fileName = CatchEntry.normalizedPhotoPath(fileName)
        self.photoURL = CatchEntry.normalizedPhotoPath(photoURL)
        self.assetName = CatchEntry.normalizedPhotoAssetName(assetName)
        let trimmedCaption = caption?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.caption = (trimmedCaption?.isEmpty == false) ? trimmedCaption : nil
    }

    var hasDisplayableContent: Bool {
        fileName != nil || photoURL != nil || assetName != nil
    }

    static func from(catchPhoto: InsightsCatchPhotoRef) -> MediaPhotoItem? {
        let item = MediaPhotoItem(
            id: catchPhoto.id,
            fileName: catchPhoto.photoFileName,
            photoURL: catchPhoto.photoURL,
            assetName: catchPhoto.photoAssetName,
            caption: catchPhoto.caption
        )
        return item.hasDisplayableContent ? item : nil
    }

    static func from(catchEntry: CatchEntry) -> MediaPhotoItem? {
        guard catchEntry.hasRealPhoto else { return nil }
        return MediaPhotoItem(
            id: catchEntry.id,
            fileName: catchEntry.photoFileName,
            photoURL: catchEntry.photoURL,
            assetName: catchEntry.photoAssetName,
            caption: catchEntry.isUnknownSpecies ? "Unknown Species" : catchEntry.speciesName
        )
    }

    static func from(catchEntries: [CatchEntry]) -> [MediaPhotoItem] {
        catchEntries.compactMap(Self.from(catchEntry:))
    }
}

/// Presentation payload for the full-screen media photo player.
struct MediaPhotoPlayerSession: Identifiable, Equatable {
    let id: String
    let items: [MediaPhotoItem]
    var initialItemID: String?

    init(items: [MediaPhotoItem], initialItemID: String? = nil) {
        self.id = UUID().uuidString
        self.items = items.filter(\.hasDisplayableContent)
        self.initialItemID = initialItemID
    }

    static func single(_ item: MediaPhotoItem) -> MediaPhotoPlayerSession? {
        guard item.hasDisplayableContent else { return nil }
        return MediaPhotoPlayerSession(items: [item], initialItemID: item.id)
    }
}

/// Full-screen photo player: swipe pages, pinch-zoom, caption, dismiss.
struct MediaPhotoPlayer: View {
    let session: MediaPhotoPlayerSession
    var onClose: () -> Void

    @State private var currentID: String?
    @State private var chromeVisible = true

    private var items: [MediaPhotoItem] { session.items }

    private var currentIndex: Int {
        guard let currentID,
              let index = items.firstIndex(where: { $0.id == currentID })
        else {
            return 0
        }
        return index
    }

    private var currentItem: MediaPhotoItem? {
        guard items.indices.contains(currentIndex) else { return items.first }
        return items[currentIndex]
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if items.isEmpty {
                Text("No photo")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
            } else {
                TabView(selection: $currentID) {
                    ForEach(items) { item in
                        MediaPhotoPlayerPage(item: item) {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                chromeVisible.toggle()
                            }
                        }
                        .tag(Optional(item.id))
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }

            VStack(spacing: 0) {
                topChrome
                    .opacity(chromeVisible ? 1 : 0)
                Spacer(minLength: 0)
                bottomChrome
                    .opacity(chromeVisible ? 1 : 0)
            }
            .allowsHitTesting(chromeVisible)
            .animation(.easeInOut(duration: 0.2), value: chromeVisible)
        }
        .statusBarHidden(true)
        .onAppear {
            currentID = session.initialItemID ?? items.first?.id
        }
        .accessibilityAddTraits(.isModal)
    }

    private var topChrome: some View {
        HStack(spacing: 12) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Color.white.opacity(0.16))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")

            Spacer(minLength: 0)

            if items.count > 1 {
                Text(String(format: "%02d / %02d", currentIndex + 1, items.count))
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.white.opacity(0.14))
                    .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(
            LinearGradient(
                colors: [.black.opacity(0.55), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .top)
        )
    }

    private var bottomChrome: some View {
        VStack(spacing: 8) {
            if let caption = currentItem?.caption, !caption.isEmpty {
                Text(caption)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }

            if items.count > 1 {
                HStack(spacing: 6) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, _ in
                        Capsule()
                            .fill(index == currentIndex ? Color.white : Color.white.opacity(0.35))
                            .frame(width: index == currentIndex ? 16 : 6, height: 6)
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: currentIndex)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 28)
        .background(
            LinearGradient(
                colors: [.clear, .black.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }
}

private struct MediaPhotoPlayerPage: View {
    let item: MediaPhotoItem
    var onSingleTap: () -> Void

    @State private var scale: CGFloat = 1
    @State private var baseScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero

    var body: some View {
        GeometryReader { proxy in
            CatchPhotoImage(
                fileName: item.fileName,
                photoURL: item.photoURL,
                assetName: item.assetName,
                contentMode: .fit
            )
            .scaleEffect(scale)
            .offset(offset)
            .frame(width: proxy.size.width, height: proxy.size.height)
            .contentShape(Rectangle())
            .gesture(magnifyGesture)
            .simultaneousGesture(dragGesture)
            .onTapGesture(count: 2, perform: toggleZoom)
            .onTapGesture(count: 1, perform: onSingleTap)
            .onChange(of: item.id) { _, _ in
                resetTransform()
            }
        }
    }

    private var magnifyGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                scale = min(4, max(1, baseScale * value.magnification))
            }
            .onEnded { _ in
                if scale < 1.05 {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        resetTransform()
                    }
                } else {
                    baseScale = scale
                }
            }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard scale > 1.05 else { return }
                offset = CGSize(
                    width: baseOffset.width + value.translation.width,
                    height: baseOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                guard scale > 1.05 else { return }
                baseOffset = offset
            }
    }

    private func toggleZoom() {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            if scale > 1.05 {
                resetTransform()
            } else {
                scale = 2.2
                baseScale = 2.2
            }
        }
    }

    private func resetTransform() {
        scale = 1
        baseScale = 1
        offset = .zero
        baseOffset = .zero
    }
}

extension View {
    /// Presents the shared media photo player above the current view.
    func mediaPhotoPlayer(session: Binding<MediaPhotoPlayerSession?>) -> some View {
        overlay {
            if let active = session.wrappedValue, !active.items.isEmpty {
                MediaPhotoPlayer(session: active) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        session.wrappedValue = nil
                    }
                }
                .transition(.opacity)
                .zIndex(999)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: session.wrappedValue?.id)
    }
}
