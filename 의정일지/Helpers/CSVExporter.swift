import Foundation
import UIKit
import SwiftUI

struct CSVExporter {

    // MARK: - Petition Export
    static func exportPetitions(_ petitions: [PetitionEntity]) -> URL? {
        var rows: [String] = []
        rows.append("이름,전화번호,지역,내용,날짜,상태,처리내용,등록일")

        for p in petitions {
            let row = [
                escape(p.name ?? ""),
                escape(p.phone ?? ""),
                escape(p.region ?? ""),
                escape(p.content ?? ""),
                escape((p.date ?? Date()).koreanFormatted),
                escape(p.status ?? ""),
                escape(p.processContent ?? ""),
                escape((p.createdAt ?? Date()).koreanFormatted)
            ].joined(separator: ",")
            rows.append(row)
        }

        let csvString = "\u{FEFF}" + rows.joined(separator: "\n")
        return writeCSV(csvString, filename: "민원관리_\(Date().filenameDateString).csv")
    }

    // MARK: - Business Card Export
    static func exportBusinessCards(_ cards: [BusinessCardEntity]) -> URL? {
        var rows: [String] = []
        rows.append("이름,직함,소속기관,전화번호,만남날짜,만남상황,메모,등록일")

        for c in cards {
            let row = [
                escape(c.name ?? ""),
                escape(c.title_ ?? ""),
                escape(c.organization ?? ""),
                escape(c.phone ?? ""),
                escape((c.date ?? Date()).koreanFormatted),
                escape(c.meetingContext ?? ""),
                escape(c.memo ?? ""),
                escape((c.createdAt ?? Date()).koreanFormatted)
            ].joined(separator: ",")
            rows.append(row)
        }

        let csvString = "\u{FEFF}" + rows.joined(separator: "\n")
        return writeCSV(csvString, filename: "명함관리_\(Date().filenameDateString).csv")
    }

    // MARK: - Call Record Export
    static func exportCallRecords(_ records: [CallRecordEntity]) -> URL? {
        var rows: [String] = []
        rows.append("이름,전화번호,통화날짜,내용,우호도,메모,등록일")

        for r in records {
            let row = [
                escape(r.name ?? ""),
                escape(r.phone ?? ""),
                escape((r.date ?? Date()).koreanFormatted),
                escape(r.content ?? ""),
                escape(r.favorability ?? ""),
                escape(r.memo ?? ""),
                escape((r.createdAt ?? Date()).koreanFormatted)
            ].joined(separator: ",")
            rows.append(row)
        }

        let csvString = "\u{FEFF}" + rows.joined(separator: "\n")
        return writeCSV(csvString, filename: "전화기록_\(Date().filenameDateString).csv")
    }

    // MARK: - Helpers
    private static func escape(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        if escaped.contains(",") || escaped.contains("\n") || escaped.contains("\"") {
            return "\"\(escaped)\""
        }
        return escaped
    }

    private static func writeCSV(_ content: String, filename: String) -> URL? {
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent(filename)
        do {
            try content.write(to: fileURL, atomically: true, encoding: .utf8)
            return fileURL
        } catch {
            print("CSV 저장 오류: \(error)")
            return nil
        }
    }
}

// MARK: - Date filename helper
private extension Date {
    var filenameDateString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        return formatter.string(from: self)
    }
}

// MARK: - Share Sheet Helper
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
