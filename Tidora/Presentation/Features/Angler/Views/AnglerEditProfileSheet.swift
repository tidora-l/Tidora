import PhotosUI
import SwiftUI
import UIKit

struct AnglerEditProfileSheet: View {
    let initialName: String
    let initialSignature: String
    let currentAvatar: UIImage?
    var onSave: (String, String, Data?) -> Void
    var onClearAvatar: () -> Void

    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Field?
    @State private var name: String = ""
    @State private var signature: String = ""
    @State private var pickerItem: PhotosPickerItem?
    @State private var previewImage: UIImage?
    @State private var pendingJPEG: Data?
    @State private var didClearAvatar = false

    private enum Field {
        case name
        case signature
    }

    private var hasPhoto: Bool {
        previewImage != nil || (currentAvatar != nil && !didClearAvatar)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var signatureRemaining: Int {
        max(0, AnglerViewModel.signatureMaxLength - signature.count)
    }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 22) {
                    avatarCard
                    nicknameCard
                    signatureCard
                    tipCard
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .fontWeight(.medium)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if didClearAvatar {
                            onClearAvatar()
                        }
                        onSave(name, signature, pendingJPEG)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
            }
            .dismissKeyboardOnOutsideTap()
            .onAppear {
                name = initialName == "Guest angler" ? "" : initialName
                signature = AnglerViewModel.normalizedSignature(initialSignature)
                previewImage = currentAvatar
                didClearAvatar = false
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        let jpeg = ImageCompressor.jpegData(from: image, options: .profile)
                        await MainActor.run {
                            previewImage = image
                            pendingJPEG = jpeg
                            didClearAvatar = false
                        }
                    }
                }
            }
            .onChange(of: signature) { _, value in
                if value.count > AnglerViewModel.signatureMaxLength {
                    signature = String(value.prefix(AnglerViewModel.signatureMaxLength))
                }
            }
        }
    }

    private var avatarCard: some View {
        VStack(spacing: 18) {
            ZStack(alignment: .bottomTrailing) {
                avatarPreview
                    .frame(width: 112, height: 112)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(WorkbenchTheme.surface, lineWidth: 4)
                    )
                    .shadow(color: .black.opacity(0.12), radius: 16, y: 8)

                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(WorkbenchTheme.deepSea)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(WorkbenchTheme.surface, lineWidth: 3))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Choose photo")
            }

            HStack(spacing: 10) {
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("Choose Photo", systemImage: "photo")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(WorkbenchTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                if hasPhoto {
                    Button {
                        previewImage = nil
                        pendingJPEG = nil
                        pickerItem = nil
                        didClearAvatar = true
                    } label: {
                        Label("Remove", systemImage: "trash")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color(red: 0.78, green: 0.24, blue: 0.24))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color(red: 0.78, green: 0.24, blue: 0.24).opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(WorkbenchTheme.hairline, lineWidth: 1)
        )
    }

    private var nicknameCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("NICKNAME")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.9)
                .foregroundStyle(WorkbenchTheme.secondary)

            TextField("Your display name", text: $name)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
                .focused($focusedField, equals: .name)
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(
                            focusedField == .name ? WorkbenchTheme.mint.opacity(0.7) : Color.clear,
                            lineWidth: 1.5
                        )
                )

            Text("Shown on challenges, records, and your angler profile.")
                .font(.system(size: 12))
                .foregroundStyle(WorkbenchTheme.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(WorkbenchTheme.hairline, lineWidth: 1)
        )
    }

    private var signatureCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("SIGNATURE")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.9)
                    .foregroundStyle(WorkbenchTheme.secondary)
                Spacer()
                Text("\(signatureRemaining) left")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }

            TextField("A short line about you", text: $signature)
                .textInputAutocapitalization(.sentences)
                .autocorrectionDisabled()
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(WorkbenchTheme.ink)
                .focused($focusedField, equals: .signature)
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(
                            focusedField == .signature ? WorkbenchTheme.mint.opacity(0.7) : Color.clear,
                            lineWidth: 1.5
                        )
                )

            Text("Shown under your email on the Angler page. Up to \(AnglerViewModel.signatureMaxLength) characters.")
                .font(.system(size: 12))
                .foregroundStyle(WorkbenchTheme.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(WorkbenchTheme.hairline, lineWidth: 1)
        )
    }

    private var tipCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.deepSea.opacity(0.75))
                .padding(.top, 1)

            Text("When signed in, nickname and signature sync to your Tidora account. Photos upload separately.")
                .font(.system(size: 13))
                .foregroundStyle(WorkbenchTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.mint.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var avatarPreview: some View {
        if let previewImage {
            Image(uiImage: previewImage)
                .resizable()
                .scaledToFill()
        } else if let currentAvatar, !didClearAvatar {
            Image(uiImage: currentAvatar)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                WorkbenchTheme.deepSea.opacity(0.92)
                Image("icon-app")
                    .resizable()
                    .scaledToFill()
                    .opacity(0.92)
            }
        }
    }
}
