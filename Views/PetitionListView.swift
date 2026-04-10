import SwiftUI
import CoreData

struct PetitionListView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \PetitionEntity.date, ascending: false)],
        animation: .default
    )
    private var petitions: FetchedResults<PetitionEntity>

    @State private var searchText = ""
    @State private var selectedStatus = "전체"
    @State private var showingAddForm = false
    @State private var selectedPetition: PetitionEntity?
    @State private var showingShareSheet = false
    @State private var csvURL: URL?

    let statusFilters = ["전체", "접수", "진행중", "해결"]

    var filteredPetitions: [PetitionEntity] {
        petitions.filter { p in
            let matchesSearch = searchText.isEmpty ||
                (p.name ?? "").localizedCaseInsensitiveContains(searchText) ||
                (p.region ?? "").localizedCaseInsensitiveContains(searchText) ||
                (p.content ?? "").localizedCaseInsensitiveContains(searchText)
            let matchesStatus = selectedStatus == "전체" || p.status == selectedStatus
            return matchesSearch && matchesStatus
        }
    }

    var todayCount: Int {
        petitions.filter { ($0.date ?? Date()).isToday }.count
    }

    var body: some View {
        NavigationView {
            ZStack(alignment: .bottomTrailing) {
                Color(.systemGroupedBackground).ignoresSafeArea()

                VStack(spacing: 0) {
                    // Header
                    VStack(spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("민원관리")
                                    .font(.system(size: 24, weight: .bold))
                                    .foregroundColor(.white)
                                Text("익산시의원 이도현")
                                    .font(.system(size: 13))
                                    .foregroundColor(.white.opacity(0.8))
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("오늘 민원")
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

                        // Search Bar
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.gray)
                            TextField("이름, 지역, 내용으로 검색", text: $searchText)
                                .font(.system(size: 15))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color(.systemBackground))
                        .cornerRadius(10)

                        // Filter Buttons
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(statusFilters, id: \.self) { filter in
                                    Button(action: { selectedStatus = filter }) {
                                        Text(filter)
                                            .font(.system(size: 13, weight: .medium))
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 7)
                                            .background(selectedStatus == filter ? Color.white : Color.white.opacity(0.2))
                                            .foregroundColor(selectedStatus == filter ? .navy : .white)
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

                    // List
                    if filteredPetitions.isEmpty {
                        VStack(spacing: 16) {
                            Spacer()
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.system(size: 48))
                                .foregroundColor(.gray.opacity(0.5))
                            Text("민원 내역이 없습니다")
                                .font(.system(size: 16))
                                .foregroundColor(.gray)
                            Spacer()
                        }
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 12) {
                                ForEach(filteredPetitions, id: \.id) { petition in
                                    PetitionCard(petition: petition)
                                        .onTapGesture {
                                            selectedPetition = petition
                                        }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 16)
                            .padding(.bottom, 80)
                        }
                    }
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
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: exportCSV) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundColor(.navy)
                    }
                }
            }
            .sheet(isPresented: $showingAddForm) {
                PetitionFormView(petition: nil)
            }
            .sheet(item: $selectedPetition) { petition in
                PetitionDetailView(petition: petition)
            }
            .sheet(isPresented: $showingShareSheet) {
                if let url = csvURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }

    private func exportCSV() {
        let allPetitions = Array(petitions)
        if let url = CSVExporter.exportPetitions(allPetitions) {
            csvURL = url
            showingShareSheet = true
        }
    }
}

// MARK: - Petition Card
struct PetitionCard: View {
    let petition: PetitionEntity

    var statusColor: Color {
        switch petition.status {
        case "접수": return .blue
        case "진행중": return .orange
        case "해결": return .green
        default: return .gray
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(petition.name ?? "")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.primary)
                    HStack(spacing: 6) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(.navy)
                        Text(petition.region ?? "")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    Text(petition.status ?? "")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(statusColor.opacity(0.15))
                        .foregroundColor(statusColor)
                        .cornerRadius(20)
                    Text((petition.date ?? Date()).koreanFormatted)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }

            Divider()

            Text(petition.content ?? "")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(14)
        .councilCardStyle()
    }
}

// MARK: - Petition Detail View
struct PetitionDetailView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let petition: PetitionEntity

    @State private var showingEditForm = false
    @State private var showingDeleteAlert = false

    var statusColor: Color {
        switch petition.status {
        case "접수": return .blue
        case "진행중": return .orange
        case "해결": return .green
        default: return .gray
        }
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 0) {
                    // Top Banner
                    VStack(spacing: 8) {
                        Text(petition.name ?? "")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.white)
                        Text(petition.status ?? "")
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(statusColor)
                            .foregroundColor(.white)
                            .cornerRadius(20)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(Color.navy)

                    // Fields
                    VStack(spacing: 0) {
                        DetailRow(label: "전화번호", value: petition.phone ?? "", isPhone: true, phone: petition.phone ?? "")
                        DetailRow(label: "지역", value: petition.region ?? "")
                        DetailRow(label: "접수일", value: (petition.date ?? Date()).koreanFormatted)
                        DetailRow(label: "내용", value: petition.content ?? "", isMultiline: true)
                        DetailRow(label: "처리내용", value: petition.processContent ?? "", isMultiline: true)
                        DetailRow(label: "등록일", value: (petition.createdAt ?? Date()).koreanFormatted)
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
            .navigationTitle("민원 상세")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("닫기") { dismiss() }
                        .foregroundColor(.navy)
                }
            }
            .sheet(isPresented: $showingEditForm) {
                PetitionFormView(petition: petition)
            }
            .alert("민원 삭제", isPresented: $showingDeleteAlert) {
                Button("삭제", role: .destructive) {
                    deletePetition()
                }
                Button("취소", role: .cancel) {}
            } message: {
                Text("\(petition.name ?? "")님의 민원을 삭제하시겠습니까?")
            }
        }
    }

    private func deletePetition() {
        viewContext.delete(petition)
        do {
            try viewContext.save()
            dismiss()
        } catch {
            print("민원 삭제 오류: \(error)")
        }
    }
}

// MARK: - Detail Row Helper
struct DetailRow: View {
    let label: String
    let value: String
    var isMultiline: Bool = false
    var isPhone: Bool = false
    var phone: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: isMultiline ? .top : .center) {
                Text(label)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
                    .frame(width: 70, alignment: .leading)
                if isMultiline {
                    Text(value.isEmpty ? "-" : value)
                        .font(.system(size: 15))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                } else if isPhone && !phone.isEmpty {
                    Button(action: {
                        let cleaned = phone.cleanedPhone
                        if let url = URL(string: "tel://\(cleaned)") {
                            UIApplication.shared.open(url)
                        }
                    }) {
                        HStack(spacing: 4) {
                            Text(value.isEmpty ? "-" : value)
                                .font(.system(size: 15))
                                .foregroundColor(.navy)
                            Image(systemName: "phone.fill")
                                .font(.system(size: 12))
                                .foregroundColor(.navy)
                        }
                    }
                    Spacer()
                } else {
                    Text(value.isEmpty ? "-" : value)
                        .font(.system(size: 15))
                        .foregroundColor(.primary)
                    Spacer()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            Divider().padding(.leading, 86)
        }
    }
}
