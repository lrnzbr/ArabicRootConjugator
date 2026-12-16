import Foundation
import PDFKit
import AppKit

// macOS PDFKit avoids an OCR dependency for searchable PDFs. Page indices are
// one-based in every exported record, independently of the printed page label.
let args = Array(CommandLine.arguments.dropFirst())
guard args.count == 4, let first = Int(args[1]), let requestedLast = Int(args[2]),
      let document = PDFDocument(url: URL(fileURLWithPath: args[0])) else {
    FileHandle.standardError.write(Data("Usage: pdf-extract PDF FIRST LAST OUTPUT_DIRECTORY\n".utf8))
    exit(2)
}
let last = requestedLast == 0 ? document.pageCount : requestedLast
guard first > 0, last >= first, last <= document.pageCount else {
    FileHandle.standardError.write(Data("Invalid PDF page range\n".utf8)); exit(2)
}
let output = URL(fileURLWithPath: args[3], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for number in first...last {
    guard let page = document.page(at: number - 1) else { fatalError("Missing PDF page") }
    let text = page.string ?? ""
    let bounds = page.bounds(for: .mediaBox)
    let value: [String: Any] = ["page": number, "pageLabel": page.label ?? "",
        "pageCount": document.pageCount, "text": text,
        "width": bounds.width, "height": bounds.height]
    let data = try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .prettyPrinted])
    try data.write(to: output.appendingPathComponent("page-\(number).json"), options: .atomic)
    // Render only the requested batch; registering a whole book does not create
    // hundreds of images. Use FIRST=LAST=... through the worker for each job.
    if ProcessInfo.processInfo.environment["AWZAAN_PDF_RENDER"] == "1" {
        let image = page.thumbnail(of: NSSize(width: 1600, height: 1600 * bounds.height / bounds.width), for: .mediaBox)
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else { fatalError("Cannot render page") }
        try png.write(to: output.appendingPathComponent("page-\(number).png"), options: .atomic)
    }
}
print("Extracted \(last - first + 1) pages from \(document.pageCount)")
