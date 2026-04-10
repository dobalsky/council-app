import SwiftUI
import CoreData

struct ContentView: View {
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

            SMSView()
                .tabItem {
                    Label("문자발송", systemImage: "message.fill")
                }
        }
        .accentColor(.navy)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
    }
}
