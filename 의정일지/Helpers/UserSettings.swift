import SwiftUI
import Combine

class UserSettings: ObservableObject {
    @AppStorage("userName") var userName: String = ""
    @AppStorage("userTitle") var userTitle: String = ""
    @AppStorage("hasCompletedSetup") var hasCompletedSetup: Bool = false
    @AppStorage("petitionAlertEnabled") var petitionAlertEnabled: Bool = true
    @AppStorage("petitionAlertDays") var petitionAlertDays: Int = 7
}
