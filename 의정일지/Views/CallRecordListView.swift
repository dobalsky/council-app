import SwiftUI
import CoreData
import Contacts
import ContactsUI

struct CallRecordListView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var userSettings: UserSettings

    // Separate FetchRequest for today count only
    @FetchRequest(
        sortDescriptors: [],
        predicate: NSPredicate(
            format: "date >= %@ AND date < %@",
            Calendar.current.startOfDay(for: Date()) as CVarArg,
            Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))! as CVarArg
        )
    )
    private var todayRecords: FetchedResults<CallRecordEntity>

    // Separate FetchRequest for CSV export (all records, no filter)
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \CallRecordEntity.date, ascending: false)]
    )
    private var allRecordsForExport: FetchedResults<CallRecordEntity>

    @State private var searchText = ""
    @State private var debouncedSearch = ""
    @State private var searchTask: Task<Void, Never>?
    @State private var selectedFavorability = "전체"
    @State private var showingAddForm = false
    @State private var selectedRecord: CallRecordEntity?
    @State private var showingShareSheet = false
    @State private var csvURL: URL?
    @State private var showingContactPicker = false
    @State private var prefilledRecord: (name: String, phone: String)?

    let favorabilityFilters = ["전체", "우호", "무반응", "불만"]

    var todayCount: Int { todayRecords.count }

    var body: some View {
        NavigationView {
            ZStack(alignment: .bottomTrailing) {
                Color(.systemGroupedBackground).ignoresSafeArea()

                CallRecordListContent(
                    searchText: debouncedSearch,
                    favorability: selectedFavorability,
                    onSelect: { record in selectedRecord = record }
                ) {
                    VStack(spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("전화기록")
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundColor(.white)
                                Text("\(userSettings.userTitle) \(userSettings.userName)")
                                    .font(.system(size: 13))
                                    .foregroundColor(.white.opacity(0.8))
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("오늘 통화")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.8))
                                Text("\(todayCount)건")
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundColor(.white)
                            }
                            .padding(10)
                            .background(Color.white.opacity(0.15))
                            .cornerRadius(10)
                        }

                        HStack {
                            Image(systemName: "magnifyingglass").foregroundColor(.gray)
                            TextField("이름, 전화번호, 내용으로 검색", text: $searchText)
                                .font(.system(size: 15))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color(.systemBackground))
                        .cornerRadius(10)
                        .onChange(of: searchText) { _, value in
                            searchTask?.cancel()
                            searchTask = Task {
                                try? await Task.sleep(nanoseconds: 300_000_000)
                                if !Task.isCancelled {
                                    await MainActor.run { debouncedSearch = value }
                                }
                            }
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(favorabilityFilters, id: \.self) { filter in
                                    Button(action: { selectedFavorability = filter }) {
                                        HStack(spacing: 4) {
                                            if filter != "전체" {
                                                Circle()
                                                    .fill(favorabilityColor(filter))
                                                    .frame(width: 6, height: 6)
                                            }
                                            Text(filter)
                                                .font(.system(size: 13, weight: .medium))
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 7)
                                        .background(selectedFavorability == filter ? Color.white : Color.white.opacity(0.2))
                                        .foregroundColor(selectedFavorability == filter ? .navy : .white)
                                        .cornerRadius(20)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 16)
                    .background(Color.navy)
                }

                // FAB
                Button(action: { showingAddForm = true }) {
                    Image(systemName: "plus")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 56, height: 56)
                        .background(Color.navy)
                        .clipShape(Circle())
                        .shadow(color: Color.navy.opacity(0.4), radius: 8, x: 0, y: 4)
                }
                .padding(.trailing, 20)
                .padding(.bottom, 24)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: { showingContactPicker = true }) {
                        Image(systemName: "person.crop.circle.badge.plus")
                            .foregroundColor(.navy)
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: exportCSV) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundColor(.navy)
                    }
                }
            }
            .sheet(isPresented: $showingContactPicker) {
                ContactPickerView { contact in
                    let fullName = "\(contact.familyName)\(contact.givenName)".trimmingCharacters(in: .whitespaces)
                    let name = fullName.isEmpty ? (contact.organizationName.isEmpty ? "" : contact.organizationName) : fullName
                    let phone = contact.phoneNumbers.first?.value.stringValue ?? ""
                    prefilledRecord = (name: name, phone: phone)
                    showingContactPicker = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        showingAddForm = true
                    }
                }
            }
            .sheet(isPresented: $showingAddForm) {
                if let prefilled = prefilledRecord {
                    CallRecordFormView(record: nil, prefilledName: prefilled.name, prefilledPhone: prefilled.phone)
                        .onDisappear { prefilledRecord = nil }
                } else {
                    CallRecordFormView(record: nil)
                }
            }
            .sheet(item: $selectedRecord) { record in
                CallRecordDetailView(record: record)
            }
            .sheet(isPresented: $showingShareSheet) {
                if let url = csvURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }

    private func exportCSV() {
        let allRecords = Array(allRecordsForExport)
        if let url = CSVExporter.exportCallRecords(allRecords) {
            csvURL = url
            showingShareSheet = true
        }
    }
}

// MARK: - Call Record List Content (inner view with dynamic FetchRequest)
struct CallRecordListContent<Header: View>: View {
    @Environment(\.managedObjectContext) private var viewContext
    @FetchRequest var records: FetchedResults<CallRecordEntity>

    var onSelect: (CallRecordEntity) -> Void
    let header: Header

    init(searchText: String, favorability: String, onSelect: @escaping (CallRecordEntity) -> Void, @ViewBuilder header: () -> Header) {
        self.onSelect = onSelect
        self.header = header()

        var predicates: [NSPredicate] = []
        if !searchText.isEmpty {
            predicates.append(NSPredicate(
                format: "name CONTAINS[cd] %@ OR phone CONTAINS[cd] %@ OR content CONTAINS[cd] %@",
                searchText, searchText, searchText
            ))
        }
        if favorability != "전체" {
            predicates.append(NSPredicate(format: "favorability == %@", favorability))
        }
        let compound = predicates.isEmpty
            ? nil
            : NSCompoundPredicate(andPredicateWithSubpredicates: predicates)

        _records = FetchRequest(
            sortDescriptors: [NSSortDescriptor(keyPath: \CallRecordEntity.date, ascending: false)],
            predicate: compound,
            animation: .default
        )
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                header  // 헤더가 목록과 함께 스크롤

                if records.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "phone.slash")
                            .font(.system(size: 48))
                            .foregroundColor(.gray.opacity(0.5))
                        Text("전화 기록이 없습니다")
                            .font(.system(size: 16))
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 80)
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(records, id: \.id) { record in
                            CallRecordCard(record: record)
                                .onTapGesture { onSelect(record) }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 16)
                    .padding(.bottom, 80)
                }
            }
        }
    }
}

// MARK: - Call Record Card
struct CallRecordCard: View {
    @Environment(\.managedObjectContext) private var viewContext

    let record: CallRecordEntity

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Top Row
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(record.name ?? "")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.primary)
                    HStack(spacing: 4) {
                        Image(systemName: "phone")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Text(record.phone ?? "")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    FavorabilityBadge(favorability: record.favorability ?? "무반응")
                    Text((record.date ?? Date()).koreanFormatted)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }

            if let content = record.content, !content.isEmpty {
                Divider()
                Text(content)
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            Divider()

            // Bottom Row: Inline Favorability Buttons + Call Button
            HStack(spacing: 8) {
                Text("우호도:")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)

                // 우호
                InlineFavorabilityButton(
                    label: "우호",
                    color: .green,
                    isSelected: record.favorability == "우호"
                ) {
                    updateFavorability("우호")
                }

                // 무반응
                InlineFavorabilityButton(
                    label: "무반응",
                    color: .gray,
                    isSelected: record.favorability == "무반응"
                ) {
                    updateFavorability("무반응")
                }

                // 불만
                InlineFavorabilityButton(
                    label: "불만",
                    color: .red,
                    isSelected: record.favorability == "불만"
                ) {
                    updateFavorability("불만")
                }

                Spacer()

                // Call Button
                if let phone = record.phone, !phone.isEmpty {
                    Button(action: {
                        let cleaned = phone.cleanedPhone
                        if let url = URL(string: "tel://\(cleaned)") {
                            UIApplication.shared.open(url)
                        }
                    }) {
                        Image(systemName: "phone.fill")
                            .font(.system(size: 14))
                            .foregroundColor(.white)
                            .frame(width: 32, height: 32)
                            .background(Color.navy)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .councilCardStyle()
    }

    private func updateFavorability(_ value: String) {
        record.favorability = value
        do {
            try viewContext.save()
        } catch {
            print("우호도 업데이트 오류: \(error)")
        }
    }
}

// MARK: - Favorability Badge
struct FavorabilityBadge: View {
    let favorability: String

    var color: Color {
        favorabilityColor(favorability)
    }

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(favorability)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(color)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(color.opacity(0.12))
        .cornerRadius(20)
    }
}

// MARK: - Inline Favorability Button
struct InlineFavorabilityButton: View {
    let label: String
    let color: Color
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 11, weight: isSelected ? .bold : .regular))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(isSelected ? color.opacity(0.15) : Color(.systemGray6))
                .foregroundColor(isSelected ? color : .secondary)
                .cornerRadius(10)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(isSelected ? color : Color.clear, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Favorability Color Helper (global)
func favorabilityColor(_ value: String) -> Color {
    switch value {
    case "우호": return .green
    case "무반응": return .gray
    case "불만": return .red
    default: return .gray
    }
}

// MARK: - Call Record Detail View
struct CallRecordDetailView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let record: CallRecordEntity

    @State private var showingEditForm = false
    @State private var showingDeleteAlert = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 0) {
                    // Top Banner
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.2))
                                .frame(width: 64, height: 64)
                            Image(systemName: "phone.fill")
                                .font(.system(size: 28))
                                .foregroundColor(.white)
                        }
                        Text(record.name ?? "")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.white)

                        FavorabilityBadge(favorability: record.favorability ?? "무반응")

                        if let phone = record.phone, !phone.isEmpty {
                            Button(action: {
                                let cleaned = phone.cleanedPhone
                                if let url = URL(string: "tel://\(cleaned)") {
                                    UIApplication.shared.open(url)
                                }
                            }) {
                                Label(phone, systemImage: "phone.fill")
                                    .font(.system(size: 15, weight: .medium))
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 10)
                                    .background(Color.white.opacity(0.2))
                                    .foregroundColor(.white)
                                    .cornerRadius(20)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
                    .background(Color.navy)

                    // Fields
                    VStack(spacing: 0) {
                        DetailRow(label: "전화번호", value: record.phone ?? "", isPhone: true, phone: record.phone ?? "")
                        DetailRow(label: "통화일시", value: (record.date ?? Date()).koreanFormattedWithTime)
                        DetailRow(label: "우호도", value: record.favorability ?? "무반응")
                        DetailRow(label: "통화내용", value: record.content ?? "", isMultiline: true)
                        DetailRow(label: "메모", value: record.memo ?? "", isMultiline: true)
                        DetailRow(label: "등록일", value: (record.createdAt ?? Date()).koreanFormatted)
                    }
                    .background(Color(.systemBackground))
                    .cornerRadius(12)
                    .padding(16)

                    // Action Buttons
                    HStack(spacing: 12) {
                        Button(action: { showingEditForm = true }) {
                            Label("수정", systemImage: "pencil")
                                .font(.system(size: 15, weight: .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Color.navy)
                                .foregroundColor(.white)
                                .cornerRadius(12)
                        }
                        Button(action: { showingDeleteAlert = true }) {
                            Label("삭제", systemImage: "trash")
                                .font(.system(size: 15, weight: .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Color.red.opacity(0.9))
                                .foregroundColor(.white)
                                .cornerRadius(12)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 30)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("통화 상세")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("닫기") { dismiss() }
                        .foregroundColor(.navy)
                }
            }
            .sheet(isPresented: $showingEditForm) {
                CallRecordFormView(record: record)
            }
            .alert("기록 삭제", isPresented: $showingDeleteAlert) {
                Button("삭제", role: .destructive) {
                    deleteRecord()
                }
                Button("취소", role: .cancel) {}
            } message: {
                Text("\(record.name ?? "")님의 전화 기록을 삭제하시겠습니까?")
            }
        }
    }

    private func deleteRecord() {
        viewContext.delete(record)
        do {
            try viewContext.save()
            dismiss()
        } catch {
            print("전화기록 삭제 오류: \(error)")
        }
    }
}

// MARK: - Contact Picker View
struct ContactPickerView: UIViewControllerRepresentable {
    let onSelect: (CNContact) -> Void

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let picker = CNContactPickerViewController()
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ vc: CNContactPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onSelect: onSelect) }

    class Coordinator: NSObject, CNContactPickerDelegate {
        let onSelect: (CNContact) -> Void
        init(onSelect: @escaping (CNContact) -> Void) { self.onSelect = onSelect }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            onSelect(contact)
        }
    }
}
