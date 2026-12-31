import Foundation
import UIKit

/// Meal photos live only in the app's private Documents/photos folder — never uploaded anywhere.
enum PhotoStore {
    static var photosDir: URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("photos", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func scale(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let w = image.size.width
        let h = image.size.height
        let m = max(w, h)
        if m <= 0 || m <= maxSide { return image }
        let s = maxSide / m
        let size = CGSize(width: max(1, (w * s).rounded()), height: max(1, (h * s).rounded()))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// Downscales and stores the photo as JPEG in Documents/photos; returns its file name.
    static func save(_ image: UIImage, id: String, maxSide: CGFloat = 768) -> String? {
        let scaled = scale(image, maxSide: maxSide)
        guard let data = scaled.jpegData(compressionQuality: 0.82) else { return nil }
        let name = "\(id).jpg"
        let url = photosDir.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func delete(_ name: String?) {
        guard let name = name else { return }
        try? FileManager.default.removeItem(at: photosDir.appendingPathComponent(name))
    }

    static func load(_ name: String?) -> UIImage? {
        guard let name = name else { return nil }
        return UIImage(contentsOfFile: photosDir.appendingPathComponent(name).path)
    }
}
