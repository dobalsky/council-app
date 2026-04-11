import SwiftUI
import CoreData

struct CallRecordFormView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let record: CallRecordEntity?
    let prefilledName: String
    let prefilledPhone: String

    init(record: CallRecordEntity?, prefilledName: String = "", prefilledPhone: String = "") {
        self.record = record
        self.prefilledName = prefilledName
        self.prefilledPhone = prefilledPhone
    }

    @State private var name: String = ""
    @State private var phone: String = ""
    @State private var date: Date = Date()
    @State private var content: String = ""
    @State private var favorability: String = "무반응"
    @State private var memo: String = ""

    let favorabilityOptions = ["우호", "무반응", "불만"]

    var isEditMode: Bool { record != nil }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    // Header
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(isEditMode ? "전화기록 수정" : "전화기록 등록")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                            Text(isEditMode ? "기록을 수정하세요" : "새 전화 기록을 등록하세요")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.8))
                        }
                        Spacer()
                        Image(systemName: "phone.fill")
                            .font(.system(size: 40))
                            .foregroundColor(.white.opacity(0.6))
                    }
                    .padding(20)
                    .background(Color.navy)
                    .cornerRadius(16)
                    .padding(.horizontal, 16)
                    .padding(.top, 16)

                    // Form Fields
                    VStack(spacing: 0) {
                        FormSection(title: "기본 정보") {
                            FormTextField(label: "이름 *", placeholder: "통화 상대 이름", text: $name)
                            FormDivider()
                            FormTextField(label: "전화번호", placeholder: "010-0000-0000", text: $phone, keyboardType: .phonePad)
                            FormDivider()
                            FormDatePicker(label: "통화일시", date: $date)
                        }

                        FormSection(title: "우호도") {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("우호도 선택")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.secondary)
                                    .padding(.horizontal, 16)
                                    .padding(.top, 8)

                                HStack(spacing: 10) {
                                    ForEach(favorabilityOptions, id: \.self) { option in
                                        Button(action: { favorability = option }) {
                                            VStack(spacing: 6) {
                                                ZStack {
                                                    Circle()
                                                        .fill(favorabilityColor(option).opacity(favorability == option ? 1.0 : 0.12))
                                                        .frame(width: 44, height: 44)
                                                    Image(systemName: favorabilityIcon(option))
                                                        .font(.system(size: 20))
                                                        .foregroundColor(favorability == option ? .white : favorabilityColor(option))
                                                }
                                                Text(option)
                                                    .font(.system(size: 12, weight: favorability == option ? .bold : .regular))
                                                    .foregroundColor(favorability == option ? favorabilityColor(option) : .secondary)
                                            }
                                            .frame(maxWidth: .infinity)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.bottom, 14)
                            }
                        }

                        FormSection(title: "내용") {
                            FormTextEditor(label: "통화 내용", placeholder: "통화 내용을 기록하세요", text: $content)
                            FormDivider()
                            FormTextEditor(label: "메모", placeholder: "추가 메모를 입력하세요", text: $memo)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 30)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") { dismiss() }
                        .foregroundColor(.secondary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isEditMode ? "저장" : "등록") {
                        saveForm()
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(name.trimmingCharacters(in: .whitespaces).isEmpty ? .gray : .navy)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                loadData()
            }
        }
    }

    private func favorabilityIcon(_ value: String) -> String {
        switch value {
        case "우호": return "hand.thumbsup.fill"
        case "무반응": return "minus.circle.fill"
        case "불만": return "hand.thumbsdown.fill"
        default: return "questionmark.circle.fill"
        }
    }

    private func loadData() {
        if let r = record {
            // Edit mode: load from existing record
            name = r.name ?? ""
            phone = r.phone ?? ""
            date = r.date ?? Date()
            content = r.content ?? ""
            favorability = r.favorability ?? "무반응"
            memo = r.memo ?? ""
        } else {
            // New record: use prefilled values if provided
            if !prefilledName.isEmpty { name = prefilledName }
            if !prefilledPhone.isEmpty { phone = prefilledPhone }
        }
    }

    private func saveForm() {
        if let r = record {
            // Edit
            r.name = name
            r.phone = phone
            r.date = date
            r.content = content
            r.favorability = favorability
            r.memo = memo
        } else {
            // Create
            let newRecord = CallRecordEntity(context: viewContext)
            newRecord.id = UUID()
            newRecord.name = name
            newRecord.phone = phone
            newRecord.date = date
            newRecord.content = content
            newRecord.favorability = favorability
            newRecord.memo = memo
            newRecord.createdAt = Date()
        }

        do {
            try viewContext.save()
            dismiss()
        } catch {
            print("전화기록 저장 오류: \(error)")
        }
    }
}
