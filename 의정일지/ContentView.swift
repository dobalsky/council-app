import SwiftUI
import CoreData

struct ContentView: View {
    @StateObject var userSettings = UserSettings()

    var body: some View {
        TabView {
            PetitionListView()
                .tabItem {
                    Label("민원관리", systemImage: "person.crop.circle.fill")
                }

            BusinessCardListView()
                .tabItem {
                    Label("명함관리", systemImage: "creditcard.fill")
                }

            CallRecordListView()
                .tabItem {
                    Label("전화기록", systemImage: "phone.fill")
                }

            ScheduleListView()
                .tabItem {
                    Label("일정", systemImage: "calendar")
                }

            SMSView()
                .tabItem {
                    Label("문자발송", systemImage: "message.fill")
                }

            SettingsView()
                .tabItem {
                    Label("설정", systemImage: "gearshape.fill")
                }
        }
        .accentColor(.navy)
        .environmentObject(userSettings)
        .sheet(isPresented: .init(
            get: { !userSettings.hasCompletedSetup },
            set: { _ in }
        )) {
            OnboardingView()
                .environmentObject(userSettings)
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
    }
}
