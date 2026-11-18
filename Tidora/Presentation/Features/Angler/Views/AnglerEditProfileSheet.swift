import PhotosUI
import SwiftUI
import UIKit

struct AnglerEditProfileSheet: View {
    let initialName: String
    let currentAvatar: UIImage?
    var onSave: (String, Data?) -> Void
    var onClearAvatar: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var pickerItem: PhotosPickerItem?
    @State private var previewImage: UIImage?
    @State private var pendingJPEG: Data?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        avatarPreview
                            .frame(width: 96, height: 96)
                            .clipShape(Circle())
                        Spacer()
                    }
                    .listRowBackground(Color.clear)

                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Text("Choose Photo")
                    }
                    if previewImage != nil || currentAvatar != nil {
                        Button("Remove Photo", role: .destructive) {
                            previewImage = nil
                            pendingJPEG = nil
                            onClearAvatar()
                        }
                    }
                }

                Section("Nickname") {
                    TextField("Guest angler", text: $name)
                        .textInputAutocapitalization(.words)
                }

                Section {
                    Text("Edits stay on this iPhone. Sign-in does not overwrite your local nickname.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(name, pendingJPEG)
                        dismiss()
                    }
                }
            }
            .onAppear {
                name = initialName == "Guest angler" ? "" : initialName
                previewImage = currentAvatar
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
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var avatarPreview: some View {
        if let previewImage {
            Image(uiImage: previewImage)
                .resizable()
                .scaledToFill()
        } else {
            Image("icon-app")
                .resizable()
                .scaledToFill()
        }
    }
}
