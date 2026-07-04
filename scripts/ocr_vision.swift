// ocr_vision.swift — macOS-native OCR using the Vision framework.
//
// Reads one or more image paths from argv and prints, per image, the
// recognized text with newlines collapsed to spaces (one line per image).
// No installation required beyond the Xcode command-line tools (swift/swiftc),
// and no network access — Vision runs fully on-device.
//
// Build once for speed:   swiftc -O ocr_vision.swift -o ocr_vision
// Or run interpreted:      swift ocr_vision.swift frame1.jpg frame2.jpg ...
//
import Foundation
import Vision
import AppKit

func recognize(_ path: String) -> String {
    guard let image = NSImage(contentsOfFile: path),
          let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        return ""
    }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    let handler = VNImageRequestHandler(cgImage: cg, options: [:])
    do {
        try handler.perform([request])
    } catch {
        return ""
    }
    guard let observations = request.results else { return "" }
    let lines = observations.compactMap { $0.topCandidates(1).first?.string }
    return lines.joined(separator: " ")
}

let paths = Array(CommandLine.arguments.dropFirst())
for p in paths {
    let text = recognize(p).trimmingCharacters(in: .whitespacesAndNewlines)
    // tab-separated: <path>\t<text>  (empty text still prints the path)
    print("\(p)\t\(text)")
}
