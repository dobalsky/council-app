import Foundation
import UserNotifications

class NotificationManager {
    static let shared = NotificationManager()
    private init() {}

    // MARK: - Request Permission
    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            if let error = error {
                print("알림 권한 요청 오류: \(error)")
            }
        }
    }

    // MARK: - Schedule Petition Alert
    func schedulePetitionAlert(petition: PetitionEntity, afterDays: Int) {
        guard let petitionId = petition.id,
              let petitionDate = petition.date else { return }

        let content = UNMutableNotificationContent()
        content.title = "민원 처리 기한 알림"
        let name = petition.name ?? ""
        let region = petition.region ?? ""
        content.body = "\(region) \(name)님의 민원을 확인해주세요."
        content.sound = .default

        var fireDate = Calendar.current.date(byAdding: .day, value: afterDays, to: petitionDate) ?? petitionDate
        // Ensure fire date is in the future
        if fireDate < Date() {
            fireDate = Date().addingTimeInterval(60)
        }

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let identifier = "petition_\(petitionId.uuidString)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("알림 예약 오류: \(error)")
            }
        }
    }

    // MARK: - Cancel Alert
    func cancelAlert(id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    // MARK: - Check and Reschedule All
    func checkAndRescheduleAll(petitions: [PetitionEntity], days: Int, enabled: Bool) {
        // Cancel all petition_ prefixed notifications
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let petitionIDs = requests
                .filter { $0.identifier.hasPrefix("petition_") }
                .map { $0.identifier }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: petitionIDs)

            guard enabled else { return }

            // Reschedule for active petitions
            let activePetitions = petitions.filter {
                $0.status == "접수" || $0.status == "진행중"
            }

            for petition in activePetitions {
                self.schedulePetitionAlert(petition: petition, afterDays: days)
            }
        }
    }
}
