import ARKit
import PhotosUI
import SwiftUI
import UIKit

struct CollectCatchOverlay: View {
    @Bindable var viewModel: WorkbenchViewModel
    @State private var photoItem: PhotosPickerItem?
    @State private var previewImage: UIImage?
    @State private var showSpeciesCatalog = false
    @State private var showCamera = false
    @State private var cameraUnavailableAlert = false

    private var system: MeasurementSystemPreference {
        viewModel.measurementSystem
    }

    private var selectedSpeciesTitle: String {
        if viewModel.useUnknownSpecies {
            return "Unknown Species"
        }
        if viewModel.useOtherSpecies {
            let trimmed = viewModel.customSpeciesName.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Other Species" : trimmed
        }
        if let species = FishSpeciesCatalog.species(id: viewModel.selectedSpeciesID) {
            return species.name
        }
        return "Choose from catalog"
    }

    private var hasSpeciesSelection: Bool {
        viewModel.useUnknownSpecies || viewModel.useOtherSpecies || viewModel.selectedSpeciesID != nil
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture {
                    viewModel.dismissCollectCatch()
                }

            VStack(spacing: 0) {
                header
                Divider().overlay(WorkbenchTheme.hairline)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        autoContextRow
                        photoCard
                        photoAssistCard
                        speciesCard
                        measurementsCard

                        if let error = viewModel.errorMessage {
                            Text(error)
                                .font(.system(size: 13))
                                .foregroundStyle(.red)
                        }
                    }
                    .padding(16)
                }
                .frame(maxHeight: 480)

                Divider().overlay(WorkbenchTheme.hairline)
                footer
            }
            .frame(maxWidth: 360)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: .black.opacity(0.22), radius: 28, y: 12)
            .padding(.horizontal, 22)
            .transition(.scale(scale: 0.94).combined(with: .opacity))
            .dismissKeyboardOnOutsideTap()
        }
        .onChange(of: photoItem) { _, item in
            Task { await loadPhoto(item) }
        }
        .onAppear {
            if let data = viewModel.catchPhotoData {
                previewImage = UIImage(data: data)
            }
        }
        .sheet(isPresented: $showSpeciesCatalog) {
            SpeciesCatalogPicker(
                selectedSpeciesID: viewModel.selectedSpeciesID,
                isUnknownSelected: viewModel.useUnknownSpecies,
                isOtherSelected: viewModel.useOtherSpecies,
                onSelectSpecies: { species in
                    viewModel.selectCatchSpecies(species)
                    showSpeciesCatalog = false
                },
                onSelectUnknown: {
                    viewModel.selectUnknownCatchSpecies()
                    showSpeciesCatalog = false
                },
                onSelectOther: {
                    viewModel.selectOtherCatchSpecies()
                    showSpeciesCatalog = false
                },
                onClose: { showSpeciesCatalog = false }
            )
        }
        .fullScreenCover(isPresented: $showCamera) {
            Group {
                if ARWorldTrackingConfiguration.isSupported {
                    SmartCatchCameraView(
                        onCapture: { result in
                            applyCapturedImage(result.image, measuredLengthCm: result.measuredLengthCm)
                            showCamera = false
                        },
                        onCancel: { showCamera = false }
                    )
                } else {
                    CameraCaptureView(
                        onCapture: { image in
                            applyCapturedImage(image, measuredLengthCm: nil)
                            showCamera = false
                        },
                        onCancel: { showCamera = false }
                    )
                }
            }
            .ignoresSafeArea()
        }
        .alert("Camera Unavailable", isPresented: $cameraUnavailableAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This device cannot take photos right now.")
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(WorkbenchTheme.mint.opacity(0.28))
                    .frame(width: 36, height: 36)
                WorkbenchIcon(icon: .fishingPole, size: 18, color: WorkbenchTheme.ink)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Collect Catch")
                    .font(.system(size: 18, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text("Photo · species · measurements")
                    .font(.system(size: 12))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }

            Spacer()

            Button {
                viewModel.dismissCollectCatch()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(width: 30, height: 30)
                    .background(WorkbenchTheme.pageBackground)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    private var autoContextRow: some View {
        HStack(spacing: 0) {
            contextCell(icon: .reviewTimer, text: timeText(viewModel.caughtAt))
            verticalDivider
            contextCell(
                icon: .lure,
                baitCategory: viewModel.currentLure.category,
                text: viewModel.collectCatchBaitLabel
            )
            verticalDivider
            contextCell(
                icon: .method,
                method: FishingMethodOption.option(named: viewModel.collectCatchMethodLabel),
                text: viewModel.collectCatchMethodLabel
            )
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var verticalDivider: some View {
        Rectangle()
            .fill(WorkbenchTheme.hairline)
            .frame(width: 1, height: 28)
    }

    private func contextCell(
        icon: WorkbenchAssetIcon,
        method: FishingMethodOption? = nil,
        baitCategory: BaitCategory? = nil,
        text: String
    ) -> some View {
        VStack(spacing: 5) {
            if let method {
                FishingMethodIcon(method: method, size: 18)
            } else if let baitCategory {
                BaitCategoryIcon(category: baitCategory, size: 14, color: WorkbenchTheme.deepSea)
            } else {
                WorkbenchIcon(icon: icon, size: 13, color: WorkbenchTheme.deepSea)
            }
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel(text)
    }

    private var photoCard: some View {
        let photoRequired = viewModel.requiresCatchPhotoForChallenge
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                sectionLabel(icon: .camera, title: photoRequired ? "Photo · Required" : "Photo")
                Spacer(minLength: 0)
            }

            ZStack(alignment: .bottom) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(WorkbenchTheme.pageBackground)

                    if let previewImage {
                        Image(uiImage: previewImage)
                            .resizable()
                            .scaledToFit()
                            .padding(10)
                    } else {
                        Text(photoRequired ? "Photo required for this challenge" : "Capture or choose a photo")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(WorkbenchTheme.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 28)
                    }
                }
                .frame(height: 150)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(
                            photoRequired && previewImage == nil
                                ? WorkbenchTheme.deepSea.opacity(0.45)
                                : Color.clear,
                            lineWidth: 1.2
                        )
                }

                HStack(spacing: 8) {
                    photoActionButton(title: "Camera", icon: .camera) {
                        openCamera()
                    }

                    PhotosPicker(selection: $photoItem, matching: .images) {
                        photoActionLabel(title: "Library", icon: .image)
                    }
                    .buttonStyle(.plain)

                    if previewImage != nil {
                        Button {
                            photoItem = nil
                            previewImage = nil
                            viewModel.setCatchPhotoData(nil)
                        } label: {
                            Text("Remove")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(WorkbenchTheme.secondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(WorkbenchTheme.surface.opacity(0.92))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(10)
            }

            Text(
                photoRequired
                    ? "This challenge requires a catch photo before you can save."
                    : "Smart Camera can suggest species and length. You can edit anything after."
            )
                .font(.system(size: 11))
                .foregroundStyle(WorkbenchTheme.secondary)
        }
    }

    @ViewBuilder
    private var photoAssistCard: some View {
        if viewModel.isAnalyzingCatchPhoto || viewModel.catchPhotoSuggestionSummary != nil {
            HStack(alignment: .top, spacing: 10) {
                if viewModel.isAnalyzingCatchPhoto {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    WorkbenchIcon(icon: .fish, size: 14, color: WorkbenchTheme.deepSea)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.isAnalyzingCatchPhoto ? "Analyzing photo…" : "Photo assist")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                    if let summary = viewModel.catchPhotoSuggestionSummary {
                        Text(summary)
                            .font(.system(size: 12))
                            .foregroundStyle(WorkbenchTheme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if viewModel.catchPhotoSuggestion?.hasSuggestion == true {
                        Text("Fields were filled for you — change them anytime.")
                            .font(.system(size: 11))
                            .foregroundStyle(WorkbenchTheme.deepSea)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(WorkbenchTheme.mint.opacity(0.18))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var speciesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel(icon: .fish, title: "Species")

            Button {
                showSpeciesCatalog = true
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(hasSpeciesSelection ? WorkbenchTheme.mint.opacity(0.28) : WorkbenchTheme.pageBackground)
                            .frame(width: 44, height: 44)
                        SpeciesIllustrationView(
                            assetName: FishSpeciesCatalog.illustrationAssetName(
                                speciesID: viewModel.selectedSpeciesID,
                                isUnknown: viewModel.useUnknownSpecies,
                                isOther: viewModel.useOtherSpecies
                            ) ?? viewModel.selectedCatalogSpecies?.assetName,
                            fallbackIcon: viewModel.selectedCatalogSpecies?.iconKind.workbenchIcon ?? .fish,
                            size: 34
                        )
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(selectedSpeciesTitle)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(hasSpeciesSelection ? WorkbenchTheme.ink : WorkbenchTheme.secondary)
                            .lineLimit(1)
                        Text(
                            viewModel.selectedCatchPrefersCount
                                ? "Other catch · count & photo"
                                : "Open species catalog"
                        )
                            .font(.system(size: 12))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }

                    Spacer()

                    WorkbenchIcon(icon: .chevron, size: 14, color: WorkbenchTheme.secondary)
                }
                .padding(12)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(hasSpeciesSelection ? WorkbenchTheme.mint.opacity(0.55) : Color.clear, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            if viewModel.useOtherSpecies {
                HStack(spacing: 10) {
                    WorkbenchIcon(icon: .fish, size: 14, color: WorkbenchTheme.deepSea)
                    TextField("Enter species name (optional)", text: $viewModel.customSpeciesName)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .textInputAutocapitalization(.words)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }

    private var measurementsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if viewModel.selectedCatchPrefersCount {
                sectionLabel(icon: .shell, title: "Count & Optional Size")
                measurementField(
                    icon: .fishTank,
                    title: "Quantity",
                    unit: "pcs",
                    text: $viewModel.quantityText
                )
                Text("Length and weight are optional for other catches.")
                    .font(.system(size: 12))
                    .foregroundStyle(WorkbenchTheme.secondary)
            } else {
                sectionLabel(icon: .ruler, title: "Measurements")
            }

            HStack(spacing: 10) {
                measurementField(
                    icon: .ruler,
                    title: viewModel.selectedCatchPrefersCount ? "Length (optional)" : "Length",
                    unit: CatchMeasurementConverter.lengthUnitLabel(system: system),
                    text: $viewModel.lengthText
                )
                measurementField(
                    icon: .weight,
                    title: viewModel.selectedCatchPrefersCount ? "Weight (optional)" : "Weight",
                    unit: CatchMeasurementConverter.weightUnitLabel(system: system),
                    text: $viewModel.weightText
                )
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button {
                viewModel.dismissCollectCatch()
            } label: {
                Text("Cancel")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(WorkbenchTheme.pageBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                viewModel.saveCatch()
            } label: {
                HStack(spacing: 8) {
                    WorkbenchIcon(icon: .fishingPole, size: 16, color: WorkbenchTheme.ink)
                    Text("Save Catch")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundStyle(WorkbenchTheme.ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    canSaveCatch
                        ? WorkbenchTheme.mint
                        : WorkbenchTheme.mint.opacity(0.45)
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!canSaveCatch)
        }
        .padding(16)
    }

    private var canSaveCatch: Bool {
        if viewModel.requiresCatchPhotoForChallenge {
            return viewModel.catchPhotoData != nil
        }
        return true
    }

    private func sectionLabel(icon: WorkbenchAssetIcon, title: String) -> some View {
        HStack(spacing: 6) {
            WorkbenchIcon(icon: icon, size: 13, color: WorkbenchTheme.deepSea)
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(WorkbenchTheme.secondary)
        }
    }

    private func measurementField(
        icon: WorkbenchAssetIcon,
        title: String,
        unit: String,
        text: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                WorkbenchIcon(icon: icon, size: 13, color: WorkbenchTheme.deepSea)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
            HStack(spacing: 8) {
                TextField("0", text: text)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text(unit)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(WorkbenchTheme.deepSea)
                    .accessibilityLabel("Unit \(unit)")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background(WorkbenchTheme.pageBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func photoActionButton(title: String, icon: WorkbenchAssetIcon, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            photoActionLabel(title: title, icon: icon)
        }
        .buttonStyle(.plain)
    }

    private func photoActionLabel(title: String, icon: WorkbenchAssetIcon) -> some View {
        HStack(spacing: 6) {
            WorkbenchIcon(icon: icon, size: 13, color: WorkbenchTheme.ink)
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(WorkbenchTheme.surface.opacity(0.94))
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.06), radius: 4, y: 1)
    }

    private func openCamera() {
        if ARWorldTrackingConfiguration.isSupported {
            showCamera = true
            return
        }
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            cameraUnavailableAlert = true
            return
        }
        showCamera = true
    }

    private func applyCapturedImage(_ image: UIImage, measuredLengthCm: Double?) {
        let compressed = compressJPEG(image) ?? image.jpegData(compressionQuality: 0.82)
        previewImage = image
        viewModel.setCatchPhotoData(compressed)
        photoItem = nil
        Task {
            await viewModel.analyzeCatchPhoto(image, measuredLengthCm: measuredLengthCm)
        }
    }

    private func timeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }

    @MainActor
    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        do {
            if let data = try await item.loadTransferable(type: Data.self) {
                let compressed = compressJPEG(data) ?? data
                let image = UIImage(data: compressed)
                previewImage = image
                viewModel.setCatchPhotoData(compressed)
                if let image {
                    await viewModel.analyzeCatchPhoto(image, measuredLengthCm: nil)
                }
            }
        } catch {
            viewModel.errorMessage = "Could not load the selected photo."
        }
    }

    private func compressJPEG(_ data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return data }
        return compressJPEG(image)
    }

    private func compressJPEG(_ image: UIImage) -> Data? {
        let maxDimension: CGFloat = 1600
        let size = image.size
        let scale = min(1, maxDimension / max(size.width, size.height, 1))
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return rendered.jpegData(compressionQuality: 0.82)
    }
}
