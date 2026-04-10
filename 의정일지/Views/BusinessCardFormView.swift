import SwiftUI
import CoreData

struct BusinessCardFormView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let card: BusinessCardEntity?

    @State private var name: String = ""
    @State private var title_: String = ""
    @State private var organization: String = ""
    @State private var phone: String = ""
    @State private var date: Date = Date()
    @State private var meetingContext: String = ""
    @State private var memo: String = ""

    var isEditMode: Bool { card != nil }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    // Header
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(isEditMode ? "명함 수정" : "명함 등록")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                            Text(isEditMode ? "명함 정보를 수정하세요" : "새 명함을 등록하세요")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.8))
                        }
                        Spacer()
                        Image(systemName: "creditcard.fill")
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
                            FormTextField(label: "이름 *", placeholder: "성명", text: $name)
                            FormDivider()
                            FormTextField(label: "직함", placeholder: "대표이사, 과장 등", text: $title_)
                            FormDivider()
                            FormTextField(label: "소속기관", placeholder: "회사/기관명", text: $organization)
                            FormDivider()
                            FormTextField(label: "전화번호", placeholder: "010-0000-0000", text: $phone, keyboardType: .phonePad)
                        }

                        FormSection(title: "만남 정보") {
                            FormDatePicker(label: "만남일자", date: $date)
                            FormDivider()
                            FormTextEditor(label: "만남상황", placeholder: "어떤 자리에서 만났는지 기록하세요", text: $meetingContext)
                        }

                        FormSection(title: "메모") {
                            FormTextEditor(label: "메모", placeholder: "추가 메모 사항을 입력하세요", text: $memo)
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

    private func loadData() {
        guard let c = card else { return }
        name = c.name ?? ""
        title_ = c.title_ ?? ""
        organization = c.organization ?? ""
        phone = c.phone ?? ""
        date = c.date ?? Date()
        meetingContext = c.meetingContext ?? ""
        memo = c.memo ?? ""
    }

    private func saveForm() {
        if let c = card {
            // Edit
            c.name = name
            c.title_ = title_
            c.organization = organization
            c.phone = phone
            c.date = date
            c.meetingContext = meetingContext
            c.memo = memo
        } else {
            // Create
            let newCard = BusinessCardEntity(context: viewContext)
            newCard.id = UUID()
            newCard.name = name
            newCard.title_ = title_
            newCard.organization = organization
            newCard.phone = phone
            newCard.date = date
            newCard.meetingContext = meetingContext
            newCard.memo = memo
            newCard.createdAt = Date()
        }

        do {
            try viewContext.save()
            dismiss()
        } catch {
            print("명함 저장 오류: \(error)")
        }
    }
}
