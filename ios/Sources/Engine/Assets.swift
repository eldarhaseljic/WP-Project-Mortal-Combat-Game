import SpriteKit
import UIKit

/// Loads converted images from the `Images` folder reference in the app bundle.
enum Assets {
    private static var cache: [String: SKTexture] = [:]

    static func texture(_ path: String) -> SKTexture {
        if let cached = cache[path] { return cached }
        let url = Bundle.main.bundleURL.appendingPathComponent("GameAssets/Images").appendingPathComponent(path)
        let texture: SKTexture
        if let image = UIImage(contentsOfFile: url.path) {
            texture = SKTexture(image: image)
        } else {
            assertionFailure("Missing image asset: \(path)")
            texture = SKTexture()
        }
        cache[path] = texture
        return texture
    }

    static func clearCache() {
        cache.removeAll()
    }
}

/// A grid of equally sized frames cut out of one texture.
final class SpriteSheet {
    let texture: SKTexture
    let frames: [SKTexture]
    let frameSize: CGSize

    init(path: String, columns: Int, rows: Int, frameCount: Int? = nil) {
        let texture = Assets.texture(path)
        self.texture = texture

        let sheetSize = texture.size()
        frameSize = CGSize(width: (sheetSize.width / CGFloat(columns)).rounded(.down),
                           height: (sheetSize.height / CGFloat(rows)).rounded(.down))

        let total = frameCount ?? columns * rows
        var list: [SKTexture] = []
        list.reserveCapacity(total)
        for index in 0..<total {
            let col = index % columns
            let row = index / columns
            // SpriteKit texture rects use a bottom-left origin, sheet rows are counted from the top.
            let rect = CGRect(x: CGFloat(col) / CGFloat(columns),
                              y: 1 - CGFloat(row + 1) / CGFloat(rows),
                              width: 1 / CGFloat(columns),
                              height: 1 / CGFloat(rows))
            list.append(SKTexture(rect: rect, in: texture))
        }
        frames = list
    }
}
