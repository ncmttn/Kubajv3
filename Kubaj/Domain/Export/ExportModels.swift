import Foundation

struct GroupedExportRow: Identifiable, Sendable {
    let id: String
    let diameterCm: Double
    let diameterLabel: String
    let lengthM: Double
    let quantity: Int
    let totalVolumeM3: Double

    init(group: LogGroup) {
        id = group.id
        diameterCm = group.diameterCm
        diameterLabel = LogEntryDisplay.diameterLabel(for: group)
        lengthM = group.lengthM
        quantity = group.totalQuantity
        totalVolumeM3 = group.totalVolumeM3
    }

    init(record: LogRecord) {
        id = UUID().uuidString
        diameterCm = LogGroupingEngine.groupingDiameter(for: record)
        diameterLabel = LogEntryDisplay.diameterLabel(for: record)
        lengthM = record.lengthM
        quantity = record.quantity
        totalVolumeM3 = record.volumeM3 * Double(record.quantity)
    }
}

struct ExportMetadata: Sendable {
    let optionalLines: [String]

    static let maximumFieldCount = 5

    init(fields: [String]) {
        optionalLines = fields
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .prefix(Self.maximumFieldCount)
            .map { String($0) }
    }
}

enum ExportKind: Sendable {
    case pdf
    case xlsx
}

enum ExportFileNaming {
    static let fallback = "kubaj-export"

    static func sanitized(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return "\(fallback)-\(UUID().uuidString)"
        }
        let illegal = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let cleaned = trimmed
            .components(separatedBy: illegal)
            .joined(separator: "-")
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: "_")
        return cleaned.isEmpty ? "\(fallback)-\(UUID().uuidString)" : cleaned
    }

    static func cleanupStaleExports(
        in directory: URL,
        fileExtension: String,
        maxAgeSeconds: TimeInterval = 3600
    ) {
        let fileManager = FileManager.default
        guard let urls = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }
        let cutoff = Date().addingTimeInterval(-maxAgeSeconds)
        for url in urls where url.pathExtension.lowercased() == fileExtension.lowercased() {
            let values = try? url.resourceValues(forKeys: [.contentModificationDateKey])
            if let modified = values?.contentModificationDate, modified < cutoff {
                try? fileManager.removeItem(at: url)
            }
        }
    }
}
