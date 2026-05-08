import Foundation
import UIKit
import FirebaseStorage

@Observable
final class StorageService {
    static let shared = StorageService()

    private static let maxDimension: CGFloat = 1920
    private static let jpegQuality: CGFloat = 0.7

    private init() {}

    func uploadChorePhoto(_ image: UIImage,
                          choreId: String,
                          completionId: String) async throws -> URL {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw StorageFlowError.noFamily
        }
        let resized = resize(image: image, maxDim: Self.maxDimension)
        guard let data = resized.jpegData(compressionQuality: Self.jpegQuality) else {
            throw StorageFlowError.encoding
        }
        let path = "families/\(familyId)/chores/\(choreId)/completions/\(completionId).jpg"
        let ref = Storage.storage().reference(withPath: path)
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        _ = try await ref.putDataAsync(data, metadata: metadata)
        return try await ref.downloadURL()
    }

    func uploadTodoItemPhoto(_ image: UIImage,
                             itemId: String) async throws -> URL {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw StorageFlowError.noFamily
        }
        let resized = resize(image: image, maxDim: Self.maxDimension)
        guard let data = resized.jpegData(compressionQuality: Self.jpegQuality) else {
            throw StorageFlowError.encoding
        }
        let photoId = UUID().uuidString
        let path = "todoItemPhotos/\(familyId)/\(itemId)/\(photoId).jpg"
        let ref = Storage.storage().reference(withPath: path)
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        _ = try await ref.putDataAsync(data, metadata: metadata)
        return try await ref.downloadURL()
    }

    private func resize(image: UIImage, maxDim: CGFloat) -> UIImage {
        let size = image.size
        let largest = max(size.width, size.height)
        guard largest > maxDim else { return image }
        let scale = maxDim / largest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}

enum StorageFlowError: LocalizedError {
    case noFamily
    case encoding

    var errorDescription: String? {
        switch self {
        case .noFamily: return "Join or create a circle before uploading."
        case .encoding: return "Couldn't prepare that photo. Try a different one."
        }
    }
}
