import Photos
import UIKit

enum CatchPhotoAlbumSaver {
    /// Saves a catch JPEG into the system photo library when the angler has granted add access.
    @discardableResult
    static func saveJPEGIfAllowed(_ data: Data) async -> Bool {
        guard UIImage(data: data) != nil else { return false }

        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            return false
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: data, options: nil)
            }
            return true
        } catch {
            return false
        }
    }
}
