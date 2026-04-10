import SwiftUI

// MARK: - Color Extension
extension Color {
    static let navy = Color(red: 10 / 255, green: 42 / 255, blue: 94 / 255)
    static let navyLight = Color(red: 20 / 255, green: 60 / 255, blue: 120 / 255)
    static let navyAccent = Color(red: 30 / 255, green: 80 / 255, blue: 150 / 255)
}

// MARK: - Date Extension
extension Date {
    var isToday: Bool {
        Calendar.current.isDateInToday(self)
    }

    var koreanFormatted: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy년 MM월 dd일"
        return formatter.string(from: self)
    }

    var koreanFormattedWithTime: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy년 MM월 dd일 HH:mm"
        return formatter.string(from: self)
    }
}

// MARK: - View Extension: Card Style
extension View {
    func councilCardStyle() -> some View {
        self
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: Color.black.opacity(0.08), radius: 4, x: 0, y: 2)
    }

    func navyCard() -> some View {
        self
            .background(Color.navy)
            .cornerRadius(12)
            .shadow(color: Color.navy.opacity(0.3), radius: 6, x: 0, y: 3)
    }
}

// MARK: - String Phone Formatting
extension String {
    var cleanedPhone: String {
        self.replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: " ", with: "")
    }
}
