import Foundation
import SwiftUI

// MARK: - Student Status
enum StudentStatus: String, Codable, CaseIterable, Identifiable {
    case active = "ACTIVE"
    case application = "APPLICATION"
    case abr = "ANE"
    case withdrawn = "WITHDRAW"
    
    static func fromStoredValue(_ value: String) -> Self? {
        let status = value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        switch status {
        case "ABR": return .abr
        case "WITHDRAWN": return .withdrawn
        default: return Self(rawValue: status)
        }
    }

    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .active: return "Active"
        case .application: return "Application"
        case .abr: return "ANE"
        case .withdrawn: return "Withdraw"
        }
    }
    
    var color: Color {
        switch self {
        case .active: return .green
        case .application: return .orange
        case .abr: return .red
        case .withdrawn: return .gray
        }
    }
    
    var icon: String {
        switch self {
        case .active: return "checkmark.circle.fill"
        case .application: return "hourglass"
        case .abr: return "exclamationmark.triangle.fill"
        case .withdrawn: return "person.crop.circle.badge.xmark"
        }
    }
}

// MARK: - Documents Status
struct DocumentsStatus: Codable, Equatable {
    var applicationForm: Bool = false
    var myKad: Bool = false
    var academicResult: Bool = false
    var addendum: Bool = false
    var photo: Bool = false
    var offerLetter: Bool = false
    
    var completedCount: Int {
        [applicationForm, myKad, academicResult, addendum, photo, offerLetter]
            .filter { $0 }.count
    }
    
    var totalCount: Int { 6 }
    
    var isComplete: Bool { completedCount == totalCount }
    
    var progress: Double {
        Double(completedCount) / Double(totalCount)
    }
    
    // For ForEach / checklist
    var items: [(key: String, label: String, value: Bool)] {
        [
            ("applicationForm", "Application Form", applicationForm),
            ("myKad", "MyKad", myKad),
            ("academicResult", "Academic Result", academicResult),
            ("addendum", "Addendum", addendum),
            ("photo", "Photo", photo),
            ("offerLetter", "Offer Letter", offerLetter)
        ]
    }
    
    mutating func toggle(_ key: String) {
        switch key {
        case "applicationForm": applicationForm.toggle()
        case "myKad": myKad.toggle()
        case "academicResult": academicResult.toggle()
        case "addendum": addendum.toggle()
        case "photo": photo.toggle()
        case "offerLetter": offerLetter.toggle()
        default: break
        }
    }
}

enum StudentFunding: String, Codable, CaseIterable, Identifiable {
    case unspecified = "Not specified"
    case ptptn100 = "PTPTN 100%"
    case ptptn70 = "PTPTN 70%"
    case ptptn50 = "PTPTN 50%"
    case selfFunding = "Self-funding"
    var id: String { rawValue }
}

// MARK: - Student Model
struct Student: Identifiable, Codable, Equatable {
    let id: Int
    var fullName: String
    var studentID: String?
    var myKad: String?
    var email: String?
    var contact: String?
    var course: String?
    var campus: String?
    var status: StudentStatus
    var applicationFee: Double? = nil
    var registrationFee: Double? = nil
    var applicationPayment: Double?
    var registrationPayment: Double?
    var documents: DocumentsStatus
    var notes: String?
    var batch: String?
    var profilePhoto: Data? = nil
    var funding: StudentFunding = .unspecified
    var exGratiaClaimed: Bool = false
    var isPotential: Bool = false
    var potentialStage: String? = nil
    var followUpDate: Date? = nil
    
    var applicationFeeCompleted: Bool = false
    var registrationFeeCompleted: Bool = false
    var area: String? = nil
    var interviewDate: Date? = nil

    var isInterviewStage: Bool {
        ["interview", "interview scheduled"].contains((potentialStage ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
    }
    var scheduledInterviewDate: Date? { isInterviewStage ? interviewDate : nil }

    mutating func selectPotentialStage(_ value: String, now: Date = Date()) {
        potentialStage = value
        if isInterviewStage && interviewDate == nil { interviewDate = now }
    }

    var applicationFeeStatus: FeeCompletionStatus {
        FeeCompletionStatus.resolve(total: applicationFee, paid: applicationPayment, confirmed: applicationFeeCompleted)
    }
    var registrationFeeStatus: FeeCompletionStatus {
        FeeCompletionStatus.resolve(total: registrationFee, paid: registrationPayment, confirmed: registrationFeeCompleted)
    }

    // MARK: - Computed Helpers
    
    var initials: String {
        let parts = fullName.split(separator: " ")
        if parts.count >= 2 {
            return "\(parts[0].prefix(1))\(parts[1].prefix(1))".uppercased()
        }
        return String(fullName.prefix(2)).uppercased()
    }
    
    var hasPendingApplicationPayment: Bool {
        applicationFeeStatus != .complete
    }
    
    var hasPendingRegistrationPayment: Bool {
        registrationFeeStatus != .complete
    }
    
    var hasAnyPendingPayment: Bool {
        hasPendingApplicationPayment || hasPendingRegistrationPayment
    }
    
    var needsDocuments: Bool {
        !documents.isComplete
    }
    
    var totalPaid: Double {
        (applicationPayment ?? 0) + (registrationPayment ?? 0)
    }

    var applicationBalance: Double? {
        applicationFee.map { max(0, $0 - (applicationPayment ?? 0)) }
    }

    var registrationBalance: Double? {
        registrationFee.map { max(0, $0 - (registrationPayment ?? 0)) }
    }
    
    var feeReminderMessage: String {
        func balanceText(_ balance: Double?, status: FeeCompletionStatus) -> String {
            guard let amount = balance ?? (status == .complete ? 0 : nil) else {
                return "Belum ditetapkan"
            }
            let format = FloatingPointFormatStyle<Double>(locale: Locale(identifier: "en_MY"))
                .precision(.fractionLength(2))
            return "RM \(amount.formatted(format))"
        }

        return """
        Salam sejahtera, \(fullName). Ini ialah peringatan mesra mengenai baki yuran anda:

        Baki Yuran Permohonan: \(balanceText(applicationBalance, status: applicationFeeStatus))
        Baki Yuran Pendaftaran: \(balanceText(registrationBalance, status: registrationFeeStatus))

        Mohon jelaskan baki yuran tersebut. Jika bayaran telah dibuat, sila hantarkan bukti pembayaran untuk semakan dan kemas kini rekod. Terima kasih.
        """
    }


    var campusDisplay: String {
        campus ?? "—"
    }
    
    var courseDisplay: String {
        course.map { CourseCatalogue.displayName($0) } ?? "—"
    }
    
    // Enrol only in response to a new intake selection in the editor.
    // Saved Potential selections are authoritative on save, load and import.
    mutating func selectIntake(_ value: String?, keepingPotential: Bool = false) {
        let previous = IntakeMonth.key(batch)
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        batch = trimmed.isEmpty ? nil : trimmed
        guard trimmed.range(of: #"^[0-9]{4}[-/]?(0[1-9]|1[0-2])$"#, options: .regularExpression) != nil else { return }
        let canonical = IntakeMonth.key(trimmed)
        batch = canonical
        if isPotential && !keepingPotential && previous != canonical { isPotential = false }
    }

    var batchDisplay: String {
        batch ?? "—"
    }
}

// MARK: - JSON Decoding Helper (handles status string)
extension Student {
    enum CodingKeys: String, CodingKey {
        case id, fullName, studentID, myKad, email, contact
        case course, campus, status, applicationFee, registrationFee, applicationPayment, registrationPayment
        case documents, notes, batch, profilePhoto, exGratiaClaimed, isPotential, potentialStage, followUpDate
        case applicationFeeCompleted, registrationFeeCompleted, funding, area, interviewDate
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        fullName = try container.decode(String.self, forKey: .fullName)
        studentID = try container.decodeIfPresent(String.self, forKey: .studentID)
        myKad = try container.decodeIfPresent(String.self, forKey: .myKad)
        email = try container.decodeIfPresent(String.self, forKey: .email)
        contact = try container.decodeIfPresent(String.self, forKey: .contact)
        course = try container.decodeIfPresent(String.self, forKey: .course)
        campus = try container.decodeIfPresent(String.self, forKey: .campus)
        
        let statusString = try container.decode(String.self, forKey: .status)
        status = StudentStatus.fromStoredValue(statusString) ?? .application
        
        applicationFee = try container.decodeIfPresent(Double.self, forKey: .applicationFee)
        registrationFee = try container.decodeIfPresent(Double.self, forKey: .registrationFee)
        applicationPayment = try container.decodeIfPresent(Double.self, forKey: .applicationPayment)
        registrationPayment = try container.decodeIfPresent(Double.self, forKey: .registrationPayment)
        documents = try container.decode(DocumentsStatus.self, forKey: .documents)
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
        batch = try container.decodeIfPresent(String.self, forKey: .batch)
        profilePhoto = try container.decodeIfPresent(Data.self, forKey: .profilePhoto)
        funding = StudentFunding(rawValue: try container.decodeIfPresent(String.self, forKey: .funding) ?? "") ?? .unspecified
        exGratiaClaimed = try container.decodeIfPresent(Bool.self, forKey: .exGratiaClaimed) ?? false
        applicationFeeCompleted = try container.decodeIfPresent(Bool.self, forKey: .applicationFeeCompleted) ?? false
        registrationFeeCompleted = try container.decodeIfPresent(Bool.self, forKey: .registrationFeeCompleted) ?? false
        isPotential = try container.decodeIfPresent(Bool.self, forKey: .isPotential) ?? false
        potentialStage = try container.decodeIfPresent(String.self, forKey: .potentialStage)
        followUpDate = try container.decodeIfPresent(Date.self, forKey: .followUpDate)
        area = try container.decodeIfPresent(String.self, forKey: .area)
        interviewDate = try container.decodeIfPresent(Date.self, forKey: .interviewDate)
    }
}


// Catalogue supplied by the user. Existing saved course strings remain unchanged.
enum CourseCatalogue {
    struct Course: Identifiable {
        let name: String
        let code: String?
        let group: String
        let campuses: String
        let aliases: [String]
        var id: String { code ?? name }
        var displayName: String { code ?? name }
    }
    static let groups = ["Certificate", "Foundation", "Diploma", "Bachelor Degree"]
    static let courses: [Course] = [
        Course(name: "Certificate in Arts", code: "CBS", group: "Certificate", campuses: "Sabah", aliases: ["CERT-A", "Certificate in Arts (CERT-A)"]),
        Course(name: "Foundation in Arts", code: "FDNA", group: "Foundation", campuses: "Sabah", aliases: []),
        Course(name: "Foundation in Business", code: "FDNB", group: "Foundation", campuses: "Sabah", aliases: []),
        Course(name: "Foundation in IT", code: "FDNIT", group: "Foundation", campuses: "Sabah", aliases: []),
        Course(name: "Foundation in Science", code: "FDNS", group: "Foundation", campuses: "Sabah", aliases: []),
        Course(name: "Diploma in Occupational Safety & Health", code: "DOSH", group: "Diploma", campuses: "Sabah", aliases: ["Diploma in Occupational Safety & Health (DOSH)"]),
        Course(name: "Diploma in Early Childhood Education", code: "DECE", group: "Diploma", campuses: "Sabah", aliases: ["Diploma in Early Childhood Education (DECE)"]),
        Course(name: "Diploma in Management", code: "DIM", group: "Diploma", campuses: "Sabah", aliases: ["Diploma in Management (DIM)"]),
        Course(name: "Diploma in Business Management", code: "DBM", group: "Diploma", campuses: "Sabah", aliases: ["Diploma in Business Management (DBM)"]),
        Course(name: "Diploma in Human Resource Management", code: "DHRM", group: "Diploma", campuses: "Sabah", aliases: ["Diploma in Human Resource Management (DHRM)"]),
        Course(name: "Diploma in Accounting", code: "UTM - DAC", group: "Diploma", campuses: "Sabah", aliases: ["DIA(UTM)", "DIA - UTM", "Diploma in Accounting (DIA - UTM)", "DACC - UTM", "Diploma in Accounting (DACC - UTM)"]),
        Course(name: "Diploma in Computer Science", code: "UTM - DCS", group: "Diploma", campuses: "Sabah", aliases: ["DCS(UTM)", "Diploma in Computer Science (DCS - UTM)", "DCS - UTM"]),
        Course(name: "Diploma in Technology Management", code: "UTM - DTM", group: "Diploma", campuses: "Sabah", aliases: ["DTM(UTM)", "Diploma in Technology Management (DTM - UTM)", "DTM - UTM"]),
        Course(name: "Diploma in Property Management", code: "UTM - DPM", group: "Diploma", campuses: "Sabah", aliases: ["DPM(UTM)", "Diploma in Property Management (DPM - UTM)", "DPM - UTM"]),
        Course(name: "Diploma TVET Computer System", code: "DKM - IT", group: "Diploma", campuses: "Sabah", aliases: ["DKM-IT", "Diploma TVET Computer System (DKM - IT)"]),
        Course(name: "Diploma TVET Early Childhood Education", code: "DKM - ECE", group: "Diploma", campuses: "Sabah", aliases: ["DKM-ECE", "Diploma TVET Early Childhood Education (DKM - ECE)"]),
        Course(name: "Bachelor of Education in Teaching English as a Second Language", code: "TESL", group: "Bachelor Degree", campuses: "Sabah", aliases: ["Bachelor of Education (Hons) in Teaching English as a Second Language", "Bachelor of Education (Hons) in Teaching English as a Second Language (TESL)"]),
        Course(name: "Bachelor of Business Administration", code: "BBA", group: "Bachelor Degree", campuses: "Sabah", aliases: ["Bachelor of Business Administration (Honours)", "Bachelor of Business Administration (Honours) (BBA)"]),
        Course(name: "Bachelor of Engineering Management", code: "BEM", group: "Bachelor Degree", campuses: "Sabah", aliases: []),
        Course(name: "Bachelor of Education in Early Childhood Education Honours", code: "BECE", group: "Bachelor Degree", campuses: "Sabah", aliases: ["Bachelor of Education (Early Childhood Education) Honours", "Bachelor of Education (Early Childhood Education) Honours (BECE)"]),
        Course(name: "Bachelor of Psychology", code: "BAP", group: "Bachelor Degree", campuses: "Sabah", aliases: ["Bachelor of Psychology (Honours)"]),
        Course(name: "Bachelor of Computer Science Artificial Intelligence", code: "BCSAI", group: "Bachelor Degree", campuses: "PJ / Cyberjaya", aliases: ["Bachelor of Computer Science (Artificial Intelligence) (Honours)"]),
        Course(name: "Bachelor of Computer Science Cyber Security with Honours", code: "BCSCS", group: "Bachelor Degree", campuses: "PJ / Cyberjaya", aliases: ["Bachelor of Computer Science (Cyber Security) with Honours"]),
        Course(name: "Bachelor of Occupational Safety and Health", code: "BOSH", group: "Bachelor Degree", campuses: "PJ / Cyberjaya", aliases: ["Bachelor of Occupational Safety and Health (Hons)", "Bachelor of Occupational Safety and Health (Hons) (BOSH)"]),
        Course(name: "Bachelor of Accountancy", code: "BACC", group: "Bachelor Degree", campuses: "PJ / Cyberjaya", aliases: ["Bachelor of Accountancy (Honours)"]),
        Course(name: "Bachelor of Science Accounting and Finance", code: "BOSAF", group: "Bachelor Degree", campuses: "PJ / Cyberjaya", aliases: ["Bachelor of Science (Honours) (Accounting and Finance)"]),
        Course(name: "Diploma in Architecture", code: "UTM - DAR", group: "Diploma", campuses: "Sabah", aliases: []),
    ].sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    static let columns = ["Certificate", "Foundation", "Diploma", "Bachelor Degree", "UTM"]
    static func courses(in column: String) -> [Course] {
        courses.filter { course in
            if column == "UTM" { return course.id.hasPrefix("UTM - ") }
            return course.group == column && !course.id.hasPrefix("UTM - ")
        }
    }
    static func match(_ value: String?) -> Course? {
        guard let value else { return nil }
        let key = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return courses.first { course in
            ([course.id, course.name, "\(course.name) (\(course.id))"] + course.aliases).contains { $0.caseInsensitiveCompare(key) == .orderedSame }
        }
    }
    static func displayName(_ value: String?) -> String {
        match(value)?.displayName ?? value ?? "Unknown"
    }
}

// A single chronology is shared by the screen, PDF and CSV exports.
enum IntakeMonth {
    static func key(_ raw: String?) -> String {
        let value = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let compact = value.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: "/", with: "")
        if compact.count == 6, compact.allSatisfy(\.isNumber),
           let year = Int(compact.prefix(4)), let month = Int(compact.suffix(2)),
           (1900...9999).contains(year), (1...12).contains(month) {
            return compact
        }
        return value.isEmpty ? "Unspecified intake" : value
    }
    static func isValid(_ key: String) -> Bool {
        key.count == 6 && key.allSatisfy(\.isNumber) && Int(key.prefix(4)) != nil && (1...12).contains(Int(key.suffix(2)) ?? 0)
    }
    static func precedes(_ left: String, _ right: String) -> Bool {
        if isValid(left) != isValid(right) { return isValid(left) }
        return left.localizedStandardCompare(right) == .orderedAscending
    }
    static func label(_ raw: String?) -> String {
        let value = key(raw)
        guard isValid(value), let month = Int(value.suffix(2)) else { return value }
        let names = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        return "\(names[month - 1]) \(value.prefix(4))"
    }
    static func groups(_ students: [Student]) -> [(intake: String, students: [Student])] {
        let grouped = Dictionary(grouping: students.filter { !$0.isPotential }, by: { key($0.batch) })
        return grouped.keys.sorted(by: precedes).map { key in
            (label(key), grouped[key, default: []].sorted {
                let result = $0.fullName.localizedCaseInsensitiveCompare($1.fullName)
                return result == .orderedSame ? $0.id < $1.id : result == .orderedAscending
            })
        }
    }
}


enum FeeCompletionStatus: String {
    case complete = "Complete"
    case partial = "Partial"
    case unpaid = "Unpaid"
    case unconfirmed = "Not confirmed"

    static func resolve(total: Double?, paid: Double?, confirmed: Bool) -> Self {
        if let total { return (paid ?? 0) >= total ? .complete : ((paid ?? 0) > 0 ? .partial : .unpaid) }
        if confirmed { return .complete }
        return (paid ?? 0) > 0 ? .unconfirmed : .unpaid
    }
}

enum PotentialSort: String, CaseIterable, Identifiable {
    case followUp = "Follow-up (earliest first)"
    case followUpDescending = "Follow-up (latest first)"
    case name = "Name (A–Z)"
    case nameDescending = "Name (Z–A)"
    case course = "Course (A–Z)"
    case stage = "Stage (A–Z)"
    case intake = "Intake (oldest first)"
    case area = "Area (A–Z)"
    case interview = "Interview (earliest first)"
    var id: String { rawValue }

    func sorted(_ records: [Student]) -> [Student] {
        records.sorted { a, b in
            let comparison: ComparisonResult
            switch self {
            case .followUp, .followUpDescending:
                // Undated enquiries stay last in both directions.
                if a.followUpDate == nil && b.followUpDate != nil { return false }
                if a.followUpDate != nil && b.followUpDate == nil { return true }
                if let left = a.followUpDate, let right = b.followUpDate, left != right {
                    return self == .followUp ? left < right : left > right
                }
                comparison = .orderedSame
            case .name, .nameDescending:
                comparison = a.fullName.localizedStandardCompare(b.fullName)
            case .area:
                let left = (a.area ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let right = (b.area ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if left.isEmpty != right.isEmpty { return !left.isEmpty }
                comparison = left.localizedStandardCompare(right)
            case .interview:
                let left = a.scheduledInterviewDate, right = b.scheduledInterviewDate
                if (left == nil) != (right == nil) { return left != nil }
                if let left, let right, left != right { return left < right }
                comparison = .orderedSame
            case .course: comparison = a.courseDisplay.localizedStandardCompare(b.courseDisplay)
            case .stage: comparison = (a.potentialStage ?? "New enquiry").localizedStandardCompare(b.potentialStage ?? "New enquiry")
            case .intake:
                let left = IntakeMonth.key(a.batch), right = IntakeMonth.key(b.batch)
                if left != right { return IntakeMonth.precedes(left, right) }
                comparison = .orderedSame
            }
            if comparison != .orderedSame { return self == .nameDescending ? comparison == .orderedDescending : comparison == .orderedAscending }
            let names = a.fullName.localizedStandardCompare(b.fullName)
            return names == .orderedSame ? a.id < b.id : names == .orderedAscending
        }
    }
}


// Area names supplied by the user. Custom places remain plain text in backups.
enum StudentArea {
    static let sabah = ["Kudat", "Kota Marudu", "Pitas", "Kota Kinabalu", "Putatan", "Penampang", "Tuaran", "Kota Belud", "Ranau", "Papar", "Keningau", "Beaufort", "Sipitang", "Tambunan", "Nabawan", "Tenom", "Kuala Penyu", "Sandakan", "Kinabatangan", "Beluran", "Tongod", "Telupid", "Tawau", "Lahad Datu", "Semporna", "Kunak", "Kalabakan"].sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    static func options(for students: [Student]) -> [String] {
        Array(Set(sabah + students.compactMap { $0.area?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }))
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}

enum PotentialMonitoring {
    static func interviewDays(_ students: [Student], calendar: Calendar = .current) -> [Date] {
        Array(Set(students.compactMap { $0.scheduledInterviewDate }.map { calendar.startOfDay(for: $0) })).sorted()
    }

    static func filtered(_ students: [Student], search: String = "", area: String = "", interviewDay: Date? = nil, calendar: Calendar = .current) -> [Student] {
        students.filter { student in
            let studentArea = (student.area ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesArea = area.isEmpty || studentArea.localizedCaseInsensitiveCompare(area) == .orderedSame
            let matchesSearch = search.isEmpty || [student.fullName, student.contact ?? "", student.course ?? "", student.potentialStage ?? "", student.notes ?? "", studentArea].contains { $0.localizedCaseInsensitiveContains(search) }
            let matchesDay: Bool
            if let interviewDay {
                matchesDay = student.scheduledInterviewDate.map { calendar.isDate($0, inSameDayAs: interviewDay) } ?? false
            } else { matchesDay = true }
            return matchesArea && matchesSearch && matchesDay
        }
    }
}
