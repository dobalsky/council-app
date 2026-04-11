import SwiftUI
import CoreData
import UIKit

// MARK: - Main View
struct PetitionListView: View {
    @EnvironmentObject var userSettings: UserSettings
    @StateObject private var viewModel = PetitionViewModel()

    @State private var selectedPetition: PetitionEntity?
    @State private var showingAddForm = false
    @State private var showingShareSheet = false
    @State private var csvURL: URL?

    var body: some View {
        NavigationView {
            ZStack(alignment: .bottomTrailing) {
                Color(.systemGroupedBackground).ignoresSafeArea()

                VStack(spacing: 0) {
                    // ── 헤더 (네이비) ──
                    VStack(spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("민원관리")
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundColor(.white)
                                Text("\(userSettings.userTitle) \(userSettings.userName)")
                                    .font(.system(size: 13))
                                    .foregroundColor(.white.opacity(0.8))
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("오늘 민원")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.8))
                                Text("\(viewModel.todayCount)건")
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundColor(.white)
                            }
                            .padding(10)
                            .background(Color.white.opacity(0.15))
                            .cornerRadius(10)
                        }

                        // 검색창
                        HStack {
                            Image(systemName: "magnifyingglass").foregroundColor(.gray)
                            TextField("이름, 지역, 내용으로 검색", text: $viewModel.searchText)
                                .font(.system(size: 15))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color(.systemBackground))
                        .cornerRadius(10)

                        // 상태 필터
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(viewModel.statusFilters, id: \.self) { filter in
                                    Button(action: { viewModel.selectedStatus = filter }) {
                                        Text(filter)
                                            .font(.system(size: 13, weight: .medium))
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 7)
                                            .background(viewModel.selectedStatus == filter
                                                        ? Color.white : Color.white.opacity(0.2))
                                            .foregroundColor(viewModel.selectedStatus == filter
                                                            ? .navy : .white)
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

                    // ── UITableView ──
                    if viewModel.petitions.isEmpty {
                        VStack(spacing: 16) {
                            Spacer()
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.system(size: 48))
                                .foregroundColor(.gray.opacity(0.4))
                            Text("민원 내역이 없습니다")
                                .font(.system(size: 16))
                                .foregroundColor(.gray)
                            Spacer()
                        }
                    } else {
                        PetitionTableView(petitions: viewModel.petitions) { petition in
                            selectedPetition = petition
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
                        Image(systemName: "square.and.arrow.up").foregroundColor(.navy)
                    }
                }
            }
            .sheet(isPresented: $showingAddForm) { PetitionFormView(petition: nil) }
            .sheet(item: $selectedPetition) { PetitionDetailView(petition: $0) }
            .sheet(isPresented: $showingShareSheet) {
                if let url = csvURL { ShareSheet(items: [url]) }
            }
        }
    }

    private func exportCSV() {
        if let url = viewModel.exportCSV() {
            csvURL = url
            showingShareSheet = true
        }
    }
}

// MARK: - UITableView Wrapper
struct PetitionTableView: UIViewRepresentable {
    let petitions: [PetitionEntity]
    let onSelect: (PetitionEntity) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(petitions: petitions, onSelect: onSelect)
    }

    func makeUIView(context: Context) -> UITableView {
        let tv = UITableView(frame: .zero, style: .insetGrouped)
        tv.register(PetitionCell.self, forCellReuseIdentifier: PetitionCell.reuseID)
        tv.dataSource = context.coordinator
        tv.delegate   = context.coordinator
        tv.backgroundColor = UIColor.systemGroupedBackground
        tv.separatorStyle  = .none
        tv.rowHeight           = UITableView.automaticDimension
        tv.estimatedRowHeight  = 110
        tv.contentInset        = UIEdgeInsets(top: 0, left: 0, bottom: 80, right: 0)
        return tv
    }

    func updateUIView(_ tv: UITableView, context: Context) {
        context.coordinator.petitions = petitions
        context.coordinator.onSelect  = onSelect
        tv.reloadData()
    }

    // MARK: Coordinator
    class Coordinator: NSObject, UITableViewDataSource, UITableViewDelegate {
        var petitions: [PetitionEntity]
        var onSelect: (PetitionEntity) -> Void

        init(petitions: [PetitionEntity], onSelect: @escaping (PetitionEntity) -> Void) {
            self.petitions = petitions
            self.onSelect  = onSelect
        }

        func tableView(_ tv: UITableView, numberOfRowsInSection section: Int) -> Int {
            petitions.count
        }

        func tableView(_ tv: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
            let cell = tv.dequeueReusableCell(withIdentifier: PetitionCell.reuseID,
                                              for: indexPath) as! PetitionCell
            cell.configure(with: petitions[indexPath.row])
            return cell
        }

        func tableView(_ tv: UITableView, didSelectRowAt indexPath: IndexPath) {
            tv.deselectRow(at: indexPath, animated: true)
            onSelect(petitions[indexPath.row])
        }
    }
}

// MARK: - UITableViewCell
final class PetitionCell: UITableViewCell {
    static let reuseID = "PetitionCell"

    // ── 서브뷰 ──
    private let card        = UIView()
    private let nameLabel   = UILabel()
    private let regionLabel = UILabel()
    private let statusBadge = BadgeLabel()
    private let dateLabel   = UILabel()
    private let separator   = UIView()
    private let contentLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func setupUI() {
        backgroundColor = .clear
        selectionStyle  = .none

        // 카드 배경
        card.backgroundColor = .systemBackground
        card.layer.cornerRadius  = 12
        card.layer.shadowColor   = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.06
        card.layer.shadowRadius  = 4
        card.layer.shadowOffset  = CGSize(width: 0, height: 2)
        card.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)

        // 이름
        nameLabel.font = .systemFont(ofSize: 16, weight: .bold)
        nameLabel.translatesAutoresizingMaskIntoConstraints = false

        // 지역
        regionLabel.font      = .systemFont(ofSize: 13)
        regionLabel.textColor = .secondaryLabel
        regionLabel.translatesAutoresizingMaskIntoConstraints = false

        // 상태 뱃지
        statusBadge.font              = .systemFont(ofSize: 12, weight: .semibold)
        statusBadge.textAlignment     = .center
        statusBadge.layer.cornerRadius = 10
        statusBadge.layer.masksToBounds = true
        statusBadge.translatesAutoresizingMaskIntoConstraints = false

        // 날짜
        dateLabel.font          = .systemFont(ofSize: 11)
        dateLabel.textColor     = .secondaryLabel
        dateLabel.textAlignment = .right
        dateLabel.translatesAutoresizingMaskIntoConstraints = false

        // 구분선
        separator.backgroundColor = UIColor.separator.withAlphaComponent(0.4)
        separator.translatesAutoresizingMaskIntoConstraints = false

        // 내용 미리보기
        contentLabel.font           = .systemFont(ofSize: 14)
        contentLabel.textColor      = .secondaryLabel
        contentLabel.numberOfLines  = 2
        contentLabel.translatesAutoresizingMaskIntoConstraints = false

        [nameLabel, regionLabel, statusBadge, dateLabel, separator, contentLabel]
            .forEach { card.addSubview($0) }

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),

            nameLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            nameLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: statusBadge.leadingAnchor, constant: -8),

            regionLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 3),
            regionLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),

            statusBadge.centerYAnchor.constraint(equalTo: nameLabel.centerYAnchor),
            statusBadge.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

            dateLabel.topAnchor.constraint(equalTo: statusBadge.bottomAnchor, constant: 4),
            dateLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),

            separator.topAnchor.constraint(equalTo: regionLabel.bottomAnchor, constant: 10),
            separator.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            separator.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            separator.heightAnchor.constraint(equalToConstant: 0.5),

            contentLabel.topAnchor.constraint(equalTo: separator.bottomAnchor, constant: 8),
            contentLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            contentLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            contentLabel.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
        ])
    }

    func configure(with p: PetitionEntity) {
        nameLabel.text    = p.name ?? ""
        regionLabel.text  = "📍 \(p.region ?? "")"
        contentLabel.text = p.content ?? ""
        dateLabel.text    = (p.date ?? Date()).koreanFormatted

        let status = p.status ?? ""
        statusBadge.text = status
        switch status {
        case "접수":
            statusBadge.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.12)
            statusBadge.textColor       = .systemBlue
        case "진행중":
            statusBadge.backgroundColor = UIColor.systemOrange.withAlphaComponent(0.12)
            statusBadge.textColor       = .systemOrange
        case "해결":
            statusBadge.backgroundColor = UIColor.systemGreen.withAlphaComponent(0.12)
            statusBadge.textColor       = .systemGreen
        default:
            statusBadge.backgroundColor = UIColor.systemGray.withAlphaComponent(0.12)
            statusBadge.textColor       = .systemGray
        }
    }
}

// 상태 뱃지 패딩용 UILabel 서브클래스
private final class BadgeLabel: UILabel {
    private let insets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }
    override var intrinsicContentSize: CGSize {
        let s = super.intrinsicContentSize
        return CGSize(width: s.width + insets.left + insets.right,
                      height: s.height + insets.top + insets.bottom)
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
