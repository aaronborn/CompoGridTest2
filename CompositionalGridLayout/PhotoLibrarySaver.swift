
import Photos
import UIKit

enum PhotoSaveError: LocalizedError {
    case deniedOrRestricted
    case unknown

    var errorDescription: String? {
        switch self {
        case .deniedOrRestricted:
            return "Photo Library access was denied. Enable it in Settings to save images."
        case .unknown:
            return "Could not save the image."
        }
    }
}

struct PhotoLibrarySaver {
    static func save(_ image: UIImage, completion: @escaping (Result<Void, Error>) -> Void) {
        func performSave() {
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }) { success, error in
                if let error = error {
                    completion(.failure(error))
                } else if success {
                    completion(.success(()))
                } else {
                    completion(.failure(PhotoSaveError.unknown))
                }
            }
        }

        let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        switch status {
        case .authorized, .limited:
            performSave()
        case .notDetermined:
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { newStatus in
                if newStatus == .authorized || newStatus == .limited {
                    performSave()
                } else {
                    completion(.failure(PhotoSaveError.deniedOrRestricted))
                }
            }
        default:
            completion(.failure(PhotoSaveError.deniedOrRestricted))
        }
    }
}
