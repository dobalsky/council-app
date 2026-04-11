import SwiftUI
import CoreData

// MARK: - Main Schedule List View
struct ScheduleListView: View {
    @Environment(\.managedObjectContext) private var viewContext

    @FetchRequest(
        sortDescriptors: [NSSortDescriptor(keyPath: \ScheduleEntity.scheduleDate, ascending: true)],
        animation: .default
    )
    private var schedules: FetchedResults<ScheduleEntity>

    @State private var selectedDate: Date? = nil
    @State private var currentMonth: Date = Date()
    @State private var showingAddForm = false
    @State private var selectedSchedule: ScheduleEntity?

    var todayScheduleCount: Int {
        schedules.filter { Calendar.current.isDateInToday($0.scheduleDate ?? Date()) }.count
    }

    var filteredSchedules: [ScheduleEntity] {
        if let date = selectedDate {
            return schedules.filter {
                Calendar.current.isDate($0.scheduleDate ?? Date(), inSameDayAs: date)
            }
        }
        return Array(schedules)
    }

    var body: some View {
        NavigationView {
            ZStack(alignment: .bottomTrailing) {
                Color(.systemGroupedBackground).ignoresSafeArea()

                // 헤더 + 캘린더 + 목록 전체를 하나의 ScrollView로 통합
                ScrollView {
                    LazyVStack(spacing: 0) {
                        // 헤더 (스크롤과 함께 올라감)
                        HStack {
                            Text("일정관리")
                                .font(.system(size: 32, weight: .bold))
                                .foregroundColor(.white)
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("오늘 일정")
                                    .font(.system(size: 12))
                                    .foregroundColor(.white.opacity(0.8))
                                Text("\(todayScheduleCount)건")
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundColor(.white)
                            }
                            .padding(10)
                            .background(Color.white.opacity(0.15))
                            .cornerRadius(10)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 12)
                        .frame(maxWidth: .infinity)
                        .background(Color.navy)

                        // 캘린더
                        MonthCalendarView(
                            currentMonth: $currentMonth,
                            selectedDate: $selectedDate,
                            scheduleDates: schedules.compactMap { $0.scheduleDate }
                        )
                        .background(Color(.systemBackground))

                        // 날짜 필터 표시
                        if let date = selectedDate {
                            HStack {
                                Image(systemName: "calendar")
                                    .font(.system(size: 12))
                                    .foregroundColor(.navy)
                                Text(date.scheduleDisplayDate)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.navy)
                                Spacer()
                                Button(action: { selectedDate = nil }) {
                                    Text("전체보기")
                                        .font(.system(size: 12))
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Color.navy.opacity(0.05))
                        }

                        // 일정 목록
                        if filteredSchedules.isEmpty {
                            VStack(spacing: 16) {
                                Image(systemName: "calendar.badge.exclamationmark")
                                    .font(.system(size: 48))
                                    .foregroundColor(.gray.opacity(0.5))
                                Text("일정이 없습니다")
                                    .font(.system(size: 16))
                                    .foregroundColor(.gray)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 60)
                        } else {
                            LazyVStack(spacing: 12) {
                                ForEach(filteredSchedules, id: \.id) { schedule in
                                    ScheduleCard(schedule: schedule)
                                        .onTapGesture { selectedSchedule = schedule }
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
            .sheet(isPresented: $showingAddForm) {
                ScheduleFormView(schedule: nil)
            }
            .sheet(item: $selectedSchedule) { schedule in
                ScheduleDetailView(schedule: schedule)
            }
        }
    }
}

// MARK: - Month Calendar View
struct MonthCalendarView: View {
    @Binding var currentMonth: Date
    @Binding var selectedDate: Date?
    let scheduleDates: [Date]

    private let calendar = Calendar.current
    private let weekdaySymbols = ["일", "월", "화", "수", "목", "금", "토"]
    private let columns = Array(repeating: GridItem(.flexible()), count: 7)

    var monthDays: [Date?] {
        let components = calendar.dateComponents([.year, .month], from: currentMonth)
        guard let firstOfMonth = calendar.date(from: components) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: firstOfMonth) - 1
        let range = calendar.range(of: .day, in: .month, for: firstOfMonth)!
        let totalDays = range.count

        var days: [Date?] = Array(repeating: nil, count: firstWeekday)
        for day in 1...totalDays {
            var comps = components
            comps.day = day
            days.append(calendar.date(from: comps))
        }
        return days
    }

    var datesWithEvents: Set<String> {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return Set(scheduleDates.map { formatter.string(from: $0) })
    }

    var body: some View {
        VStack(spacing: 8) {
            // Month Navigation
            HStack {
                Button(action: { changeMonth(by: -1) }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.navy)
                }
                Spacer()
                Text(currentMonth.monthYearDisplay)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.primary)
                Spacer()
                Button(action: { changeMonth(by: 1) }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.navy)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)

            // Weekday Header
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(symbol == "일" ? .red : symbol == "토" ? .blue : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
            }
            .padding(.horizontal, 8)

            Divider().padding(.horizontal, 8)

            // Day Grid
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(monthDays.enumerated()), id: \.offset) { index, date in
                    if let date = date {
                        DayCell(
                            date: date,
                            isToday: calendar.isDateInToday(date),
                            isSelected: selectedDate.map { calendar.isDate($0, inSameDayAs: date) } ?? false,
                            hasEvents: hasDayEvents(date),
                            weekdayIndex: (index) % 7
                        )
                        .onTapGesture {
                            if let sel = selectedDate, calendar.isDate(sel, inSameDayAs: date) {
                                selectedDate = nil
                            } else {
                                selectedDate = date
                            }
                        }
                    } else {
                        Color.clear
                            .frame(height: 40)
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 12)
        }
    }

    func hasDayEvents(_ date: Date) -> Bool {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return datesWithEvents.contains(formatter.string(from: date))
    }

    func changeMonth(by value: Int) {
        if let newDate = Calendar.current.date(byAdding: .month, value: value, to: currentMonth) {
            currentMonth = newDate
        }
    }
}

// MARK: - Day Cell
struct DayCell: View {
    let date: Date
    let isToday: Bool
    let isSelected: Bool
    let hasEvents: Bool
    let weekdayIndex: Int

    var textColor: Color {
        if isSelected { return .white }
        if isToday { return .white }
        if weekdayIndex == 0 { return .red }
        if weekdayIndex == 6 { return .blue }
        return .primary
    }

    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                if isToday && !isSelected {
                    Circle()
                        .fill(Color.navy)
                        .frame(width: 32, height: 32)
                } else if isSelected {
                    Circle()
                        .fill(Color.navy.opacity(0.7))
                        .frame(width: 32, height: 32)
                }
                Text("\(Calendar.current.component(.day, from: date))")
                    .font(.system(size: 14, weight: isToday ? .bold : .regular))
                    .foregroundColor(textColor)
            }
            .frame(width: 32, height: 32)

            if hasEvents {
                Circle()
                    .fill(isToday || isSelected ? Color.white : Color.orange)
                    .frame(width: 5, height: 5)
            } else {
                Color.clear.frame(width: 5, height: 5)
            }
        }
        .frame(height: 44)
    }
}

// MARK: - Schedule Card
struct ScheduleCard: View {
    let schedule: ScheduleEntity

    var categoryColor: Color {
        scheduleCategoryColor(schedule.category ?? "기타")
    }

    var body: some View {
        HStack(spacing: 0) {
            // Left indicator bar
            Rectangle()
                .fill(categoryColor)
                .frame(width: 4)
                .cornerRadius(2)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(schedule.title ?? "")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.primary)
                    Spacer()
                    Text(schedule.category ?? "기타")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(categoryColor.opacity(0.15))
                        .foregroundColor(categoryColor)
                        .cornerRadius(10)
                }

                if let relatedName = schedule.relatedName, !relatedName.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "person.fill")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Text("관련: \(relatedName)")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                    }
                }

                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.system(size: 11))
                        .foregroundColor(.navy)
                    Text((schedule.scheduleDate ?? Date()).scheduleDateTime)
                        .font(.system(size: 13))
                        .foregroundColor(.navy)
                }

                if let location = schedule.location, !location.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "mappin.circle")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Text(location)
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
        }
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.08), radius: 4, x: 0, y: 2)
    }
}

// MARK: - Schedule Detail View
struct ScheduleDetailView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let schedule: ScheduleEntity

    @State private var showingEditForm = false
    @State private var showingDeleteAlert = false

    var categoryColor: Color {
        scheduleCategoryColor(schedule.category ?? "기타")
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 0) {
                    // Navy Banner
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.2))
                                .frame(width: 64, height: 64)
                            Image(systemName: "calendar")
                                .font(.system(size: 28))
                                .foregroundColor(.white)
                        }
                        Text(schedule.title ?? "")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)

                        Text(schedule.category ?? "기타")
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(categoryColor)
                            .foregroundColor(.white)
                            .cornerRadius(20)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
                    .background(Color.navy)

                    // Fields
                    VStack(spacing: 0) {
                        DetailRow(label: "날짜", value: (schedule.scheduleDate ?? Date()).scheduleDateTime)
                        if let endDate = schedule.endDate {
                            DetailRow(label: "종료", value: endDate.scheduleDateTime)
                        }
                        if let location = schedule.location, !location.isEmpty {
                            DetailRow(label: "장소", value: location)
                        }
                        if let relatedName = schedule.relatedName, !relatedName.isEmpty {
                            DetailRow(label: "관련인물", value: relatedName)
                        }
                        if let notes = schedule.notes, !notes.isEmpty {
                            DetailRow(label: "메모", value: notes, isMultiline: true)
                        }
                        DetailRow(label: "등록일", value: (schedule.createdAt ?? Date()).koreanFormatted)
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
            .navigationTitle("일정 상세")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("닫기") { dismiss() }
                        .foregroundColor(.navy)
                }
            }
            .sheet(isPresented: $showingEditForm) {
                ScheduleFormView(schedule: schedule)
            }
            .alert("일정 삭제", isPresented: $showingDeleteAlert) {
                Button("삭제", role: .destructive) {
                    deleteSchedule()
                }
                Button("취소", role: .cancel) {}
            } message: {
                Text("'\(schedule.title ?? "")'을(를) 삭제하시겠습니까?")
            }
        }
    }

    private func deleteSchedule() {
        viewContext.delete(schedule)
        do {
            try viewContext.save()
            dismiss()
        } catch {
            print("일정 삭제 오류: \(error)")
        }
    }
}

// MARK: - Schedule Form View
struct ScheduleFormView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss

    let schedule: ScheduleEntity?

    @State private var title: String = ""
    @State private var category: String = "개인"
    @State private var scheduleDate: Date = Date()
    @State private var hasEndDate: Bool = false
    @State private var endDate: Date = Date()
    @State private var location: String = ""
    @State private var relatedName: String = ""
    @State private var notes: String = ""

    let categories = ["개인", "민원관련", "명함관련", "기타"]

    var isEditing: Bool { schedule != nil }

    var body: some View {
        NavigationView {
            Form {
                // Title Section
                Section(header: Text("제목").foregroundColor(.navy)) {
                    TextField("일정 제목 (필수)", text: $title)
                }

                // Category Section
                Section(header: Text("카테고리").foregroundColor(.navy)) {
                    Picker("카테고리", selection: $category) {
                        ForEach(categories, id: \.self) { cat in
                            Text(cat).tag(cat)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.vertical, 4)
                }

                // Date Section
                Section(header: Text("날짜 및 시간").foregroundColor(.navy)) {
                    DatePicker("시작", selection: $scheduleDate, displayedComponents: [.date, .hourAndMinute])
                        .environment(\.locale, Locale(identifier: "ko_KR"))

                    Toggle("종료 시간 설정", isOn: $hasEndDate)
                        .tint(.navy)

                    if hasEndDate {
                        DatePicker("종료", selection: $endDate, in: scheduleDate..., displayedComponents: [.date, .hourAndMinute])
                            .environment(\.locale, Locale(identifier: "ko_KR"))
                    }
                }

                // Location Section
                Section(header: Text("장소").foregroundColor(.navy)) {
                    TextField("장소 입력", text: $location)
                }

                // Related Person Section
                Section(header: Text("관련 인물").foregroundColor(.navy)) {
                    TextField("관련 인물 이름", text: $relatedName)
                }

                // Notes Section
                Section(header: Text("메모").foregroundColor(.navy)) {
                    TextField("메모", text: $notes, axis: .vertical)
                        .lineLimit(4, reservesSpace: true)
                }
            }
            .navigationTitle(isEditing ? "일정 수정" : "새 일정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("취소") { dismiss() }
                        .foregroundColor(.navy)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("저장") { saveSchedule() }
                        .foregroundColor(.navy)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let s = schedule {
                    title = s.title ?? ""
                    category = s.category ?? "개인"
                    scheduleDate = s.scheduleDate ?? Date()
                    let end = s.endDate ?? s.scheduleDate ?? Date()
                    if let sd = s.scheduleDate, !Calendar.current.isDate(end, inSameDayAs: sd) || end != sd {
                        hasEndDate = true
                        endDate = end
                    }
                    location = s.location ?? ""
                    relatedName = s.relatedName ?? ""
                    notes = s.notes ?? ""
                }
            }
        }
    }

    private func saveSchedule() {
        let entity = schedule ?? ScheduleEntity(context: viewContext)
        entity.id = schedule?.id ?? UUID()
        entity.title = title
        entity.category = category
        entity.scheduleDate = scheduleDate
        entity.endDate = hasEndDate ? endDate : scheduleDate
        entity.location = location
        entity.relatedName = relatedName
        entity.notes = notes
        entity.createdAt = schedule?.createdAt ?? Date()

        do {
            try viewContext.save()
            dismiss()
        } catch {
            print("일정 저장 오류: \(error)")
        }
    }
}

// MARK: - Category Color Helper
func scheduleCategoryColor(_ category: String) -> Color {
    switch category {
    case "개인": return .blue
    case "민원관련": return .orange
    case "명함관련": return .green
    default: return .gray
    }
}

// MARK: - Date Extensions for Schedule
extension Date {
    var scheduleDateTime: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "MM월 dd일 HH:mm"
        return formatter.string(from: self)
    }

    var monthYearDisplay: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy년 MM월"
        return formatter.string(from: self)
    }

    var scheduleDisplayDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "MM월 dd일 (E)"
        return formatter.string(from: self)
    }
}
