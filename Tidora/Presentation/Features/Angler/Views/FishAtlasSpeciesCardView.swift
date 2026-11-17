import SwiftUI

/// Field-guide card overlay. The atlas list itself remains a normal navigation page.
struct FishAtlasSpeciesCardPopup: View {
    let stat: InsightsSpeciesStat
    var onDismiss: () -> Void
    @State private var photoPlayerSession: MediaPhotoPlayerSession?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.opacity(0.45)
                    .ignoresSafeArea()
                    .onTapGesture(perform: onDismiss)

                ScrollView(.vertical, showsIndicators: false) {
                    ZStack {
                        // Full-height clear hit target so taps outside the card dismiss.
                        Color.clear
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: proxy.size.height)
                            .contentShape(Rectangle())
                            .onTapGesture(perform: onDismiss)

                        FishAtlasSpeciesCardView(
                            stat: stat,
                            onAcknowledge: onDismiss,
                            photoPlayerSession: $photoPlayerSession
                        )
                            .frame(maxWidth: 374)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 24)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
                .allowsHitTesting(photoPlayerSession == nil)
            }
        }
        .mediaPhotoPlayer(session: $photoPlayerSession)
        .accessibilityAddTraits(.isModal)
    }
}

/// Pushed field-guide detail page (Figma node 1:2 — no modal popup).
struct FishAtlasSpeciesDetailPage: View {
    let stat: InsightsSpeciesStat
    @State private var photoPlayerSession: MediaPhotoPlayerSession?

    var body: some View {
        ScrollView {
            FishAtlasSpeciesCardView(stat: stat, photoPlayerSession: $photoPlayerSession)
                .frame(maxWidth: 374)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 14)
                .padding(.vertical, 24)
        }
        .tidoraSubpage("Field Guide", eyebrow: "ATLAS")
        .mediaPhotoPlayer(session: $photoPlayerSession)
    }
}

struct FishAtlasSpeciesCardView: View {
    let stat: InsightsSpeciesStat
    var onAcknowledge: (() -> Void)? = nil
    var photoPlayerSession: Binding<MediaPhotoPlayerSession?>?
    @State private var focusedPhotoID: String?
    /// Catch photo strip starts collapsed; user expands to browse.
    @State private var isCatchPhotosExpanded = false

    private enum Palette {
        static let cardFill = Color(red: 249 / 255, green: 248 / 255, blue: 241 / 255)
        static let border = Color(red: 215 / 255, green: 215 / 255, blue: 204 / 255)
        static let hairline = Color(red: 200 / 255, green: 206 / 255, blue: 195 / 255)
        static let panelBorder = Color(red: 203 / 255, green: 208 / 255, blue: 196 / 255)
        static let panelFill = Color(red: 253 / 255, green: 252 / 255, blue: 247 / 255)
        static let ink = Color(red: 37 / 255, green: 70 / 255, blue: 62 / 255)
        static let inkSoft = Color(red: 54 / 255, green: 87 / 255, blue: 78 / 255)
        static let muted = Color(red: 99 / 255, green: 115 / 255, blue: 109 / 255)
        static let mutedSoft = Color(red: 122 / 255, green: 135 / 255, blue: 128 / 255)
        static let accent = Color(red: 157 / 255, green: 92 / 255, blue: 70 / 255)
        static let value = Color(red: 40 / 255, green: 73 / 255, blue: 64 / 255)
        static let label = Color(red: 114 / 255, green: 128 / 255, blue: 121 / 255)
        static let body = Color(red: 93 / 255, green: 109 / 255, blue: 102 / 255)
        static let lure = Color(red: 85 / 255, green: 119 / 255, blue: 107 / 255)
        static let taxonomy = Color(red: 84 / 255, green: 112 / 255, blue: 104 / 255)
        static let status = Color(red: 93 / 255, green: 119 / 255, blue: 110 / 255)
        static let corner = Color(red: 38 / 255, green: 61 / 255, blue: 56 / 255)
        static let photoScrim = Color(red: 26 / 255, green: 49 / 255, blue: 44 / 255).opacity(0.58)
        static let photoWell = Color(red: 216 / 255, green: 222 / 255, blue: 215 / 255)
        static let shadow = Color(red: 31 / 255, green: 49 / 255, blue: 44 / 255).opacity(0.15)
    }

    /// Figma Article specimen panel 334×246 content box metrics.
    private enum SpecimenLayout {
        static let panelHeight: CGFloat = 246
        static let designWidth: CGFloat = 334
        /// FishSpecimen frame in Figma: x=8.25 y=62.23 w=313.5 h=139.05
        static let fish = CGRect(x: 8.25, y: 62.23, width: 313.5, height: 139.05)
        /// Group inset inside FishSpecimen: top 12.35%, right 3.23%, bottom 5.45%, left 0
        static let fishContentInsets = EdgeInsets(
            top: 0.1235,
            leading: 0,
            bottom: 0.0545,
            trailing: 0.0323
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            specimenSection
                .padding(.top, 14)
            statsRow
                .padding(.top, 13)
            if !catchPhotos.isEmpty {
                catchRecordsSection
                    .padding(.top, 16)
                    .padding(.bottom, 14)
            }
            lureAndIntroSection
                .padding(.vertical, 16)
            footer
        }
        .padding(.horizontal, 20)
        .padding(.top, 17)
        .padding(.bottom, 15)
        .onAppear {
            if focusedPhotoID == nil {
                focusedPhotoID = catchPhotos.first?.id
            }
        }
        .onChange(of: stat.id) { _, _ in
            focusedPhotoID = catchPhotos.first?.id
            isCatchPhotosExpanded = false
            photoPlayerSession?.wrappedValue = nil
        }
        .background {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Palette.cardFill)
                .overlay {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(Palette.border, lineWidth: 1)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.42), lineWidth: 5)
                        .padding(0.5)
                }
                .shadow(color: Palette.shadow, radius: 21, y: 9)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            Text("FIELD GUIDE")
                .font(.system(size: 8, weight: .regular, design: .monospaced))
                .tracking(0.48)
                .foregroundStyle(Palette.muted)
                .frame(width: 66, alignment: .leading)

            VStack(spacing: 4) {
                Text(stat.name)
                    .font(.system(size: 22, weight: .semibold, design: .serif))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.center)

                Text(scientificNameText)
                    .font(.system(size: 8, weight: .regular, design: .monospaced))
                    .tracking(0.64)
                    .foregroundStyle(Palette.mutedSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)

            Text(catalogNumberText)
                .font(.system(size: 8, weight: .regular, design: .monospaced))
                .tracking(0.48)
                .foregroundStyle(Palette.accent)
                .frame(width: 54, alignment: .trailing)
        }
        .padding(.bottom, 12)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Palette.hairline)
                .frame(height: 1)
        }
    }

    // MARK: - Specimen

    private var specimenSection: some View {
        GeometryReader { geo in
            let scaleX = geo.size.width / SpecimenLayout.designWidth
            let scaleY = geo.size.height / SpecimenLayout.panelHeight
            let fishFrame = CGRect(
                x: SpecimenLayout.fish.minX * scaleX,
                y: SpecimenLayout.fish.minY * scaleY,
                width: SpecimenLayout.fish.width * scaleX,
                height: SpecimenLayout.fish.height * scaleY
            )
            let inset = SpecimenLayout.fishContentInsets
            let artFrame = CGRect(
                x: fishFrame.minX + fishFrame.width * inset.leading,
                y: fishFrame.minY + fishFrame.height * inset.top,
                width: fishFrame.width * (1 - inset.leading - inset.trailing),
                height: fishFrame.height * (1 - inset.top - inset.bottom)
            )

            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(Palette.panelFill)

                Rectangle()
                    .strokeBorder(Palette.panelBorder, lineWidth: 1)

                Rectangle()
                    .strokeBorder(Palette.corner.opacity(0.08), lineWidth: 1)
                    .padding(7)

                cornerMarks

                specimenFishArt
                    .frame(width: artFrame.width, height: artFrame.height)
                    .position(x: artFrame.midX, y: artFrame.midY)

                HStack(spacing: 5) {
                    Image("atlas_field_guide_book")
                        .resizable()
                        .renderingMode(.template)
                        .scaledToFit()
                        .frame(width: 13, height: 13)
                        .foregroundStyle(Palette.status)

                    Text(stat.isUnlocked ? "Added to Collection" : "Not Logged Yet")
                        .font(.system(size: 9, weight: .regular))
                        .tracking(0.27)
                        .foregroundStyle(Palette.status)

                    Spacer(minLength: 0)

                    specimenTicks
                }
                .padding(.horizontal, 18)
                .padding(.top, 17)

                HStack(alignment: .bottom) {
                    Text(FishSpeciesFieldGuide.taxonomyLine(for: stat))
                        .font(.system(size: 9, weight: .regular))
                        .tracking(0.54)
                        .foregroundStyle(Palette.taxonomy)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Spacer(minLength: 8)

                    if stat.isUnlocked {
                        Text("Wild")
                            .font(.system(size: 9, weight: .regular))
                            .tracking(0.54)
                            .foregroundStyle(Palette.accent)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .overlay {
                                Rectangle()
                                    .strokeBorder(
                                        Color(red: 180 / 255, green: 193 / 255, blue: 182 / 255),
                                        lineWidth: 1
                                    )
                            }
                    }
                }
                .padding(.horizontal, 21)
                .padding(.bottom, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        .frame(height: SpecimenLayout.panelHeight)
        .clipShape(Rectangle())
    }

    @ViewBuilder
    private var specimenFishArt: some View {
        AtlasSpecimenArtwork(
            assetName: stat.assetName,
            isUnlocked: stat.isUnlocked
        )
    }

    private var specimenTicks: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(0..<5, id: \.self) { index in
                Rectangle()
                    .fill(Color(red: 99 / 255, green: 128 / 255, blue: 117 / 255).opacity(0.48))
                    .frame(width: 1, height: index == 2 ? 9 : 5)
            }
        }
    }

    private var cornerMarks: some View {
        ZStack {
            cornerMark(edges: [.top, .leading])
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            cornerMark(edges: [.top, .trailing])
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            cornerMark(edges: [.bottom, .leading])
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            cornerMark(edges: [.bottom, .trailing])
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        .padding(12)
        .opacity(0.6)
    }

    private func cornerMark(edges: [Edge]) -> some View {
        let size: CGFloat = 10
        return Path { path in
            if edges.contains(.top) && edges.contains(.leading) {
                path.move(to: CGPoint(x: 0, y: size))
                path.addLine(to: CGPoint(x: 0, y: 0))
                path.addLine(to: CGPoint(x: size, y: 0))
            } else if edges.contains(.top) && edges.contains(.trailing) {
                path.move(to: CGPoint(x: 0, y: 0))
                path.addLine(to: CGPoint(x: size, y: 0))
                path.addLine(to: CGPoint(x: size, y: size))
            } else if edges.contains(.bottom) && edges.contains(.leading) {
                path.move(to: CGPoint(x: 0, y: 0))
                path.addLine(to: CGPoint(x: 0, y: size))
                path.addLine(to: CGPoint(x: size, y: size))
            } else {
                path.move(to: CGPoint(x: 0, y: size))
                path.addLine(to: CGPoint(x: size, y: size))
                path.addLine(to: CGPoint(x: size, y: 0))
            }
        }
        .stroke(Palette.corner, lineWidth: 1)
        .frame(width: size, height: size)
    }

    // MARK: - Stats

    private var statsRow: some View {
        HStack(spacing: 0) {
            statCell(
                title: "Total Catch",
                value: stat.isUnlocked ? "\(stat.catchQuantity)" : "—",
                unit: "pcs"
            )
            Rectangle()
                .fill(Palette.panelBorder)
                .frame(width: 1)
            statCell(
                title: "Record Length",
                value: maxLengthValue,
                unit: "cm"
            )
            Rectangle()
                .fill(Palette.panelBorder)
                .frame(width: 1)
            statCell(
                title: "First Caught",
                value: firstCaughtValue,
                unit: "mo"
            )
        }
        .frame(height: 56)
        .overlay {
            Rectangle()
                .strokeBorder(Palette.panelBorder, lineWidth: 1)
        }
    }

    private func statCell(title: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 8, weight: .regular))
                .foregroundStyle(Palette.label)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            HStack(alignment: .lastTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 19, weight: .medium, design: .monospaced))
                    .tracking(-1.14)
                    .foregroundStyle(Palette.value)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Text(unit)
                    .font(.system(size: 8, weight: .medium, design: .monospaced))
                    .foregroundStyle(Palette.label)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, 7)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    // MARK: - Catch records

    private var catchRecordsSection: some View {
        VStack(alignment: .leading, spacing: isCatchPhotosExpanded ? 8 : 0) {
            Button {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    isCatchPhotosExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Text("Catch Records")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Palette.inkSoft)

                    Text(String(format: "%d", catchPhotos.count))
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Palette.accent)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Palette.accent.opacity(0.12))
                        .clipShape(Capsule())

                    Spacer(minLength: 0)

                    Text(photoCounterText)
                        .font(.system(size: 8, weight: .regular, design: .monospaced))
                        .tracking(0.48)
                        .foregroundStyle(Palette.accent)
                        .opacity(isCatchPhotosExpanded ? 1 : 0)
                        .allowsHitTesting(false)

                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Palette.muted)
                        .rotationEffect(.degrees(isCatchPhotosExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                isCatchPhotosExpanded ? "Collapse catch photos" : "Expand catch photos"
            )

            // Keep strip mounted and animate height so layout folds continuously.
            GeometryReader { geo in
                let gap: CGFloat = 7
                let visibleCount: CGFloat = 3
                let thumbWidth = max(72, (geo.size.width - gap * (visibleCount - 1)) / visibleCount)

                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: gap) {
                            ForEach(catchPhotos) { photo in
                                Button {
                                    openPhotoPlayer(startingAt: photo.id)
                                } label: {
                                    photoThumb(photo, highlighted: photo.id == focusedPhotoID)
                                        .frame(width: thumbWidth, height: 58)
                                }
                                .buttonStyle(.plain)
                                .id(photo.id)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .scrollPosition(id: $focusedPhotoID)
                    .opacity(isCatchPhotosExpanded ? 1 : 0)
                    .allowsHitTesting(isCatchPhotosExpanded)
            }
            .frame(height: isCatchPhotosExpanded ? 58 : 0, alignment: .top)
            .clipped()
        }
        .padding(.bottom, 14)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Palette.hairline)
                .frame(height: 1)
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: isCatchPhotosExpanded)
    }

    private func openPhotoPlayer(startingAt photoID: String) {
        guard let photoPlayerSession else { return }
        let items = catchPhotos.compactMap(MediaPhotoItem.from(catchPhoto:))
        guard !items.isEmpty else { return }
        focusedPhotoID = photoID
        withAnimation(.easeInOut(duration: 0.22)) {
            photoPlayerSession.wrappedValue = MediaPhotoPlayerSession(
                items: items,
                initialItemID: photoID
            )
        }
    }

    private func photoThumb(_ photo: InsightsCatchPhotoRef, highlighted: Bool) -> some View {
        ZStack(alignment: .bottomLeading) {
            CatchPhotoImage(
                fileName: photo.photoFileName,
                photoURL: photo.photoURL,
                assetName: photo.photoAssetName,
                contentMode: .fill
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            if let caption = photo.caption, !caption.isEmpty {
                Text(caption)
                    .font(.system(size: 8, weight: .regular))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Palette.photoScrim)
            }
        }
        .background(Palette.photoWell)
        .overlay {
            Rectangle()
                .strokeBorder(highlighted ? Palette.accent : .clear, lineWidth: 1)
        }
        .opacity(highlighted ? 1 : 0.7)
        .clipped()
    }

    // MARK: - Lure + intro

    private var lureAndIntroSection: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Preferred Bait")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.inkSoft)

                if displayBaits.isEmpty {
                    Text("—")
                        .font(.system(size: 9, weight: .regular))
                        .foregroundStyle(Palette.label)
                        .frame(maxWidth: .infinity, minHeight: 46, alignment: .topLeading)
                } else {
                    HStack(spacing: 0) {
                        ForEach(displayBaits) { bait in
                            baitItem(bait)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 46)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 14)
            .overlay(alignment: .trailing) {
                Rectangle()
                    .fill(Color(red: 211 / 255, green: 215 / 255, blue: 205 / 255))
                    .frame(width: 1)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Introduction")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Palette.inkSoft)

                Text(FishSpeciesBlurbs.text(for: stat))
                    .font(.system(size: 10, weight: .regular, design: .serif))
                    .foregroundStyle(Palette.body)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 15)
        }
        .padding(.bottom, 16)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Palette.hairline)
                .frame(height: 1)
        }
    }

    private func baitItem(_ bait: InsightsPreferredBait) -> some View {
        VStack(spacing: 3) {
            BaitCategoryIcon(category: bait.category, size: 23, color: Palette.lure)

            Text(shortBaitTitle(bait.title))
                .font(.system(size: 8, weight: .regular))
                .foregroundStyle(Palette.lure)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func shortBaitTitle(_ title: String) -> String {
        switch title {
        case "Maggots & Larvae": return "Maggots"
        case "Shrimp & Squid": return "Shrimp"
        case "Bread & Dough": return "Bread"
        case "Pellets & Boilies": return "Pellets"
        case "Artificial Lures": return "Lures"
        default: return title
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(recordRangeText)
                .font(.system(size: 8, weight: .regular, design: .monospaced))
                .tracking(0.48)
                .foregroundStyle(Color(red: 123 / 255, green: 137 / 255, blue: 129 / 255))

            Spacer(minLength: 0)

            if let onAcknowledge {
                Button(action: onAcknowledge) {
                    Text("Got it")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Palette.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Palette.panelFill)
                        .clipShape(Capsule())
                        .overlay {
                            Capsule()
                                .strokeBorder(Palette.panelBorder, lineWidth: 1)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Got it")
            } else {
                VStack(spacing: 2) {
                    Rectangle()
                        .fill(Color(red: 69 / 255, green: 97 / 255, blue: 88 / 255).opacity(0.4))
                        .frame(width: 23, height: 1)
                    Rectangle()
                        .fill(Color(red: 69 / 255, green: 97 / 255, blue: 88 / 255).opacity(0.4))
                        .frame(width: 23, height: 1)
                }
                .frame(height: 5)
            }
        }
        .frame(minHeight: 27, alignment: .center)
    }

    // MARK: - Derived

    private var scientificNameText: String {
        FishSpeciesFieldGuide.scientificName(forSpeciesID: stat.speciesID) ?? "—"
    }

    private var catalogNumberText: String {
        if let number = stat.catalogNumber {
            return String(format: "NO. %02d", number)
        }
        return "NO. —"
    }

    private var maxLengthValue: String {
        guard stat.isUnlocked, let max = stat.maxLengthCm else { return "—" }
        return String(format: "%.0f", max)
    }

    private var firstCaughtValue: String {
        guard let date = stat.firstCaughtAt else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yy.MM"
        return formatter.string(from: date)
    }

    private var catchPhotos: [InsightsCatchPhotoRef] {
        stat.photos
    }

    private var focusedPhotoIndex: Int {
        guard let focusedPhotoID,
              let index = catchPhotos.firstIndex(where: { $0.id == focusedPhotoID })
        else {
            return 0
        }
        return index
    }

    private var photoCounterText: String {
        let total = catchPhotos.count
        guard total > 0 else { return "00 / 00" }
        return String(format: "%02d / %02d", focusedPhotoIndex + 1, total)
    }

    private var displayBaits: [InsightsPreferredBait] {
        FishSpeciesPreferredBaits.preferredBaits(forSpeciesID: stat.speciesID)
    }

    private var recordRangeText: String {
        let calendar = Calendar.current
        if let first = stat.firstCaughtAt, let last = stat.lastCaughtAt {
            let y0 = calendar.component(.year, from: first)
            let y1 = calendar.component(.year, from: last)
            if y0 == y1 {
                return "RECORD \(y0)"
            }
            return "RECORD \(y0)—\(y1)"
        }
        let year = calendar.component(.year, from: Date())
        return "RECORD \(year)"
    }
}
