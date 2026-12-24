import AppKit
import ImageIO

@main struct MakeIcon {
    static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        func render(_ size: Int, _ opening: CGFloat) -> CGImage {
            let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.scaleBy(x: CGFloat(size)/100, y: CGFloat(size)/100)
            Eye.draw(c, opening: opening, tile: true)
            return c.makeImage()!
        }
        let icons = folder.appendingPathComponent("Blink.iconset")
        try FileManager.default.createDirectory(at: icons, withIntermediateDirectories: true)
        func chunk(_ type: String, _ data: Data) -> Data {
            var length = UInt32(8 + data.count).bigEndian
            return Data(type.utf8) + Data(bytes: &length, count: 4) + data
        }
        var entries = Data()
        var types = ["icp4","ic11","icp5","ic12","ic07","ic13","ic08","ic14","ic09","ic10"]
        for size in [16,32,128,256,512] {
            for scale in [1,2] {
                let filename = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
                let target = CGImageDestinationCreateWithURL(icons.appendingPathComponent(filename) as CFURL, "public.png" as CFString, 1, nil)!
                CGImageDestinationAddImage(target, render(size * scale, 1), nil)
                precondition(CGImageDestinationFinalize(target))
                entries += chunk(types.removeFirst(), try Data(contentsOf: icons.appendingPathComponent(filename)))
            }
        }
        try chunk("icns", entries).write(to: folder.appendingPathComponent("Blink.icns"))
        let gif = CGImageDestinationCreateWithURL(folder.appendingPathComponent("Blink.gif") as CFURL, "com.compuserve.gif" as CFString, Eye.frames.count, nil)!
        CGImageDestinationSetProperties(gif,[kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for (i, frame) in Eye.frames.enumerated() {
            let duration = i == Eye.frames.count-1 ? 2.15 : Double(Eye.frames[i+1].0-frame.0)/1000
            CGImageDestinationAddImage(gif,render(240,frame.1),[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:duration]] as CFDictionary)
        }
        precondition(CGImageDestinationFinalize(gif))
    }
}
