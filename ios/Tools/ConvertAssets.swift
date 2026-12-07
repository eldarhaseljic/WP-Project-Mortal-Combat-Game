// One-off asset pipeline: converts the Windows game's BMP assets into iOS-friendly files.
//
// The Windows build draws sprites with two bitmaps (`*_black.bmp` + `*_white.bmp`) using
// SRCPAINT / SRCAND blits:  dest = (dest AND mask) OR sprite.
// That is exactly premultiplied alpha with  alpha = 255 - mask  and  color = sprite,
// so each pair is merged into a single transparent PNG.
//
// Usage:  swift ConvertAssets.swift <windows-dir> <output-resources-dir>

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct Bitmap {
    var width: Int
    var height: Int
    var pixels: [UInt8] // RGBA, premultiplied
}

func loadBitmap(_ url: URL) -> Bitmap? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
    let w = image.width, h = image.height
    var data = [UInt8](repeating: 0, count: w * h * 4)
    let space = CGColorSpaceCreateDeviceRGB()
    let ok = data.withUnsafeMutableBytes { buf -> Bool in
        guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: w * 4, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return true
    }
    return ok ? Bitmap(width: w, height: h, pixels: data) : nil
}

func makeImage(_ bmp: Bitmap) -> CGImage? {
    var px = bmp.pixels
    let space = CGColorSpaceCreateDeviceRGB()
    return px.withUnsafeMutableBytes { buf -> CGImage? in
        guard let ctx = CGContext(data: buf.baseAddress, width: bmp.width, height: bmp.height,
                                  bitsPerComponent: 8, bytesPerRow: bmp.width * 4, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        return ctx.makeImage()
    }
}

func write(_ image: CGImage, to url: URL, type: UTType, quality: Double? = nil) {
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else {
        print("!! cannot write \(url.path)"); return
    }
    var props: [CFString: Any] = [:]
    if let quality { props[kCGImageDestinationLossyCompressionQuality] = quality }
    CGImageDestinationAddImage(dest, image, props as CFDictionary)
    if !CGImageDestinationFinalize(dest) { print("!! failed \(url.path)") }
}

/// Merge a (black-background sprite, white-background mask) pair into one transparent PNG.
func mergePair(sprite: URL, mask: URL, out: URL) {
    guard let s = loadBitmap(sprite), let m = loadBitmap(mask) else { print("!! missing \(sprite.path)"); return }
    var result = Bitmap(width: s.width, height: s.height, pixels: [UInt8](repeating: 0, count: s.width * s.height * 4))
    for y in 0..<s.height {
        for x in 0..<s.width {
            let i = (y * s.width + x) * 4
            var alpha: UInt8 = 0 // outside the mask => treated as background
            if x < m.width && y < m.height {
                alpha = 255 - m.pixels[(y * m.width + x) * 4]
            }
            result.pixels[i] = min(s.pixels[i], alpha)
            result.pixels[i + 1] = min(s.pixels[i + 1], alpha)
            result.pixels[i + 2] = min(s.pixels[i + 2], alpha)
            result.pixels[i + 3] = alpha
        }
    }
    if let img = makeImage(result) { write(img, to: out, type: .png) }
}

func convertOpaque(_ src: URL, to out: URL, scaleToWidth: Int? = nil) {
    guard let bmp = loadBitmap(src), let img = makeImage(bmp) else { print("!! missing \(src.path)"); return }
    write(img, to: out, type: .jpeg, quality: 0.85)
}

let args = CommandLine.arguments
guard args.count == 3 else {
    print("usage: ConvertAssets <windows-dir> <resources-dir>")
    exit(1)
}
let root = URL(fileURLWithPath: args[1])
let outRoot = URL(fileURLWithPath: args[2]).appendingPathComponent("Images")
let fm = FileManager.default

// Fighters: <set>/<state>_black.bmp + <state>_white.bmp  ->  fighters/<set>/<state>.png
let fighterSets = ["warrior_p1", "warrior_p2", "sonya_p1", "sonya_p2"]
let states = ["stance", "arm", "block", "combo", "fly", "kicked", "knee", "knocked", "leg"]
for set in fighterSets {
    for state in states {
        mergePair(sprite: root.appendingPathComponent("\(set)/\(state)_black.bmp"),
                  mask: root.appendingPathComponent("\(set)/\(state)_white.bmp"),
                  out: outRoot.appendingPathComponent("fighters/\(set)/\(state).png"))
    }
    print("fighter set \(set) done")
}

// Effects
mergePair(sprite: root.appendingPathComponent("effects/punch.bmp"),
          mask: root.appendingPathComponent("effects/punch_white.bmp"),
          out: outRoot.appendingPathComponent("effects/punch.png"))
for name in ["win1", "win2", "nowin", "enter", "hover_left", "hover_right"] {
    mergePair(sprite: root.appendingPathComponent("effects/\(name)_black.bmp"),
              mask: root.appendingPathComponent("effects/\(name)_white.bmp"),
              out: outRoot.appendingPathComponent("effects/\(name).png"))
}
print("effects done")

// Arenas (opaque animated sheets) and menu art
for name in ["moon", "temple", "volcano"] {
    convertOpaque(root.appendingPathComponent("arena/\(name).bmp"),
                  to: outRoot.appendingPathComponent("arenas/\(name).jpg"))
}
convertOpaque(root.appendingPathComponent("arena/select.bmp"), to: outRoot.appendingPathComponent("menus/arena_select.jpg"))
for name in ["title", "player1", "player2"] {
    convertOpaque(root.appendingPathComponent("select/\(name).bmp"), to: outRoot.appendingPathComponent("menus/\(name).jpg"))
}
print("arenas + menus done")
_ = fm
