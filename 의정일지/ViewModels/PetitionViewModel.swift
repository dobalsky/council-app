import Foundation
import CoreData
import Combine

class PetitionViewModel: NSObject, ObservableObject {

    // MARK: - Published
    @Published var petitions: [PetitionEntity] = []
    @Published var todayCount: Int = 0
    @Published var searchText: String = ""
    @Published var selectedStatus: String = "전체"

    let statusFilters = ["전체", "접수", "진행중", "해결"]

    // MARK: - Private
    private let context = PersistenceController.shared.container.viewContext
    private var frc: NSFetchedResultsController<PetitionEntity>!
    private var todayFRC: NSFetchedResultsController<PetitionEntity>!
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Init
    override init() {
        super.init()
        setupFRCs()

        // 검색어·상태 변경 시 300ms 디바운스 후 필터 적용
        Publishers.CombineLatest(
            $searchText.debounce(for: .milliseconds(300), scheduler: RunLoop.main),
            $selectedStatus
        )
        .sink { [weak self] _, _ in self?.updatePredicate() }
        .store(in: &cancellables)
    }

    // MARK: - FetchedResultsController 설정
    private func setupFRCs() {
        // 메인 목록
        let req: NSFetchRequest<PetitionEntity> = PetitionEntity.fetchRequest()
        req.sortDescriptors = [NSSortDescriptor(keyPath: \PetitionEntity.date, ascending: false)]
        frc = NSFetchedResultsController(
            fetchRequest: req,
            managedObjectContext: context,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        frc.delegate = self
        try? frc.performFetch()
        petitions = frc.fetchedObjects ?? []

        // 오늘 건수
        let todayReq: NSFetchRequest<PetitionEntity> = PetitionEntity.fetchRequest()
        let start = Calendar.current.startOfDay(for: Date())
        let end   = Calendar.current.date(byAdding: .day, value: 1, to: start)!
        todayReq.predicate = NSPredicate(format: "date >= %@ AND date < %@",
                                         start as CVarArg, end as CVarArg)
        todayReq.sortDescriptors = []
        todayFRC = NSFetchedResultsController(
            fetchRequest: todayReq,
            managedObjectContext: context,
            sectionNameKeyPath: nil,
            cacheName: nil
        )
        todayFRC.delegate = self
        try? todayFRC.performFetch()
        todayCount = todayFRC.fetchedObjects?.count ?? 0
    }

    // MARK: - 검색·필터 적용
    func updatePredicate() {
        var predicates: [NSPredicate] = []
        if !searchText.isEmpty {
            predicates.append(NSPredicate(
                format: "name CONTAINS[cd] %@ OR region CONTAINS[cd] %@ OR content CONTAINS[cd] %@",
                searchText, searchText, searchText
            ))
        }
        if selectedStatus != "전체" {
            predicates.append(NSPredicate(format: "status == %@", selectedStatus))
        }
        frc.fetchRequest.predicate = predicates.isEmpty
            ? nil
            : NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        try? frc.performFetch()
        petitions = frc.fetchedObjects ?? []
    }

    // MARK: - CSV 내보내기
    func exportCSV() -> URL? {
        let req: NSFetchRequest<PetitionEntity> = PetitionEntity.fetchRequest()
        req.sortDescriptors = [NSSortDescriptor(keyPath: \PetitionEntity.date, ascending: false)]
        let all = (try? context.fetch(req)) ?? []
        return CSVExporter.exportPetitions(all)
    }
}

// MARK: - NSFetchedResultsControllerDelegate
extension PetitionViewModel: NSFetchedResultsControllerDelegate {
    func controllerDidChangeContent(_ controller: NSFetchedResultsController<NSFetchRequestResult>) {
        DispatchQueue.main.async {
            if controller === self.frc {
                self.petitions = self.frc.fetchedObjects ?? []
            } else {
                self.todayCount = self.todayFRC.fetchedObjects?.count ?? 0
            }
        }
    }
}
