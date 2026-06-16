import Foundation
import UIKit

struct YearbookExporter {
    static func export(
        lifeStory: String,
        people: [Person],
        memories: [LegacyMemory],
        destinationDirectory: URL
    ) throws -> URL {
        try FileManager.default.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)

        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        let dateStamp = formatter.string(from: Date()).replacingOccurrences(of: "/", with: "-")
        let outputURL = destinationDirectory.appendingPathComponent("Family-Legacy-Yearbook-\(dateStamp).pdf")

        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

        try renderer.writePDF(to: outputURL) { context in
            context.beginPage()
            drawTitle("Family Legacy Yearbook", at: CGPoint(x: 48, y: 56), size: 28)
            drawBody("Generated: \(formatter.string(from: Date()))", at: CGPoint(x: 48, y: 96), width: 500)
            drawBody(lifeStory, at: CGPoint(x: 48, y: 132), width: 516)

            var cursorY: CGFloat = 290
            drawSectionHeader("Family Members", atY: cursorY)
            cursorY += 24

            for person in people {
                let line = "• \(person.name) (Born \(person.birthYear)) - \(person.biography)"
                let used = drawBody(line, at: CGPoint(x: 56, y: cursorY), width: 500)
                cursorY += max(22, used + 6)
                if cursorY > 730 {
                    context.beginPage()
                    cursorY = 64
                }
            }

            if cursorY > 640 {
                context.beginPage()
                cursorY = 64
            }

            drawSectionHeader("Timeline Highlights", atY: cursorY)
            cursorY += 24

            let sortedMemories = memories.sorted(by: { $0.date < $1.date })
            for memory in sortedMemories {
                let line = "• \(formatter.string(from: memory.date)) - \(memory.title): \(memory.summary)"
                let used = drawBody(line, at: CGPoint(x: 56, y: cursorY), width: 500)
                cursorY += max(22, used + 6)
                if cursorY > 730 {
                    context.beginPage()
                    cursorY = 64
                }
            }
        }

        return outputURL
    }

    @discardableResult
    private static func drawBody(_ text: String, at point: CGPoint, width: CGFloat) -> CGFloat {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 13),
            .foregroundColor: UIColor.label
        ]
        let bounding = NSString(string: text).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attributes,
            context: nil
        )
        NSString(string: text).draw(in: CGRect(x: point.x, y: point.y, width: width, height: ceil(bounding.height)), withAttributes: attributes)
        return ceil(bounding.height)
    }

    private static func drawTitle(_ text: String, at point: CGPoint, size: CGFloat) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: size),
            .foregroundColor: UIColor.label
        ]
        NSString(string: text).draw(at: point, withAttributes: attributes)
    }

    private static func drawSectionHeader(_ text: String, atY y: CGFloat) {
        drawTitle(text, at: CGPoint(x: 48, y: y), size: 18)
    }
}
