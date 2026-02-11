import Photos
import UIKit

@MainActor
final class ScreenshotMonitor: NSObject, ObservableObject {
    @Published var latestScreenshot: UIImage?
    @Published var isProcessing = false
    @Published var errorMessage: String?

    private var lastProcessedAssetId: String?

    func startMonitoring() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] status in
            Task { @MainActor in
                switch status {
                case .authorized, .limited:
                    PHPhotoLibrary.shared().register(self!)
                    self?.checkForNewScreenshots()
                case .denied, .restricted:
                    self?.errorMessage = "Photo access is needed to detect screenshots. You can enable it in Settings."
                case .notDetermined:
                    break
                @unknown default:
                    break
                }
            }
        }
    }

    func stopMonitoring() {
        PHPhotoLibrary.shared().unregisterChangeObserver(self)
    }

    func checkForNewScreenshots() {
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        fetchOptions.fetchLimit = 1
        fetchOptions.predicate = NSPredicate(
            format: "mediaType == %d AND (mediaSubtypes & %d) != 0",
            PHAssetMediaType.image.rawValue,
            PHAssetMediaSubtype.photoScreenshot.rawValue
        )

        let results = PHAsset.fetchAssets(with: fetchOptions)
        guard let asset = results.firstObject else { return }

        let assetId = asset.localIdentifier
        guard assetId != lastProcessedAssetId else { return }
        lastProcessedAssetId = assetId

        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isSynchronous = false

        PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: 1080, height: 1920),
            contentMode: .aspectFit,
            options: options
        ) { [weak self] image, _ in
            guard let image else { return }
            Task { @MainActor in
                self?.latestScreenshot = image
                self?.processScreenshot(image: image, asset: asset)
            }
        }
    }

    private func processScreenshot(image: UIImage, asset: PHAsset) {
        isProcessing = true
        errorMessage = nil

        Task {
            do {
                guard let imageData = image.jpegData(compressionQuality: 0.8) else {
                    errorMessage = "Failed to compress image"
                    isProcessing = false
                    return
                }

                let userId = try await SupabaseManager.shared.client.auth.session.user.id
                let fileName = "\(userId.uuidString.lowercased())/\(UUID().uuidString.lowercased()).jpg"

                // Upload to Supabase Storage
                try await SupabaseManager.shared.client.storage
                    .from("screenshots")
                    .upload(fileName, data: imageData, options: .init(contentType: "image/jpeg"))

                // Call process-screenshot Edge Function
                struct ProcessRequest: Encodable {
                    let imagePath: String
                    let sourceApp: String?

                    enum CodingKeys: String, CodingKey {
                        case imagePath = "image_path"
                        case sourceApp = "source_app"
                    }
                }

                try await SupabaseManager.shared.client.functions
                    .invoke(
                        "process-screenshot",
                        options: .init(body: ProcessRequest(
                            imagePath: fileName,
                            sourceApp: nil
                        ))
                    )

                isProcessing = false
            } catch {
                print("Screenshot processing error: \(error)")
                errorMessage = "Couldn't analyze this screenshot. Please try again."
                isProcessing = false
                // Auto-dismiss error after 5 seconds
                Task {
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                    if self.errorMessage != nil {
                        self.errorMessage = nil
                    }
                }
            }
        }
    }
}

extension ScreenshotMonitor: PHPhotoLibraryChangeObserver {
    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor in
            self.checkForNewScreenshots()
        }
    }
}
