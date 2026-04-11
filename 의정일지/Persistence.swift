import CoreData

struct PersistenceController {
    static let shared = PersistenceController()

    static var preview: PersistenceController = {
        let result = PersistenceController(inMemory: true)
        let viewContext = result.container.viewContext

        // Sample petition
        let petition = PetitionEntity(context: viewContext)
        petition.id = UUID()
        petition.name = "김철수"
        petition.phone = "010-1234-5678"
        petition.region = "영등동"
        petition.content = "도로 포장 보수 요청합니다."
        petition.date = Date()
        petition.status = "접수"
        petition.processContent = ""
        petition.createdAt = Date()

        // Sample business card
        let card = BusinessCardEntity(context: viewContext)
        card.id = UUID()
        card.name = "박영수"
        card.title_ = "대표이사"
        card.organization = "익산시 상공회의소"
        card.phone = "010-9876-5432"
        card.date = Date()
        card.meetingContext = "신년 인사회"
        card.memo = "추후 면담 요청"
        card.createdAt = Date()

        // Sample call record
        let call = CallRecordEntity(context: viewContext)
        call.id = UUID()
        call.name = "이미영"
        call.phone = "010-5555-6666"
        call.date = Date()
        call.content = "공원 조성 관련 문의"
        call.favorability = "우호"
        call.memo = "다음 주 재통화 예정"
        call.createdAt = Date()

        do {
            try viewContext.save()
        } catch {
            let nsError = error as NSError
            fatalError("미리보기 저장 오류: \(nsError), \(nsError.userInfo)")
        }
        return result
    }()

    let container: NSPersistentContainer

    init(inMemory: Bool = false) {
        container = NSPersistentContainer(name: "CouncilApp", managedObjectModel: PersistenceController.makeModel())
        if inMemory {
            container.persistentStoreDescriptions.first!.url = URL(fileURLWithPath: "/dev/null")
        }
        container.loadPersistentStores(completionHandler: { _, error in
            if let error = error as NSError? {
                fatalError("CoreData 로드 오류: \(error), \(error.userInfo)")
            }
        })
        container.viewContext.automaticallyMergesChangesFromParent = true
    }

    // MARK: - Programmatic CoreData Model

    static func makeModel() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()

        // MARK: PetitionEntity
        let petitionEntity = NSEntityDescription()
        petitionEntity.name = "PetitionEntity"
        petitionEntity.managedObjectClassName = "PetitionEntity"

        let p_id = makeAttribute("id", type: .UUIDAttributeType, optional: false)
        let p_name = makeAttribute("name", type: .stringAttributeType, optional: false, defaultValue: "")
        let p_phone = makeAttribute("phone", type: .stringAttributeType, optional: false, defaultValue: "")
        let p_region = makeAttribute("region", type: .stringAttributeType, optional: false, defaultValue: "")
        let p_content = makeAttribute("content", type: .stringAttributeType, optional: false, defaultValue: "")
        let p_date = makeAttribute("date", type: .dateAttributeType, optional: false)
        let p_status = makeAttribute("status", type: .stringAttributeType, optional: false, defaultValue: "접수")
        let p_processContent = makeAttribute("processContent", type: .stringAttributeType, optional: false, defaultValue: "")
        let p_createdAt = makeAttribute("createdAt", type: .dateAttributeType, optional: false)

        petitionEntity.properties = [p_id, p_name, p_phone, p_region, p_content, p_date, p_status, p_processContent, p_createdAt]

        // MARK: BusinessCardEntity
        let businessCardEntity = NSEntityDescription()
        businessCardEntity.name = "BusinessCardEntity"
        businessCardEntity.managedObjectClassName = "BusinessCardEntity"

        let b_id = makeAttribute("id", type: .UUIDAttributeType, optional: false)
        let b_name = makeAttribute("name", type: .stringAttributeType, optional: false, defaultValue: "")
        let b_title = makeAttribute("title_", type: .stringAttributeType, optional: false, defaultValue: "")
        let b_organization = makeAttribute("organization", type: .stringAttributeType, optional: false, defaultValue: "")
        let b_phone = makeAttribute("phone", type: .stringAttributeType, optional: false, defaultValue: "")
        let b_date = makeAttribute("date", type: .dateAttributeType, optional: false)
        let b_meetingContext = makeAttribute("meetingContext", type: .stringAttributeType, optional: false, defaultValue: "")
        let b_memo = makeAttribute("memo", type: .stringAttributeType, optional: false, defaultValue: "")
        let b_createdAt = makeAttribute("createdAt", type: .dateAttributeType, optional: false)

        businessCardEntity.properties = [b_id, b_name, b_title, b_organization, b_phone, b_date, b_meetingContext, b_memo, b_createdAt]

        // MARK: CallRecordEntity
        let callRecordEntity = NSEntityDescription()
        callRecordEntity.name = "CallRecordEntity"
        callRecordEntity.managedObjectClassName = "CallRecordEntity"

        let c_id = makeAttribute("id", type: .UUIDAttributeType, optional: false)
        let c_name = makeAttribute("name", type: .stringAttributeType, optional: false, defaultValue: "")
        let c_phone = makeAttribute("phone", type: .stringAttributeType, optional: false, defaultValue: "")
        let c_date = makeAttribute("date", type: .dateAttributeType, optional: false)
        let c_content = makeAttribute("content", type: .stringAttributeType, optional: false, defaultValue: "")
        let c_favorability = makeAttribute("favorability", type: .stringAttributeType, optional: false, defaultValue: "무반응")
        let c_memo = makeAttribute("memo", type: .stringAttributeType, optional: false, defaultValue: "")
        let c_createdAt = makeAttribute("createdAt", type: .dateAttributeType, optional: false)

        callRecordEntity.properties = [c_id, c_name, c_phone, c_date, c_content, c_favorability, c_memo, c_createdAt]

        // MARK: ScheduleEntity
        let scheduleEntity = NSEntityDescription()
        scheduleEntity.name = "ScheduleEntity"
        scheduleEntity.managedObjectClassName = "ScheduleEntity"

        let s_id = makeAttribute("id", type: .UUIDAttributeType, optional: false)
        let s_title = makeAttribute("title", type: .stringAttributeType, optional: false, defaultValue: "")
        let s_scheduleDate = makeAttribute("scheduleDate", type: .dateAttributeType, optional: false)
        let s_endDate = makeAttribute("endDate", type: .dateAttributeType, optional: false)
        let s_location = makeAttribute("location", type: .stringAttributeType, optional: false, defaultValue: "")
        let s_notes = makeAttribute("notes", type: .stringAttributeType, optional: false, defaultValue: "")
        let s_category = makeAttribute("category", type: .stringAttributeType, optional: false, defaultValue: "개인")
        let s_relatedName = makeAttribute("relatedName", type: .stringAttributeType, optional: false, defaultValue: "")
        let s_createdAt = makeAttribute("createdAt", type: .dateAttributeType, optional: false)

        scheduleEntity.properties = [s_id, s_title, s_scheduleDate, s_endDate, s_location, s_notes, s_category, s_relatedName, s_createdAt]

        model.entities = [petitionEntity, businessCardEntity, callRecordEntity, scheduleEntity]
        return model
    }

    private static func makeAttribute(
        _ name: String,
        type: NSAttributeType,
        optional: Bool = true,
        defaultValue: Any? = nil
    ) -> NSAttributeDescription {
        let attr = NSAttributeDescription()
        attr.name = name
        attr.attributeType = type
        attr.isOptional = optional
        if let val = defaultValue {
            attr.defaultValue = val
        }
        return attr
    }
}
