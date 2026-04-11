import SwiftUI
import Contacts
import MessageUI
import PhotosUI

// MARK: - Main SMS View
struct SMSView: View {
    @EnvironmentObject var userSettings: UserSettings
    @State private var allContacts: [CNContact] = []
    @State private var groups: [String: [CNContact]] = [:]   // groupName -> contacts
    @State private var groupOrder: [String] = []
    @State private var selectedIDs: Set<String> = []
    @State private var sentIDs: Set<String> = []
    @State private var messageText = ""
    @State private var searchText = ""
    @State private var debouncedContactSearch = ""
    @State private var contactSearchTask: Task<Void, Never>?
    @State private var authStatus: CNAuthorizationStatus = .notDetermined
    @State private var showingComposer = false
    @State private var composerRecipients: [String] = []
    @State private var showPermissionAlert = false
    @State private var showSimulatorAlert = false
    @State private var showSendModeSheet = false
    @State private var isLoading = false

    // 순차 발송
    @State private var sendQueue: [(id: String, name: String, phone: String)] = []
    @State private var sendQueueIndex = 0
    @State private var isSequentialMode = false
    @State private var showingSequentialComposer = false

    // 이미지 첨부
    @State private var selectedImage: UIImage? = nil
    @State private var showingImagePicker = false
    @State private var lastSendResult: MessageComposeResult? = nil

    var filteredGroups: [String] {
        if debouncedContactSearch.isEmpty { return groupOrder }
        return groupOrder.filter { group in
            group.localizedCaseInsensitiveContains(debouncedContactSearch) ||
            (groups[group] ?? []).contains { contact in
                contactDisplayName(contact).localizedCaseInsensitiveContains(debouncedContactSearch) ||
                contact.phoneNumbers.first.map { $0.value.stringValue }.map {
                    $0.localizedCaseInsensitiveContains(debouncedContactSearch)
                } ?? false
            }
        }
    }

    func filteredContacts(in group: String) -> [CNContact] {
        let contacts = groups[group] ?? []
        if debouncedContactSearch.isEmpty { return contacts }
        return contacts.filter {
            contactDisplayName($0).localizedCaseInsensitiveContains(debouncedContactSearch) ||
            $0.phoneNumbers.first.map { $0.value.stringValue }?.localizedCaseInsensitiveContains(debouncedContactSearch) ?? false
        }
    }

    var selectedCount: Int { selectedIDs.count }

    var selectedPhones: [String] {
        allContacts
            .filter { selectedIDs.contains($0.identifier) }
            .compactMap { $0.phoneNumbers.first?.value.stringValue }
            .map { $0.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "") }
    }

    var body: some View {
        NavigationView {
            ZStack(alignment: .bottom) {
                Color(.systemGroupedBackground).ignoresSafeArea()
                    .onTapGesture {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }

                // 헤더 + 연락처 목록을 하나의 List로 통합 → 함께 스크롤
                List {
                    // ── 헤더 섹션 (스크롤과 함께 올라감) ──
                    Section {
                        VStack(spacing: 12) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("문자 발송")
                                        .font(.system(size: 24, weight: .bold))
                                        .foregroundColor(.white)
                                    Text("\(userSettings.userTitle) \(userSettings.userName)")
                                        .font(.system(size: 13))
                                        .foregroundColor(.white.opacity(0.8))
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("선택됨")
                                        .font(.system(size: 12))
                                        .foregroundColor(.white.opacity(0.8))
                                    Text("\(selectedCount)명")
                                        .font(.system(size: 28, weight: .bold))
                                        .foregroundColor(.white)
                                }
                                .padding(10)
                                .background(Color.white.opacity(0.15))
                                .cornerRadius(10)
                            }

                            // 검색
                            HStack {
                                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                                TextField("이름, 전화번호 검색", text: $searchText)
                                    .font(.system(size: 15))
                                    .onChange(of: searchText) { _, value in
                                        contactSearchTask?.cancel()
                                        contactSearchTask = Task {
                                            try? await Task.sleep(nanoseconds: 300_000_000)
                                            if !Task.isCancelled {
                                                await MainActor.run { debouncedContactSearch = value }
                                            }
                                        }
                                    }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(Color(.systemBackground))
                            .cornerRadius(10)

                            // 전체선택 / 선택해제 / 발송 초기화
                            HStack {
                                Button(action: selectAll) {
                                    Label("전체선택", systemImage: "checkmark.circle.fill")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color.white.opacity(0.2))
                                        .cornerRadius(20)
                                }
                                Button(action: { selectedIDs.removeAll() }) {
                                    Label("선택해제", systemImage: "xmark.circle")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color.white.opacity(0.2))
                                        .cornerRadius(20)
                                }
                                Button(action: { sentIDs.removeAll() }) {
                                    Label("발송 초기화", systemImage: "arrow.counterclockwise")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color.white.opacity(0.2))
                                        .cornerRadius(20)
                                }
                                Spacer()
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 16)
                    }
                    .listRowBackground(Color.navy)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)

                    // ── 연락처 목록 ──
                    if authStatus == .denied || authStatus == .restricted {
                        Section {
                            VStack(spacing: 16) {
                                Image(systemName: "person.slash").font(.system(size: 48)).foregroundColor(.gray.opacity(0.5))
                                Text("연락처 접근 권한이 필요합니다").font(.system(size: 16)).foregroundColor(.gray)
                                Button("설정에서 허용하기") {
                                    if let url = URL(string: UIApplication.openSettingsURLString) {
                                        UIApplication.shared.open(url)
                                    }
                                }.foregroundColor(.navy)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    } else if isLoading {
                        Section {
                            ProgressView("연락처 불러오는 중...")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 40)
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    } else if allContacts.isEmpty {
                        Section {
                            VStack(spacing: 16) {
                                Image(systemName: "person.2").font(.system(size: 48)).foregroundColor(.gray.opacity(0.5))
                                Text("연락처가 없습니다").font(.system(size: 16)).foregroundColor(.gray)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    } else {
                        ForEach(filteredGroups, id: \.self) { groupName in
                            let contacts = filteredContacts(in: groupName)
                            if !contacts.isEmpty {
                                Section(header: GroupHeader(
                                    name: groupName,
                                    count: contacts.count,
                                    selectedCount: contacts.filter { selectedIDs.contains($0.identifier) }.count,
                                    sentCount: contacts.filter { sentIDs.contains($0.identifier) }.count,
                                    onToggle: { toggleGroup(groupName) }
                                )) {
                                    ForEach(contacts, id: \.identifier) { contact in
                                        ContactRow(
                                            contact: contact,
                                            isSelected: selectedIDs.contains(contact.identifier),
                                            isSent: sentIDs.contains(contact.identifier)
                                        ) {
                                            toggleContact(contact)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 하단 여백 (composer bar 높이만큼)
                    Section { Color.clear.frame(height: 100) }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                .listStyle(.insetGrouped)

                // Bottom Composer Bar
                VStack(spacing: 0) {
                    Divider()
                    VStack(spacing: 8) {
                        // 이미지 미리보기
                        if let img = selectedImage {
                            HStack {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 60, height: 60)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                    .overlay(
                                        Button(action: { selectedImage = nil }) {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundColor(.white)
                                                .shadow(radius: 2)
                                        }
                                        .offset(x: 6, y: -6),
                                        alignment: .topTrailing
                                    )
                                Text("이미지 첨부됨")
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 4)
                        }

                        HStack(spacing: 10) {
                            // 이미지 첨부 버튼
                            Button(action: { showingImagePicker = true }) {
                                Image(systemName: selectedImage != nil ? "photo.fill" : "photo")
                                    .font(.system(size: 20))
                                    .foregroundColor(selectedImage != nil ? .navy : .gray)
                                    .frame(width: 40, height: 40)
                                    .background(Color(.systemGray6))
                                    .cornerRadius(8)
                            }

                            TextField("보낼 메시지를 입력하세요", text: $messageText, axis: .vertical)
                                .lineLimit(3)
                                .font(.system(size: 15))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(Color(.systemGray6))
                                .cornerRadius(10)

                            Button(action: sendSMS) {
                                VStack(spacing: 3) {
                                    Image(systemName: "paperplane.fill")
                                        .font(.system(size: 18))
                                    Text("발송")
                                        .font(.system(size: 11, weight: .medium))
                                }
                                .foregroundColor(.white)
                                .frame(width: 56, height: 56)
                                .background(selectedCount > 0 && !messageText.isEmpty ? Color.navy : Color.gray)
                                .cornerRadius(12)
                            }
                            .disabled(selectedCount == 0 || messageText.isEmpty)
                        }
                        Text(selectedCount > 0 ? "\(selectedCount)명에게 발송 · 전화번호 \(selectedPhones.count)개" : "연락처를 선택하세요")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color(.systemBackground))
                }
            }
            .navigationBarHidden(true)
            .onAppear(perform: requestContactsAccess)
            // 순차발송 오버레이
            .overlay(alignment: .bottom) {
                if isSequentialMode {
                    SequentialSendOverlay(
                        current: sendQueueIndex < sendQueue.count ? sendQueue[sendQueueIndex] : nil,
                        total: sendQueue.count,
                        currentIndex: sendQueueIndex,
                        onNext: openNextSMS,   // 취소 후 같은 사람 재시도
                        onStop: finishSequentialSend
                    )
                    .transition(.move(edge: .bottom))
                }
            }
            // 앱 복귀 감지 → 순차발송 중이면 자동 안내
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                // 순차발송 중 앱으로 돌아오면 오버레이가 자동으로 "다음" 버튼을 보여줌
            }
            .sheet(isPresented: $showingComposer) {
                MessageComposerView(recipients: composerRecipients, body: messageText, image: selectedImage) { result in
                    if result == .sent {
                        messageText = ""
                        selectedImage = nil
                        selectedIDs.removeAll()   // 선택 해제 → 연두색 발송완료 표시만 남음
                    }
                }
            }
            // 순차 발송용 시트
            .sheet(isPresented: $showingSequentialComposer) {
                if sendQueueIndex < sendQueue.count {
                    MessageComposerView(
                        recipients: [sendQueue[sendQueueIndex].phone],
                        body: messageText,
                        image: selectedImage
                    ) { result in
                        showingSequentialComposer = false
                        if result == .sent {
                            // 전송 성공 → 자동으로 다음 사람
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                advanceQueue()
                            }
                        }
                        // 취소했을 경우 오버레이에서 수동으로 다음 버튼 누를 수 있음
                    }
                }
            }
            // 이미지 피커
            .sheet(isPresented: $showingImagePicker) {
                ImagePickerView(selectedImage: $selectedImage)
            }
            // 발송 방식 선택
            .confirmationDialog("발송 방식 선택", isPresented: $showSendModeSheet, titleVisibility: .visible) {
                Button("개별 순차 발송 (\(selectedCount)명 따로따로)") {
                    startSequentialSend()
                }
                Button("단체 동시 발송 (단체방 생성됨)", role: .destructive) {
                    sendGroupSMS()
                }
                Button("취소", role: .cancel) {}
            } message: {
                Text("개별 발송은 한 명씩 메시지 앱이 열립니다.\n보내기 후 앱으로 돌아오면 다음 사람이 준비됩니다.")
            }
            .alert("시뮬레이터 제한", isPresented: $showSimulatorAlert) {
                Button("확인", role: .cancel) {}
            } message: {
                Text("시뮬레이터에서는 문자 발송이 지원되지 않습니다.\n실제 기기에서 테스트해주세요.")
            }
            .alert("연락처 권한 필요", isPresented: $showPermissionAlert) {
                Button("설정 열기") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("취소", role: .cancel) {}
            } message: {
                Text("연락처에 접근하려면 설정에서 권한을 허용해주세요.")
            }
        }
    }

    // MARK: - Actions

    func requestContactsAccess() {
        let store = CNContactStore()
        let status = CNContactStore.authorizationStatus(for: .contacts)
        authStatus = status

        switch status {
        case .authorized, .limited:
            loadContacts()
        case .notDetermined:
            store.requestAccess(for: .contacts) { granted, _ in
                DispatchQueue.main.async {
                    authStatus = CNContactStore.authorizationStatus(for: .contacts)
                    if granted { loadContacts() }
                }
            }
        case .denied, .restricted:
            showPermissionAlert = true
        @unknown default:
            break
        }
    }

    func loadContacts() {
        isLoading = true
        DispatchQueue.global(qos: .userInitiated).async {
            let store = CNContactStore()
            let keys: [CNKeyDescriptor] = [
                CNContactGivenNameKey as CNKeyDescriptor,
                CNContactFamilyNameKey as CNKeyDescriptor,
                CNContactPhoneNumbersKey as CNKeyDescriptor,
                CNContactOrganizationNameKey as CNKeyDescriptor
            ]

            var groupMap: [String: [CNContact]] = [:]
            var groupOrderList: [String] = []
            var allGroupContactIDs: Set<String> = []

            // Fetch groups
            if let fetchedGroups = try? store.groups(matching: nil) {
                for group in fetchedGroups {
                    let predicate = CNContact.predicateForContactsInGroup(withIdentifier: group.identifier)
                    if let contacts = try? store.unifiedContacts(matching: predicate, keysToFetch: keys), !contacts.isEmpty {
                        let filtered = contacts.filter { !$0.phoneNumbers.isEmpty }
                        if !filtered.isEmpty {
                            groupMap[group.name] = filtered
                            groupOrderList.append(group.name)
                            filtered.forEach { allGroupContactIDs.insert($0.identifier) }
                        }
                    }
                }
            }

            // Fetch all contacts → find ungrouped
            let fetchRequest = CNContactFetchRequest(keysToFetch: keys)
            var allFetched: [CNContact] = []
            try? store.enumerateContacts(with: fetchRequest) { contact, _ in
                if !contact.phoneNumbers.isEmpty {
                    allFetched.append(contact)
                }
            }

            let ungrouped = allFetched.filter { !allGroupContactIDs.contains($0.identifier) }
            if !ungrouped.isEmpty {
                groupMap["기타"] = ungrouped.sorted { contactDisplayName($0) < contactDisplayName($1) }
                groupOrderList.append("기타")
            }

            // Sort contacts in each group
            for key in groupMap.keys {
                groupMap[key] = groupMap[key]?.sorted { contactDisplayName($0) < contactDisplayName($1) }
            }

            DispatchQueue.main.async {
                self.groups = groupMap
                self.groupOrder = groupOrderList
                self.allContacts = allFetched
                self.isLoading = false
            }
        }
    }

    func toggleContact(_ contact: CNContact) {
        if selectedIDs.contains(contact.identifier) {
            selectedIDs.remove(contact.identifier)
        } else {
            selectedIDs.insert(contact.identifier)
        }
    }

    func toggleGroup(_ groupName: String) {
        let contacts = groups[groupName] ?? []
        let allSelected = contacts.allSatisfy { selectedIDs.contains($0.identifier) }
        if allSelected {
            contacts.forEach { selectedIDs.remove($0.identifier) }
        } else {
            contacts.forEach { selectedIDs.insert($0.identifier) }
        }
    }

    func selectAll() {
        allContacts.forEach { selectedIDs.insert($0.identifier) }
    }

    func sendSMS() {
        guard !selectedIDs.isEmpty, !messageText.isEmpty else { return }
        guard MFMessageComposeViewController.canSendText() else {
            showSimulatorAlert = true
            return
        }
        showSendModeSheet = true
    }

    // 단체 발송 (기존 방식 - 단체방)
    func sendGroupSMS() {
        sentIDs.formUnion(selectedIDs)
        composerRecipients = selectedPhones
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            showingComposer = true
        }
    }

    // 순차 개별 발송 시작
    func startSequentialSend() {
        let queue = allContacts
            .filter { selectedIDs.contains($0.identifier) }
            .compactMap { contact -> (id: String, name: String, phone: String)? in
                guard let phone = contact.phoneNumbers.first?.value.stringValue else { return nil }
                let cleaned = phone.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "")
                return (id: contact.identifier, name: contactDisplayName(contact), phone: cleaned)
            }
        guard !queue.isEmpty else { return }
        sendQueue = queue
        sendQueueIndex = 0
        isSequentialMode = true
        openNextSMS()
    }

    // 다음 사람에게 문자 열기 (앱 내 시트 방식 - 자동 복귀)
    func openNextSMS() {
        guard sendQueueIndex < sendQueue.count else {
            finishSequentialSend()
            return
        }
        let item = sendQueue[sendQueueIndex]
        sentIDs.insert(item.id)
        // MFMessageComposeViewController 사용: 보내면 자동으로 앱 화면으로 돌아옴
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            showingSequentialComposer = true
        }
    }

    // 다음 순서로 이동 (전송 성공 시 자동 호출 or 오버레이 버튼으로 수동 호출)
    func advanceQueue() {
        sendQueueIndex += 1
        if sendQueueIndex < sendQueue.count {
            openNextSMS()
        } else {
            finishSequentialSend()
        }
    }

    // 완료
    func finishSequentialSend() {
        isSequentialMode = false
        sendQueue = []
        sendQueueIndex = 0
        messageText = ""
        selectedImage = nil
        selectedIDs.removeAll()   // 선택 해제 → 연두색 발송완료 표시만 남음
    }
}

// MARK: - Helper
func contactDisplayName(_ contact: CNContact) -> String {
    let full = "\(contact.familyName)\(contact.givenName)".trimmingCharacters(in: .whitespaces)
    if full.isEmpty { return contact.organizationName.isEmpty ? "이름없음" : contact.organizationName }
    return full
}

// MARK: - Group Header
struct GroupHeader: View {
    let name: String
    let count: Int
    let selectedCount: Int
    let sentCount: Int
    let onToggle: () -> Void

    var allSelected: Bool { selectedCount == count }

    var body: some View {
        HStack {
            Button(action: onToggle) {
                HStack(spacing: 6) {
                    Image(systemName: allSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(allSelected ? .navy : .gray)
                        .font(.system(size: 16))
                    Text(name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                }
            }
            .buttonStyle(.plain)
            Spacer()
            HStack(spacing: 6) {
                if sentCount > 0 {
                    Text("✓ \(sentCount)명 발송완료")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.green)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.12))
                        .cornerRadius(10)
                }
                Text("\(selectedCount)/\(count)명")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Contact Row
struct ContactRow: View {
    let contact: CNContact
    let isSelected: Bool
    let isSent: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // Avatar
                ZStack {
                    Circle()
                        .fill(avatarFill)
                        .frame(width: 40, height: 40)
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                    } else if isSent {
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.green)
                    } else {
                        Text(String(contactDisplayName(contact).prefix(1)))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(contactDisplayName(contact))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.primary)
                    if let phone = contact.phoneNumbers.first?.value.stringValue {
                        Text(phone)
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.navy)
                        .font(.system(size: 20))
                } else if isSent {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green.opacity(0.6))
                        .font(.system(size: 20))
                }
            }
            .contentShape(Rectangle())
            .padding(.vertical, 2)
            .background(rowBackground)
        }
        .buttonStyle(.plain)
    }

    private var avatarFill: Color {
        if isSelected { return Color.navy }
        if isSent { return Color.green.opacity(0.15) }
        return Color(.systemGray5)
    }

    private var rowBackground: Color {
        if isSent && !isSelected { return Color.green.opacity(0.08) }
        return Color.clear
    }
}

// MARK: - Sequential Send Overlay
struct SequentialSendOverlay: View {
    let current: (id: String, name: String, phone: String)?
    let total: Int
    let currentIndex: Int
    let onNext: () -> Void
    let onStop: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // 진행바
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Color.white.opacity(0.2)
                    Color.green
                        .frame(width: geo.size.width * CGFloat(currentIndex) / CGFloat(max(total, 1)))
                }
            }
            .frame(height: 4)

            VStack(spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("개별 순차 발송 중")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white.opacity(0.8))
                        if let item = current {
                            Text(item.name)
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                            Text(item.phone)
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.7))
                        } else {
                            Text("발송 완료!")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.green)
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(min(currentIndex + 1, total)) / \(total)")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundColor(.white)
                        Text("명")
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.7))
                    }
                }

                HStack(spacing: 12) {
                    Button(action: onStop) {
                        Text("중단")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.white.opacity(0.8))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.white.opacity(0.15))
                            .cornerRadius(10)
                    }
                    if current != nil {
                        Button(action: onNext) {
                            HStack(spacing: 6) {
                                Text("취소됨 · 다시 시도 →")
                                    .font(.system(size: 15, weight: .bold))
                            }
                            .foregroundColor(.navy)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.white)
                            .cornerRadius(10)
                        }
                    } else {
                        Button(action: onStop) {
                            Text("✓ 모두 완료")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.navy)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.green)
                                .cornerRadius(10)
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Color.navy)
        .cornerRadius(16, corners: [.topLeft, .topRight])
        .shadow(color: .black.opacity(0.3), radius: 10, x: 0, y: -4)
    }
}

// cornerRadius 특정 모서리만
extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}
struct RoundedCorner: Shape {
    var radius: CGFloat
    var corners: UIRectCorner
    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(roundedRect: rect, byRoundingCorners: corners, cornerRadii: CGSize(width: radius, height: radius))
        return Path(path.cgPath)
    }
}

// MARK: - Message Composer Wrapper
struct MessageComposerView: UIViewControllerRepresentable {
    let recipients: [String]
    let body: String
    var image: UIImage? = nil
    let completion: (MessageComposeResult) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(completion: completion) }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.recipients = recipients
        vc.body = body
        vc.messageComposeDelegate = context.coordinator
        // 이미지 첨부
        if let img = image,
           let data = img.jpegData(compressionQuality: 0.8) {
            vc.addAttachmentData(data, typeIdentifier: "public.jpeg", filename: "image.jpg")
        }
        return vc
    }

    func updateUIViewController(_ uiViewController: MFMessageComposeViewController, context: Context) {}

    class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let completion: (MessageComposeResult) -> Void
        init(completion: @escaping (MessageComposeResult) -> Void) { self.completion = completion }

        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            controller.dismiss(animated: true) { self.completion(result) }
        }
    }
}

// MARK: - Image Picker (PHPickerViewController)
struct ImagePickerView: UIViewControllerRepresentable {
    @Binding var selectedImage: UIImage?
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: ImagePickerView
        init(_ parent: ImagePickerView) { self.parent = parent }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            parent.dismiss()
            guard let provider = results.first?.itemProvider,
                  provider.canLoadObject(ofClass: UIImage.self) else { return }
            provider.loadObject(ofClass: UIImage.self) { object, _ in
                DispatchQueue.main.async {
                    self.parent.selectedImage = object as? UIImage
                }
            }
        }
    }
}
