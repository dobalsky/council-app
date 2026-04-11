import SwiftUI
import CoreData

struct SettingsView: View {
    @EnvironmentObject var userSettings: UserSettings
    @Environment(\.managedObjectContext) private var viewContext

    @FetchRequest(sortDescriptors: []) private var petitions: FetchedResults<PetitionEntity>
    @FetchRequest(sortDescriptors: []) private var cards: FetchedResults<BusinessCardEntity>
    @FetchRequest(sortDescriptors: []) private var records: FetchedResults<CallRecordEntity>

    @State private var showingShareSheet = false
    @State private var shareItems: [Any] = []

    var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    var body: some View {
        NavigationView {
            ZStack(alignment: .top) {
                Color(.systemGroupedBackground).ignoresSafeArea()

                VStack(spacing: 0) {
                    // Header
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("설정")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(.white)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 16)
                    .background(Color.navy)

                    // Settings Content
                    List {
                        // 프로필 섹션
                        Section {
                            VStack(alignment: .leading, spacing: 12) {
                                // Preview
                                HStack {
                                    Spacer()
                                    VStack(spacing: 4) {
                                        ZStack {
                                            Circle()
                                                .fill(Color.navy.opacity(0.1))
                                                .frame(width: 60, height: 60)
                                            Text(String((userSettings.userName.isEmpty ? "의" : userSettings.userName).prefix(1)))
                                                .font(.system(size: 26, weight: .bold))
                                                .foregroundColor(.navy)
                                        }
                                        Text("\(userSettings.userName) 의원")
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundColor(.primary)
                                        Text(userSettings.userTitle)
                                            .font(.system(size: 13))
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                }
                                .padding(.vertical, 8)
                            }

                            HStack {
                                Text("성함")
                                    .font(.system(size: 15))
                                    .foregroundColor(.secondary)
                                    .frame(width: 50, alignment: .leading)
                                TextField("성함 입력", text: $userSettings.userName)
                                    .font(.system(size: 15))
                            }

                            HStack {
                                Text("직함")
                                    .font(.system(size: 15))
                                    .foregroundColor(.secondary)
                                    .frame(width: 50, alignment: .leading)
                                TextField("직함 입력", text: $userSettings.userTitle)
                                    .font(.system(size: 15))
                            }
                        } header: {
                            Text("프로필")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.navy)
                        }

                        // 알림 설정 섹션
                        Section {
                            Toggle(isOn: $userSettings.petitionAlertEnabled) {
                                Label("민원 처리 기한 알림", systemImage: "bell.badge")
                                    .foregroundColor(.primary)
                            }
                            .tint(.navy)
                            .onChange(of: userSettings.petitionAlertEnabled) { _, enabled in
                                if enabled {
                                    NotificationManager.shared.requestPermission()
                                }
                            }

                            if userSettings.petitionAlertEnabled {
                                HStack {
                                    Label("알림 기한", systemImage: "clock")
                                        .foregroundColor(.primary)
                                    Spacer()
                                    Stepper("접수 후 \(userSettings.petitionAlertDays)일",
                                            value: $userSettings.petitionAlertDays,
                                            in: 1...30)
                                        .fixedSize()
                                }
                            }
                        } header: {
                            Text("알림 설정")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.navy)
                        }

                        // 데이터 백업 섹션
                        Section {
                            Button(action: exportAllData) {
                                Label("전체 데이터 내보내기 (CSV)", systemImage: "square.and.arrow.up")
                                    .foregroundColor(.navy)
                            }
                        } header: {
                            Text("데이터 백업")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.navy)
                        } footer: {
                            Text("민원, 명함, 전화기록 3개 파일로 내보냅니다.")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                        }

                        // 앱 정보 섹션
                        Section {
                            HStack {
                                Label("버전", systemImage: "info.circle")
                                Spacer()
                                Text(appVersion)
                                    .foregroundColor(.secondary)
                            }

                            HStack {
                                Label("빌드", systemImage: "hammer")
                                Spacer()
                                Text(buildNumber)
                                    .foregroundColor(.secondary)
                            }

                            Button(action: {
                                if let url = URL(string: "mailto:ceo@shcsoft.com") {
                                    UIApplication.shared.open(url)
                                }
                            }) {
                                HStack {
                                    Label("문의 이메일", systemImage: "envelope")
                                        .foregroundColor(.primary)
                                    Spacer()
                                    Text("ceo@shcsoft.com")
                                        .foregroundColor(.navy)
                                        .font(.system(size: 14))
                                }
                            }

                            HStack {
                                Label("개발사", systemImage: "building.2")
                                Spacer()
                                Text("shcsoft")
                                    .foregroundColor(.secondary)
                            }
                        } header: {
                            Text("앱 정보")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.navy)
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showingShareSheet) {
                ShareSheet(items: shareItems)
            }
        }
    }

    private func exportAllData() {
        var urls: [URL] = []

        if let url = CSVExporter.exportPetitions(Array(petitions)) {
            urls.append(url)
        }
        if let url = CSVExporter.exportBusinessCards(Array(cards)) {
            urls.append(url)
        }
        if let url = CSVExporter.exportCallRecords(Array(records)) {
            urls.append(url)
        }

        if !urls.isEmpty {
            shareItems = urls
            showingShareSheet = true
        }
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
            .environmentObject(UserSettings())
            .environment(\.managedObjectContext, PersistenceController.preview.container.viewContext)
    }
}
