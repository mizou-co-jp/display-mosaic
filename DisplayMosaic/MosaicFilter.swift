import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins

/// 画像にモザイクをかける。出力は必ず元の画像と同じ大きさで、全面が不透明になる
enum MosaicFilter {

    private static let context = CIContext()

    static func apply(to cgImage: CGImage, type: MosaicType, strength: Double) -> CGImage? {
        let image = CIImage(cgImage: cgImage)
        // 端の画素を外側へ延ばしてからかける。延ばさないと外側の透明が混ざり、端が黒ずむ
        let source = image.clampedToExtent()
        let center = CGPoint(x: image.extent.midX, y: image.extent.midY)

        // strength: 1〜100 を各フィルタの適切な範囲にマッピング
        let filtered: CIImage?
        switch type {
        case .pixellate:
            let filter = CIFilter.pixellate()
            filter.inputImage = source
            filter.scale = Float(mapStrength(strength, min: 2, max: 80))
            filter.center = center
            filtered = filter.outputImage

        case .gaussianBlur:
            let filter = CIFilter.gaussianBlur()
            filter.inputImage = source
            filter.radius = Float(mapStrength(strength, min: 2, max: 100))
            filtered = filter.outputImage

        case .crystallize:
            let filter = CIFilter.crystallize()
            filter.inputImage = source
            filter.radius = Float(mapStrength(strength, min: 2, max: 80))
            filter.center = center
            filtered = filter.outputImage
        }

        guard let filtered else { return nil }
        // 出力範囲は元の画像に合わせる（フィルタ任せだと一回り大きくなり、縮んで表示される）
        return context.createCGImage(filtered, from: image.extent)
    }

    private static func mapStrength(_ value: Double, min: Double, max: Double) -> Double {
        return min + (max - min) * (value / 100.0)
    }
}
