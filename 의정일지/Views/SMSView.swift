import SwiftUI
import Contacts
import MessageUI

// MARK: - Main SMS View
struct SMSView: View {
    @State private var allContacts: [CNContact] = []
    @State private var groups: [String: [CNContact]] = [:]   // groupName -> contacts
    @State private var groupOrder: [String] = []
    @State private var selectedIDs: Set<String> = []
    @State private var messageText = ""
    @State private var searchText = ""
    @State private var authStatus: CNAuthorizationStatus = .notDetermined
    @State private var showingComposer = false
    @State private var composerRecipients: [String] = []
    @State private var showPermissionAlert = false
    @State private var showSimulatorAlert = false
    @State private var isLoading = false

    var filteredGroups: [String] {
        if searchText.isEmpty { return groupOrder }
        return groupOrder.filter { group in
            group.localizedCaseInsensitiveContains(searchText) ||
            (groups[group] ?? []).contains { contact in
                contactDisplayName(contact).localizedCaseInsensitiveContains(searchText) ||
                contact.phoneNumbers.first.map { $0.value.stringValue }.map {
                    $0.localizedCaseInsensitiveContains(searchText)
                } ?? false
            }
        }
    }

    func filteredContacts(in group: String) -> [CNContact] {
        let contacts = groups[group] ?? []
        if searchText.isEmpty { return contacts }
        return contacts.filter {
            contactDisplayName($0).localizedCaseInsensitiveContains(searchText) ||
            $0.phoneNumbers.first.map { $0.value.stringValue }?.localizedCaseInsensitiveContains(searchText) ?? false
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

                VStack(spacing: 0) {
                    // Header
                    VStack(spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("문자 발송")
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundColor(.white)
                                Text("익산시의원 이도현")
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

                        // Search
                        HStack {
                            Image(systemName: "magnifyingglass").foregroundColor(.gray)
                            TextField("이름, 전화번호 검색", text: $searchText)
                                .font(.system(size: 15))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color(.systemBackground))
                        .cornerRadius(10)

                        // Select All / Clear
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
                            Spacer()
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 16)
                    .background(Color.navy)

                    // Contact List
                    if authStatus == .denied || authStatus == .restricted {
                        VStack(spacing: 16) {
                            Spacer()
                            Image(systemName: "person.slash").font(.system(size: 48)).foregroundColor(.gray.opacity(0.5))
                            Text("연락처 접근 권한이 필요합니다")
                                .font(.system(size: 16)).foregroundColor(.gray)
                            Button("설정에서 허용하기") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .foregroundColor(.navy)
                            Spacer()
                        }
                    } else if isLoading {
                        VStack { Spacer(); ProgressView("연락처 불러오는 중..."); Spacer() }
                    } else if allContacts.isEmpty {
                        VStack(spacing: 16) {
                            Spacer()
                            Image(systemName: "person.2").font(.system(size: 48)).foregroundColor(.gray.opacity(0.5))
                            Text("연락처가 없습니다").font(.system(size: 16)).foregroundColor(.gray)
                            Spacer()
                        }
                    } else {
                        List {
                            ForEach(filteredGroups, id: \.self) { groupName in
                                let contacts = filteredContacts(in: groupName)
                                if !contacts.isEmpty {
                                    Section(header: GroupHeader(name: groupName, count: contacts.count, selectedCount: contacts.filter { selectedIDs.contains($0.identifier) }.count, onToggle: { toggleGroup(groupName) })) {
                                        ForEach(contacts, id: \.identifier) { contact in
                                            ContactRow(
                                                contact: contact,
                                                isSelected: selectedIDs.contains(contact.identifier)
                                            ) {
                                                toggleContact(contact)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .listStyle(.insetGrouped)
                    }

                    // Bottom padding for composer bar
                    Color.clear.frame(height: 120)
                }

                // Bottom Composer Bar
                VStack(spacing: 0) {
                    Divider()
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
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
            .sheet(isPresented: $showingComposer) {
                MessageComposerView(recipients: composerRecipients, body: messageText) { result in
                    if result == .sent {
                        messageText = ""
                        selectedIDs.removeAll()
                    }
                }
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
        guard MFMessageComposeViewController.canSendText() else {
            showSimulatorAlert = true
            return
        }
        composerRecipients = selectedPhones
        showingComposer = true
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
            Text("\(selectedCount)/\(count)명")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Contact Row
struct ContactRow: View {
    let contact: CNContact
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // Avatar
                ZStack {
                    Circle()
                        .fill(isSelected ? Color.navy : Color(.systemGray5))
                        .frame(width: 40, height: 40)
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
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
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Message Composer Wrapper
struct MessageComposerView: UIViewControllerRepresentable {
    let recipients: [String]
    let body: String
    let completion: (MessageComposeResult) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(completion: completion) }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.recipients = recipients
        vc.body = body
        vc.messageComposeDelegate = context.coordinator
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
