import SwiftUI
import CoreData

struct BusinessCardListView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @EnvironmentObject var userSettings: UserSettings

    // Separate FetchRequest for today count only
    @FetchRequest(
        sortDescriptors: [],
        predicate: NSPredicate(
            format: "createdAt >= %@ AND createdAt < %@",
            Calendar.current.startOfDay(for: Date()) as CVarArg,
            Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))! as CVarArg
        )
    )
    private var todayCards: FetchedResults<BusinessCardEntity>

    // Separate FetchRequest for CSV export (all records, no filter)
    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \BusinessCardEntity.createdAt, ascending: false)]
    )
    private var allCardsForExport: FetchedResults<BusinessCardEntity>

    @State private var searchText = ""
    @State private var debouncedSearch = ""
    @State private var searchTask: Task<Void, Never>?
    @State private var showingAddForm = false
    @State private var selectedCard: BusinessCardEntity?
    @State private var showingShareSheet = false
    @State private var csvURL: URL?

    var todayCount: Int { todayCards.count }

    var body: some View {
        NavigationView {
            ZStack(alignment: .bottomTrailing) {
                Color(.systemGroupedBackground).ignoresSafeArea()

                BusinessCardListContent(
                    searchText: debouncedSearch,
                    onSelect: { card in selectedCard = card }
                ) {
                    VStack(spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("명함관리")
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundColor(.white)
                                Text("\(userSettings.userTitle) \(userSettings.userName)")
                                    .font(.system(size: 13))
                                    .foregroundColor(.white.opacity(0.8))
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("오늘 명함")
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
                            TextField("이름, 소속, 직함으로 검색", text: $searchText)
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
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: exportCSV) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundColor(.navy)
                    }
                }
            }
            .sheet(isPresented: $showingAddForm) {
                BusinessCardFormView(card: nil)
            }
            .sheet(item: $selectedCard) { card in
                BusinessCardDetailView(card: card)
            }
            .sheet(isPresented: $showingShareSheet) {
                if let url = csvURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }

    private func exportCSV() {
        let allCards = Array(allCardsForExport)
        if let url = CSVExporter.exportBusinessCards(allCards) {
            csvURL = url
            showingShareSheet = true
        }
    }
}

// MARK: - Business Card List Content (inner view with dynamic FetchRequest)
struct BusinessCardListContent<Header: View>: View {
    @Environment(\.managedObjectContext) private var viewContext
    @FetchRequest var cards: FetchedResults<BusinessCardEntity>

    var onSelect: (BusinessCardEntity) -> Void
    let header: Header

    init(searchText: String, onSelect: @escaping (BusinessCardEntity) -> Void, @ViewBuilder header: () -> Header) {
        self.onSelect = onSelect
        self.header = header()

        let predicate: NSPredicate? = searchText.isEmpty
            ? nil
            : NSPredicate(
                format: "name CONTAINS[cd] %@ OR organization CONTAINS[cd] %@",
                searchText, searchText
            )

        _cards = FetchRequest(
            sortDescriptors: [NSSortDescriptor(keyPath: \BusinessCardEntity.createdAt, ascending: false)],
            predicate: predicate,
            animation: .default
        )
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                header  // 헤더가 목록과 함께 스크롤

                if cards.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "creditcard.and.123")
                            .font(.system(size: 48))
                            .foregroundColor(.gray.opacity(0.5))
                        Text("명함 내역이 없습니다")
                            .font(.system(size: 16))
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 80)
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(cards, id: \.id) { card in
                            BusinessCardCard(card: card)
                                .onTapGesture { onSelect(card) }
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

// MARK: - Business Card Card View
struct BusinessCardCard: View {
    let card: BusinessCardEntity

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                // Left: Avatar
                ZStack {
                    Circle()
                        .fill(Color.navy.opacity(0.1))
                        .frame(width: 48, height: 48)
                    Text(String((card.name ?? "?").prefix(1)))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.navy)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(card.name ?? "")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.primary)
                    HStack(spacing: 4) {
                        if let title = card.title_, !title.isEmpty {
                            Text(title)
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                            Text("·")
                                .foregroundColor(.secondary)
                        }
                        Text(card.organization ?? "")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                // Call Button
                if let phone = card.phone, !phone.isEmpty {
                    Button(action: {
                        let cleaned = phone.cleanedPhone
                        if let url = URL(string: "tel://\(cleaned)") {
                            UIApplication.shared.open(url)
                        }
                    }) {
                        Image(systemName: "phone.fill")
                            .font(.system(size: 16))
                            .foregroundColor(.white)
                            .frame(width: 36, height: 36)
                            .background(Color.navy)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()

            HStack {
                HStack(spacing: 4) {
                    Image(systemName: "phone")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    Text(card.phone ?? "")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Text((card.date ?? Date()).koreanFormatted)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }

            if let context = card.meetingContext, !context.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "text.bubble")
                        .font(.system(size: 11))
                        .foregroundColor(.navy.opacity(0.7))
                    Text(context)
                        .font(.system(size: 13))
                        .foregroundColor(.navy.opacity(0.7))
                        .lineLimit(1)
                }
            }
        }
        .padding(14)
        .councilCardStyle()
    }
}

// MARK: - Business Card Detail View
struct BusinessCardDetailView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let card: BusinessCardEntity

    @State private var showingEditForm = false
    @State private var showingDeleteAlert = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 0) {
                    // Top Banner
                    VStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.2))
                                .frame(width: 72, height: 72)
                            Text(String((card.name ?? "?").prefix(1)))
                                .font(.system(size: 32, weight: .bold))
                                .foregroundColor(.white)
                        }
                        Text(card.name ?? "")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.white)
                        HStack(spacing: 6) {
                            if let title = card.title_, !title.isEmpty {
                                Text(title)
                                    .font(.system(size: 14))
                                    .foregroundColor(.white.opacity(0.9))
                                Text("|")
                                    .foregroundColor(.white.opacity(0.5))
                            }
                            Text(card.organization ?? "")
                                .font(.system(size: 14))
                                .foregroundColor(.white.opacity(0.9))
                        }

                        // Call Button
                        if let phone = card.phone, !phone.isEmpty {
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
                        DetailRow(label: "전화번호", value: card.phone ?? "", isPhone: true, phone: card.phone ?? "")
                        DetailRow(label: "만남일자", value: (card.date ?? Date()).koreanFormatted)
                        DetailRow(label: "만남상황", value: card.meetingContext ?? "", isMultiline: true)
                        DetailRow(label: "메모", value: card.memo ?? "", isMultiline: true)
                        DetailRow(label: "등록일", value: (card.createdAt ?? Date()).koreanFormatted)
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
            .navigationTitle("명함 상세")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("닫기") { dismiss() }
                        .foregroundColor(.navy)
                }
            }
            .sheet(isPresented: $showingEditForm) {
                BusinessCardFormView(card: card)
            }
            .alert("명함 삭제", isPresented: $showingDeleteAlert) {
                Button("삭제", role: .destructive) {
                    deleteCard()
                }
                Button("취소", role: .cancel) {}
            } message: {
                Text("\(card.name ?? "")님의 명함을 삭제하시겠습니까?")
            }
        }
    }

    private func deleteCard() {
        viewContext.delete(card)
        do {
            try viewContext.save()
            dismiss()
        } catch {
            print("명함 삭제 오류: \(error)")
        }
    }
}
