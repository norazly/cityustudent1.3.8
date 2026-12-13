import Foundation
import SwiftUI
import Observation

enum StudentSortOption: String, CaseIterable, Identifiable {
    case studentID
    case nameAscending
    case nameDescending
    case courseAscending
    case courseDescending
    case batchAscending
    case batchDescending

    var id: String { rawValue }

    var title: String {
        switch self {
        case .studentID: "Student ID No."
        case .nameAscending: "Name (A–Z)"
        case .nameDescending: "Name (Z–A)"
        case .courseAscending: "Course (A–Z)"
        case .courseDescending: "Course (Z–A)"
        case .batchAscending: "Intake (oldest first)"
        case .batchDescending: "Intake (newest first)"
        }
    }
}

@Observable
final class StudentStore {
    var students: [Student] = []
    var potentialListRevision = 0
    var searchText: String = ""
    var selectedStatuses: Set<StudentStatus> = []
    var selectedCampuses: Set<String> = []
    var selectedCourseGroups: Set<String> = []
    var selectedCourses: Set<String> = []
    var selectedBatches: Set<String> = []
    var showOnlyIncompleteDocs: Bool = false
    var showOnlyPendingPayments: Bool = false
    var studentSortOption: StudentSortOption = .nameAscending
    
    var isLoading: Bool = true
    var errorMessage: String?
    
    private let dataURL: URL

    init(dataURL: URL? = nil) {
        self.dataURL = dataURL ?? Self.savedDataURL
    }

    // MARK: - Filtered Students
    var filteredStudents: [Student] {
        var result = enrolledStudents
        
        // Search
        if !searchText.isEmpty {
            let query = searchText.lowercased()
            result = result.filter { student in
                student.fullName.lowercased().contains(query) ||
                (student.studentID?.lowercased().contains(query) ?? false) ||
                (student.myKad?.lowercased().contains(query) ?? false) ||
                (student.email?.lowercased().contains(query) ?? false) ||
                (student.contact?.lowercased().contains(query) ?? false) ||
                (student.course.map { (CourseCatalogue.displayName($0) + " " + (CourseCatalogue.match($0)?.name ?? "") + " " + $0).lowercased().contains(query) } ?? false)
            }
        }
        
        // Status filter
        if !selectedStatuses.isEmpty {
            result = result.filter { selectedStatuses.contains($0.status) }
        }
        
        // Campus filter
        if !selectedCampuses.isEmpty {
            result = result.filter { selectedCampuses.contains($0.campus ?? "") }
        }
        
        // Course groups use the catalogue mappings, including legacy aliases.
        if !selectedCourseGroups.isEmpty {
            let codes = Set(selectedCourseGroups.flatMap { CourseCatalogue.courses(in: $0).map(\.id) })
            result = result.filter { codes.contains(CourseCatalogue.displayName($0.course)) }
        }
        if !selectedCourses.isEmpty {
            let codes = Set(selectedCourses.map { CourseCatalogue.displayName($0) })
            result = result.filter { codes.contains(CourseCatalogue.displayName($0.course)) }
        }
        
        // Batch filter
        if !selectedBatches.isEmpty {
            result = result.filter { selectedBatches.contains($0.batch ?? "") }
        }
        
        // Incomplete docs
        if showOnlyIncompleteDocs {
            result = result.filter { $0.needsDocuments }
        }
        
        // Pending payments
        if showOnlyPendingPayments {
            result = result.filter { $0.hasAnyPendingPayment }
        }
        
        return sortedStudents(result, by: studentSortOption)
    }

    func sortedStudents(_ students: [Student], by option: StudentSortOption) -> [Student] {
        students.sorted { lhs, rhs in
            let comparison: ComparisonResult
            switch option {
            case .studentID:
                comparison = (lhs.studentID ?? "").localizedStandardCompare(rhs.studentID ?? "")
                if comparison == .orderedSame {
                    return lhs.fullName.localizedStandardCompare(rhs.fullName) == .orderedAscending
                }
            case .nameAscending, .nameDescending:
                comparison = lhs.fullName.localizedStandardCompare(rhs.fullName)
            case .courseAscending, .courseDescending:
                let leftCourse = lhs.course ?? ""
                let rightCourse = rhs.course ?? ""
                comparison = leftCourse.localizedStandardCompare(rightCourse)
                if comparison == .orderedSame {
                    return lhs.fullName.localizedStandardCompare(rhs.fullName) == .orderedAscending
                }
            case .batchAscending, .batchDescending:
                let left = IntakeMonth.key(lhs.batch), right = IntakeMonth.key(rhs.batch)
                if left != right {
                    return option == .batchAscending ? IntakeMonth.precedes(left, right) : IntakeMonth.precedes(right, left)
                }
                comparison = .orderedSame
                if comparison == .orderedSame {
                    return lhs.fullName.localizedStandardCompare(rhs.fullName) == .orderedAscending
                }
            }

            switch option {
            case .nameDescending, .courseDescending, .batchDescending:
                return comparison == .orderedDescending
            default:
                return comparison == .orderedAscending
            }
        }
    }
    
    // MARK: - Dashboard Stats
    var enrolledStudents: [Student] { students.filter { !$0.isPotential } }
    var potentialStudents: [Student] { students.filter { $0.isPotential }.sorted {
        let left = $0.followUpDate ?? .distantFuture
        let right = $1.followUpDate ?? .distantFuture
        return left == right ? $0.fullName.localizedStandardCompare($1.fullName) == .orderedAscending : left < right
    } }
    var totalStudents: Int { enrolledStudents.count }
    
    var activeCount: Int {
        enrolledStudents.filter { $0.status == .active }.count
    }
    
    var applicationCount: Int {
        enrolledStudents.filter { $0.status == .application }.count
    }
    
    var abrCount: Int {
        enrolledStudents.filter { $0.status == .abr }.count
    }

    var withdrawnCount: Int {
        enrolledStudents.filter { $0.status == .withdrawn }.count
    }
    
    var incompleteDocsCount: Int {
        enrolledStudents.filter { $0.needsDocuments }.count
    }
    
    var pendingPaymentCount: Int {
        enrolledStudents.filter { $0.hasAnyPendingPayment }.count
    }
    
    var totalApplicationPaid: Double {
        enrolledStudents.compactMap { $0.applicationPayment }.reduce(0, +)
    }
    
    var totalRegistrationPaid: Double {
        enrolledStudents.compactMap { $0.registrationPayment }.reduce(0, +)
    }
    
    // Available filter options
    var allCampuses: [String] {
        Array(Set(enrolledStudents.compactMap { $0.campus })).sorted()
    }
    
    var allCourses: [String] {
        Array(Set(enrolledStudents.compactMap { $0.course })).sorted()
    }
    
    var allBatches: [String] {
        Array(Set(enrolledStudents.compactMap { $0.batch })).sorted()
    }
    
    // MARK: - Load Data
    func loadStudents() {
        isLoading = true
        errorMessage = nil
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            
            do {
                let url = self.dataURL
                let data: Data
                if FileManager.default.fileExists(atPath: url.path) {
                    data = try Data(contentsOf: url)
                } else {
                    guard let bundledURL = Bundle.main.url(forResource: "students", withExtension: "json") else {
                        throw NSError(domain: "StudentStore", code: 1, userInfo: [NSLocalizedDescriptionKey: "students.json not found in bundle"])
                    }
                    data = try Data(contentsOf: bundledURL)
                    try data.write(to: url, options: .atomic)
                }

                let decoder = JSONDecoder()
                let loaded = try decoder.decode([Student].self, from: data)
                let restored = try Self.restoreLegacyFeeTotals(in: loaded, using: Bundle.main)
                if restored != loaded {
                    try JSONEncoder().encode(restored).write(to: url, options: .atomic)
                }
                
                DispatchQueue.main.async {
                    self.students = restored
                    self.isLoading = false
                }
            } catch {
                DispatchQueue.main.async {
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                }
            }
        }
    }
    
    private static func restoreLegacyFeeTotals(in students: [Student], using bundle: Bundle) throws -> [Student] {
        guard students.allSatisfy({ $0.applicationFee == nil && $0.registrationFee == nil }),
              let rosterURL = bundle.url(forResource: "students", withExtension: "json") else {
            return students
        }
        let roster = try JSONDecoder().decode([Student].self, from: Data(contentsOf: rosterURL))
        return restoringMissingFeeTotals(in: students, from: roster)
    }

    static func restoringMissingFeeTotals(in students: [Student], from roster: [Student]) -> [Student] {
        let rosterByID = Dictionary(grouping: roster, by: \.id)
        return students.map { student in
            guard let matches = rosterByID[student.id], matches.count == 1,
                  let saved = matches.first,
                  saved.fullName.trimmingCharacters(in: .whitespacesAndNewlines)
                      .caseInsensitiveCompare(student.fullName.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame else {
                return student
            }
            var updated = student
            updated.applicationFee = student.applicationFee ?? saved.applicationFee
            updated.registrationFee = student.registrationFee ?? saved.registrationFee
            return updated
        }
    }

    // MARK: - Update Student
    @discardableResult
    func updateStudent(_ student: Student) -> String? {
        guard let index = students.firstIndex(where: { $0.id == student.id }) else {
            return "Student record not found."
        }

        let previousStudent = students[index]
        students[index] = student
        do {
            try saveStudents()
            if previousStudent.isPotential && !students[index].isPotential { clearAllFilters() }
            if !previousStudent.isPotential && students[index].isPotential { potentialListRevision += 1 }
            errorMessage = nil
            return nil
        } catch {
            students[index] = previousStudent
            errorMessage = "Could not save student changes: \(error.localizedDescription)"
            return errorMessage
        }
    }

    var nextStudentID: Int {
        let existingIDs = Set(students.map(\.id))
        var candidate = 1
        while existingIDs.contains(candidate) {
            candidate = candidate == Int.max ? 1 : candidate + 1
        }
        return candidate
    }

    func addStudent(_ student: Student) -> String? {
        guard !students.contains(where: { $0.id == student.id }) else {
            return "A student with this record ID already exists."
        }

        students.append(student)
        do {
            try saveStudents()
            if student.isPotential { potentialListRevision += 1 }
            errorMessage = nil
            return nil
        } catch {
            students.removeAll { $0.id == student.id }
            errorMessage = "Could not add student: \(error.localizedDescription)"
            return errorMessage
        }
    }

    @discardableResult
    func deleteStudent(withID id: Int) -> Bool {
        guard let index = students.firstIndex(where: { $0.id == id }) else { return false }
        let removedStudent = students.remove(at: index)
        do {
            try saveStudents()
            errorMessage = nil
            return true
        } catch {
            students.insert(removedStudent, at: min(index, students.count))
            errorMessage = "Could not delete student: \(error.localizedDescription)"
            return false
        }
    }

    func importExcelRoster(_ data: Data, potentialOnly: Bool = false) throws -> ExcelRoster.ImportPlan {
        let plan = try ExcelRoster.planImport(data, existing: students, potentialOnly: potentialOnly)
        if plan.added + plan.updated > 0 {
            try replaceAllStudents(with: plan.students)
            clearAllFilters()
            potentialListRevision += 1
        }
        return plan
    }

    func importStudents(from data: Data) throws {
        let imported = try Self.decodeStudents(from: data)
        try replaceAllStudents(with: imported)
    }

    static func decodeStudents(from data: Data) throws -> [Student] {
        let imported = try JSONDecoder().decode([Student].self, from: data)
        guard !imported.isEmpty else {
            throw NSError(domain: "StudentStore", code: 2, userInfo: [NSLocalizedDescriptionKey: "The selected JSON file contains no students."])
        }
        guard Set(imported.map(\.id)).count == imported.count else {
            throw NSError(domain: "StudentStore", code: 3, userInfo: [NSLocalizedDescriptionKey: "Each student must have a unique id."])
        }
        return imported
    }

    func replaceAllStudents(with imported: [Student]) throws {
        let previous = students
        students = imported
        do { try saveStudents() }
        catch { students = previous; throw error }
    }

    // Potential-only imports merge by record ID and name. Collisions with other
    // records receive a fresh ID; enrolled records are never overwritten.
    func importPotentialStudents(_ imported: [Student]) throws {
        let merged = try Self.mergingPotential(imported, into: students)
        let previous = students
        students = merged
        do { try saveStudents() }
        catch { students = previous; throw error }
    }

    static func decodePotential(_ data: Data) throws -> [Student] {
        let imported = try JSONDecoder().decode([Student].self, from: data)
        _ = try mergingPotential(imported, into: [])
        return imported
    }

    static func mergingPotential(_ imported: [Student], into existing: [Student]) throws -> [Student] {
        guard !imported.isEmpty, imported.allSatisfy({ $0.isPotential && !$0.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }),
              Set(imported.map(\.id)).count == imported.count else {
            throw NSError(domain: "PotentialImport", code: 1, userInfo: [NSLocalizedDescriptionKey: "Choose a Potential Students JSON export with unique IDs and non-empty names. Enrolled-student or full-backup files are not accepted here."])
        }
        var result = existing
        for student in imported {
            if let index = result.firstIndex(where: { $0.id == student.id && $0.isPotential && $0.fullName == student.fullName }) {
                result[index] = student
            } else if result.contains(where: { $0.id == student.id }) {
                var fields = try JSONSerialization.jsonObject(with: JSONEncoder().encode(student)) as! [String: Any]
                let used = Set(result.map(\.id))
                var fresh = 1
                while used.contains(fresh) { fresh += 1 }
                fields["id"] = fresh
                result.append(try JSONDecoder().decode(Student.self, from: JSONSerialization.data(withJSONObject: fields)))
            } else { result.append(student) }
        }
        return result
    }

    func exportStudents() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(students)
    }

    private func saveStudents() throws {
        try exportStudents().write(to: dataURL, options: .atomic)
    }

    private static var savedDataURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("students.json")
    }
    
    // MARK: - Clear Filters
    func clearAllFilters() {
        searchText = ""
        selectedStatuses.removeAll()
        selectedCampuses.removeAll()
        selectedCourseGroups.removeAll()
        selectedCourses.removeAll()
        selectedBatches.removeAll()
        showOnlyIncompleteDocs = false
        showOnlyPendingPayments = false
    }
    
    var hasActiveFilters: Bool {
        !searchText.isEmpty ||
        !selectedStatuses.isEmpty ||
        !selectedCampuses.isEmpty ||
        !selectedCourseGroups.isEmpty ||
        !selectedCourses.isEmpty ||
        !selectedBatches.isEmpty ||
        showOnlyIncompleteDocs ||
        showOnlyPendingPayments
    }
}
