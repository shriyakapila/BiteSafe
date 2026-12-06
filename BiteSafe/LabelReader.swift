import Vision
import ImageIO

enum LabelReader {
    struct Scan {
        let text: String
        let mode: String
        var needsRetake: Bool { mode == "retake" }
    }

    static func read(_ data: Data) throws -> String {
        try scan(data).text
    }

    static func scan(_ data: Data) throws -> Scan {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let orientation = CGImagePropertyOrientation(rawValue: properties?[kCGImagePropertyOrientation] as? UInt32 ?? 1) ?? .up
        func recognize(_ input: CGImage, _ level: VNRequestTextRecognitionLevel) throws -> (String, Double) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = level
            request.recognitionLanguages = ["en-US"]
            try VNImageRequestHandler(cgImage: input, orientation: orientation).perform([request])
            let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first }
            let text = lines.map(\.string).joined(separator: "\n")
            let quality = readability(text)
            let confidence = lines.map { Double($0.confidence) }.reduce(0,+) / Double(max(1,lines.count))
            return (text, quality * (0.8 + 0.2 * confidence))
        }
        let original = try? recognize(image, .accurate)
        if let (text, score) = original, score >= 0.71 {
            return Scan(text: text, mode: "accurate")
        }
        var best = (text: "", score: 0.0, mode: "retake")
        func consider(_ candidate: (String, Double)?, mode: String) {
            if let (text, score) = candidate, score > best.score { best = (text, score, mode) }
        }
        consider(original, mode: "accurate")
        consider(try? recognize(image, .fast), mode: "fast")
        if let enhanced = enhancedImage(image) {
            consider(try? recognize(enhanced, .accurate), mode: "enhanced accurate")
            consider(try? recognize(enhanced, .fast), mode: "enhanced fast")
        }
        return Scan(text: best.text, mode: best.score < 0.71 ? "retake" : best.mode)
    }

    static func readability(_ text: String) -> Double {
        let clean = text.components(separatedBy: CharacterSet(charactersIn: "®™")).joined()
        let fields = clean.split(whereSeparator: { $0.isWhitespace })
        let words = fields.filter { field in
            let token = field.trimmingCharacters(in: .punctuationCharacters)
            return token.first?.isNumber != true && token.contains(where: { $0.isLetter })
        }
        guard !words.isEmpty else { return 0 }
        let plausible = words.filter { field in
            let word = field.trimmingCharacters(in: .punctuationCharacters)
            if ["jr", "oz", "lb", "bbq"].contains(word.lowercased()) { return true }
            return word.count >= 2 && word.allSatisfy { $0.isLetter || "'’-".contains($0) }
                && word.lowercased().contains(where: { "aeiouy".contains($0) })
        }
        let noisy = fields.filter { $0.contains(where: { !$0.isASCII && !$0.isLetter && !"’®™–é".contains($0) }) }
        return max(0, Double(plausible.count) / Double(words.count) - Double(noisy.count) / Double(fields.count))
    }

    private static func enhancedImage(_ image: CGImage) -> CGImage? {
        let scale = min(2.5, 2400.0 / Double(max(image.width, image.height)))
        let width = max(1, Int(Double(image.width) * scale))
        let height = max(1, Int(Double(image.height) * scale))
        let pad = 16
        guard let ctx = CGContext(data: nil, width: width + 2*pad, height: height + 2*pad,
                                  bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        ctx.setFillColor(gray: 1, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height))
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: pad, y: pad, width: width, height: height))
        return ctx.makeImage()
    }

}

#if canImport(BiteSafeOCR)
import BiteSafeOCR
#endif

extension LabelReader {
    static func secondMenuRead(_ data: Data, modelDirectory: URL? = Bundle.main.resourceURL) -> String {
        #if canImport(BiteSafeOCR)
        guard let directory = modelDirectory, let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 2000
              ] as CFDictionary) else { return "" }
        let scale = min(3, 2000.0 / Double(max(image.width, image.height)))
        let w = max(1, Int(Double(image.width) * scale))
        let h = max(1, Int(Double(image.height) * scale))
        let pad = 12, width = w + 24, height = h + 24
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return "" }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: pad, y: pad, width: w, height: h))
        guard let pixels = context.data, let text = BSReadMenu(directory.path,
            pixels.assumingMemoryBound(to: UInt8.self), Int32(width), Int32(height)) else { return "" }
        defer { BSFreeMenuRead(text) }
        return String(cString: text)
        #else
        return ""
        #endif
    }
}
