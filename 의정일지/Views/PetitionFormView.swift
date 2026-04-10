import SwiftUI
import CoreData

struct PetitionFormView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let petition: PetitionEntity?

    @State private var name: String = ""
    @State private var phone: String = ""
    @State private var region: String = ""
    @State private var content: String = ""
    @State private var date: Date = Date()
    @State private var status: String = "접수"
    @State private var processContent: String = ""

    let statusOptions = ["접수", "진행중", "해결"]

    var isEditMode: Bool { petition != nil }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    // Header
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(isEditMode ? "민원 수정" : "민원 등록")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                            Text(isEditMode ? "내용을 수정하세요" : "새로운 민원을 등록하세요")
                                .font(.system(size: 13))
                                .foregroundColor(.white.opacity(0.8))
                        }
                        Spacer()
                        Image(systemName: "person.crop.circle.fill")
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
                            FormTextField(label: "이름 *", placeholder: "민원인 이름", text: $name)
                            FormDivider()
                            FormTextField(label: "전화번호", placeholder: "010-0000-0000", text: $phone, keyboardType: .phonePad)
                            FormDivider()
                            FormTextField(label: "지역", placeholder: "동/읍/면", text: $region)
                        }

                        FormSection(title: "접수 정보") {
                            FormDatePicker(label: "접수일", date: $date)
                            FormDivider()
                            VStack(alignment: .leading, spacing: 8) {
                                Text("상태")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.secondary)
                                    .padding(.horizontal, 16)
                                    .padding(.top, 8)
                                Picker("상태", selection: $status) {
                                    ForEach(statusOptions, id: \.self) { option in
                                        Text(option).tag(option)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .padding(.horizontal, 16)
                                .padding(.bottom, 12)
                            }
                        }

                        FormSection(title: "내용") {
                            FormTextEditor(label: "민원 내용 *", placeholder: "민원 내용을 입력하세요", text: $content)
                            FormDivider()
                            FormTextEditor(label: "처리 내용", placeholder: "처리 결과를 입력하세요", text: $processContent)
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
        guard let p = petition else { return }
        name = p.name ?? ""
        phone = p.phone ?? ""
        region = p.region ?? ""
        content = p.content ?? ""
        date = p.date ?? Date()
        status = p.status ?? "접수"
        processContent = p.processContent ?? ""
    }

    private func saveForm() {
        if let p = petition {
            // Edit
            p.name = name
            p.phone = phone
            p.region = region
            p.content = content
            p.date = date
            p.status = status
            p.processContent = processContent
        } else {
            // Create
            let newPetition = PetitionEntity(context: viewContext)
            newPetition.id = UUID()
            newPetition.name = name
            newPetition.phone = phone
            newPetition.region = region
            newPetition.content = content
            newPetition.date = date
            newPetition.status = status
            newPetition.processContent = processContent
            newPetition.createdAt = Date()
        }

        do {
            try viewContext.save()
            dismiss()
        } catch {
            print("민원 저장 오류: \(error)")
        }
    }
}

// MARK: - Form Reusable Components

struct FormSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)
            VStack(spacing: 0) {
                content()
            }
            .background(Color(.systemBackground))
            .cornerRadius(12)
        }
    }
}

struct FormTextField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var keyboardType: UIKeyboardType = .default

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.primary)
                .frame(width: 90, alignment: .leading)
            TextField(placeholder, text: $text)
                .font(.system(size: 14))
                .keyboardType(keyboardType)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }
}

struct FormTextEditor: View {
    let label: String
    let placeholder: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.primary)
                .padding(.horizontal, 16)
                .padding(.top, 12)
            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(.system(size: 14))
                        .foregroundColor(.secondary.opacity(0.7))
                        .padding(.horizontal, 20)
                        .padding(.top, 4)
                }
                TextEditor(text: $text)
                    .font(.system(size: 14))
                    .frame(minHeight: 80)
                    .padding(.horizontal, 12)
                    .scrollContentBackground(.hidden)
            }
            .padding(.bottom, 8)
        }
    }
}

struct FormDatePicker: View {
    let label: String
    @Binding var date: Date

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.primary)
                .frame(width: 90, alignment: .leading)
            DatePicker("", selection: $date, displayedComponents: .date)
                .environment(\.locale, Locale(identifier: "ko_KR"))
                .labelsHidden()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

struct FormDivider: View {
    var body: some View {
        Divider()
            .padding(.leading, 16)
    }
}
