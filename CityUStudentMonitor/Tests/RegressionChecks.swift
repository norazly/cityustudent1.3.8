import Foundation

@main
struct RegressionChecks {
    static func main() throws {
        let root = URL(fileURLWithPath: CommandLine.arguments[1])
        let data = try Data(contentsOf: root.appendingPathComponent("Saved-Students.json"))
        let original = try JSONDecoder().decode([Student].self, from: data)
        precondition(original.count == 52, "All saved student records must decode")
        precondition(original.allSatisfy { !$0.isPotential && $0.profilePhoto == nil }, "Old backups must default to regular students")
        let encoded = try JSONEncoder().encode(original)
        let originalRoundTrip = try JSONDecoder().decode([Student].self, from: encoded)
        precondition(originalRoundTrip == original)
        let bundled = try Data(contentsOf: root.appendingPathComponent("Source/Resources/students.json"))
        let bundledStudents = try JSONDecoder().decode([Student].self, from: bundled)
        precondition(bundledStudents.count == 48)

        var potential = original[0]
        potential = Student(id: 99999, fullName: "Potential test", status: .active, applicationPayment: 9999,
                            registrationPayment: 9999, documents: DocumentsStatus(), batch: "202611",
                            profilePhoto: Data([0xFF, 0xD8, 0xFF]), isPotential: true,
                            potentialStage: "Interview scheduled", followUpDate: Date(timeIntervalSince1970: 1800000000))
        let store = StudentStore()
        store.students = original
        let baseline = [store.totalStudents, store.activeCount, store.applicationCount, store.abrCount,
                        store.withdrawnCount, store.incompleteDocsCount, store.pendingPaymentCount]
        let money = store.totalApplicationPaid + store.totalRegistrationPaid
        store.students.append(potential)
        precondition(baseline == [store.totalStudents, store.activeCount, store.applicationCount, store.abrCount,
                                 store.withdrawnCount, store.incompleteDocsCount, store.pendingPaymentCount], "Potential must not affect any counts")
        precondition(money == store.totalApplicationPaid + store.totalRegistrationPaid)
        precondition(!store.filteredStudents.contains { $0.isPotential })
        precondition(store.potentialStudents.count == 1)
        let restored = try JSONDecoder().decode([Student].self, from: store.exportStudents())
        precondition(restored.last == potential, "Photo, stage and follow-up must survive JSON backup")
        store.students[store.students.count - 1].isPotential = false
        precondition(store.totalStudents == baseline[0] + 1 && store.activeCount == baseline[1] + 1)
        precondition(store.potentialStudents.isEmpty)

        var a = original[0], b = original[1], c = original[2], d = original[3]
        a.batch = "202701"; a.fullName = "Zara"
        b.batch = "2026-11"; b.fullName = "Zoe"
        c.batch = "202611"; c.fullName = "Adam"
        d.batch = nil
        let groups = IntakeMonth.groups([a, potential, b, d, c])
        precondition(groups.map(\.intake) == ["November 2026", "January 2027", "Unspecified intake"])
        precondition(groups[0].students.map(\.fullName) == ["Adam", "Zoe"])
        precondition(groups.flatMap(\.students).count == 4, "Every regular student appears once; potential is excluded")
        precondition(store.sortedStudents([a, b], by: .batchAscending).first?.id == b.id)
        precondition(store.sortedStudents([a, b], by: .batchDescending).first?.id == a.id)

        a.applicationFee = 200; a.applicationPayment = 50
        a.registrationFee = 300; a.registrationPayment = 100
        precondition(a.feeReminderMessage.contains("Salam sejahtera, Zara"))
        precondition(a.feeReminderMessage.contains("Baki Yuran Permohonan: RM 150"))
        precondition(a.feeReminderMessage.contains("Baki Yuran Pendaftaran: RM 200"))
        precondition(!a.feeReminderMessage.contains("Application Fee"))
        a.applicationPayment = 200; a.registrationPayment = 300
        precondition(a.feeReminderMessage.contains("Baki Yuran Permohonan: RM 0.00"))
        precondition(a.feeReminderMessage.contains("Baki Yuran Pendaftaran: RM 0.00"))
        precondition(a.applicationFeeStatus == .complete && a.registrationFeeStatus == .complete)
        a.applicationPayment = 50
        precondition(a.applicationFeeStatus == .partial && a.hasPendingApplicationPayment)
        a.applicationFee = nil
        precondition(a.applicationFeeStatus == .unconfirmed, "Payment without a total must not imply completion")
        a.applicationFeeCompleted = true
        precondition(a.applicationFeeStatus == .complete)
        a.applicationFee = 200
        precondition(a.applicationFeeStatus == .partial, "Known balance takes priority over manual confirmation")
        a.applicationFee = 0; a.applicationPayment = nil
        precondition(a.applicationFeeStatus == .complete, "Zero fee needs no payment")
        a.applicationFee = nil; a.applicationFeeCompleted = true
        let confirmed = try JSONDecoder().decode(Student.self, from: JSONEncoder().encode(a))
        precondition(confirmed.applicationFeeCompleted)

        var lead = potential
        lead = Student(id: original[0].id, fullName: "Collision Lead", status: .application, documents: DocumentsStatus(), isPotential: true)
        let merged = try StudentStore.mergingPotential([lead], into: original)
        precondition(Array(merged.prefix(original.count)) == original, "Enrolled records remain unchanged")
        precondition(merged.count == original.count + 1 && merged.last?.id != lead.id)
        var updated = merged.last!
        updated.notes = "Updated follow-up"
        let mergedAgain = try StudentStore.mergingPotential([updated], into: merged)
        precondition(mergedAgain.count == merged.count && mergedAgain.last?.notes == updated.notes)
        precondition((try? StudentStore.mergingPotential([original[0]], into: merged)) == nil)
        precondition((try? StudentStore.mergingPotential([lead, lead], into: merged)) == nil)
        precondition((try? StudentStore.decodePotential(Data("invalid".utf8))) == nil)
        let leadData = try JSONEncoder().encode([potential])
        let decodedLeads = try StudentStore.decodePotential(leadData)
        precondition(decodedLeads == [potential], "Potential JSON retains photo, follow-up and all fields")
        var later = potential
        later.fullName = "A later lead"; later.followUpDate = potential.followUpDate!.addingTimeInterval(86400)
        var undated = lead
        undated.followUpDate = nil
        precondition(PotentialSort.followUp.sorted([undated, later, potential]).map(\.fullName) == [potential.fullName, later.fullName, undated.fullName])
        precondition(PotentialSort.followUpDescending.sorted([undated, later, potential]).map(\.fullName) == [later.fullName, potential.fullName, undated.fullName])
        precondition(PotentialSort.name.sorted([potential, later]).first?.fullName == later.fullName)
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }
        var intakeLead = potential
        intakeLead.batch = nil
        intakeLead.status = .application
        intakeLead.notes = "Keep counselling notes"
        intakeLead.funding = .allCases.last!
        let intakeStore = StudentStore(dataURL: temp.appendingPathComponent("students.json"))
        precondition(intakeStore.addStudent(intakeLead) == nil)
        precondition(intakeStore.potentialStudents.count == 1 && intakeStore.totalStudents == 0)
        for month in ["202610", "2026-10", "2026/10"] {
            var candidate = intakeLead
            candidate.selectIntake(month)
            precondition(!candidate.isPotential && candidate.batch == "202610")
            precondition(candidate.id == intakeLead.id && candidate.notes == intakeLead.notes)
            var explicit = intakeLead
            explicit.selectIntake(month, keepingPotential: true)
            precondition(explicit.isPotential && explicit.batch == "202610")
        }
        for month in ["", " ", "202613", "202600", "2026--10", "October"] {
            var candidate = intakeLead; candidate.selectIntake(month)
            precondition(candidate.isPotential)
        }
        var assigned = intakeLead; assigned.batch = "202611"
        var sameIntake = assigned; sameIntake.selectIntake("2026-11")
        precondition(sameIntake.isPotential, "An existing intake must not demote an explicit potential record")
        precondition(intakeStore.updateStudent(assigned) == nil)
        precondition(intakeStore.students.count == 1 && intakeStore.potentialStudents == [assigned])
        precondition(intakeStore.totalStudents == 0 && intakeStore.activeCount == 0)
        let persisted = try JSONDecoder().decode([Student].self, from: Data(contentsOf: temp.appendingPathComponent("students.json")))
        precondition(persisted == [assigned])
        let loadStore = StudentStore(dataURL: temp.appendingPathComponent("students.json"))
        loadStore.loadStudents()
        let deadline = Date().addingTimeInterval(10)
        while loadStore.isLoading && Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.01)) }
        precondition(!loadStore.isLoading && loadStore.errorMessage == nil)
        precondition(loadStore.potentialStudents == [assigned], "Reload must honour a saved Potential selection even with an intake")
        try loadStore.importStudents(from: JSONEncoder().encode([assigned]))
        precondition(loadStore.students.count == 1 && loadStore.potentialStudents == [assigned])
        let mergedPotential = try StudentStore.mergingPotential([assigned], into: [])
        precondition(mergedPotential == [assigned])
        let mergedAgainWithIntake = try StudentStore.mergingPotential([assigned], into: mergedPotential)
        precondition(mergedAgainWithIntake == mergedPotential)
        var regular = assigned; regular.isPotential = false
        precondition(intakeStore.updateStudent(regular) == nil)
        let revision = intakeStore.potentialListRevision
        var marked = regular; marked.isPotential = true
        marked.selectPotentialStage("Interview scheduled", now: Date(timeIntervalSince1970: 1793671200))
        precondition(intakeStore.updateStudent(marked) == nil)
        precondition(intakeStore.potentialStudents == [marked] && intakeStore.enrolledStudents.isEmpty)
        precondition(intakeStore.potentialListRevision == revision + 1, "Reclassification must reveal the Potential list without stale area/calendar filters")
        precondition(intakeStore.updateStudent(marked) == nil)
        precondition(intakeStore.potentialListRevision == revision + 1)
        let savedMarked = try JSONDecoder().decode([Student].self, from: intakeStore.exportStudents())
        precondition(savedMarked == [marked] && savedMarked[0].interviewDate != nil)
        let blocked = StudentStore(dataURL: temp.appendingPathComponent("missing/students.json"))
        blocked.students = [regular]
        precondition(blocked.updateStudent(marked) != nil)
        precondition(blocked.students == [regular] && blocked.potentialListRevision == 0)
        print("PASS: explicit Potential selection with existing intake survives save/load/import and follow-up stages; new intake enrolment, list-reveal revision, duplicate prevention and failed-save rollback")
        print("PASS: fee completion/partial/unknown/zero totals, manual confirmation round-trip, potential imports preserve enrolled records, ID collisions, merge updates, invalid imports and sorting")
        let fields = try JSONSerialization.jsonObject(with: encoded) as! [[String: Any]]
        precondition(fields.allSatisfy { $0["no"] == nil }, "Student No removed from new exports")
        print("PASS: legacy backups, photo/lead round-trip, excluded totals/payments/filters, enrolment, multi-year intake chronology, Malay reminders and removal of Student No")
    }
}
