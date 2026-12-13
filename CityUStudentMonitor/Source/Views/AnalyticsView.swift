import SwiftUI
import Charts
import UniformTypeIdentifiers
import UIKit

struct AnalyticsView: View {
    @Environment(StudentStore.self) private var store
    @State private var exportDocument = BoardExportDocument(data: Data(), contentType: .pdf)
    @State private var showExporter = false
    @State private var exportError: String?
    @State private var showExcelImporter = false
    @State private var pendingExcel: Data?
    @State private var importSummary = ""
    @State private var showImportConfirmation = false
    @State private var importResult: String?
    @State private var showImportResult = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Status Distribution
                    statusChartSection
                    exGratiaSummarySection
                    withdrawnStudentsSection
                    
                    // Campus Breakdown
                    campusSection
                    
                    // Course Breakdown
                    courseSection
                    
                    // Batch Overview
                    batchSection
                    studentIntakeSection
                    
                    // Payment Summary
                    paymentSummarySection
                    studentPaymentsSection
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Analytics")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Board Report (PDF)…", systemImage: "doc.richtext") {
                            do {
                                exportDocument = BoardExportDocument(data: try BoardReportBuilder.pdf(students: store.enrolledStudents), contentType: .pdf)
                                showExporter = true
                            } catch {
                                exportError = error.localizedDescription
                            }
                        }
                        Button("Student Report (Excel)…", systemImage: "tablecells") {
                            exportDocument = BoardExportDocument(
                                data: ExcelRoster.workbook(students: store.students),
                                contentType: .excelWorkbook
                            )
                            showExporter = true
                        }
                        Button("Import Student Report (Excel)…", systemImage: "square.and.arrow.down") {
                            showExcelImporter = true
                        }
                        .disabled(store.isLoading)
                        Button("Detailed Roster (CSV)…", systemImage: "tablecells") {
                            exportDocument = BoardExportDocument(data: BoardReportBuilder.csv(students: store.enrolledStudents), contentType: .commaSeparatedText)
                            showExporter = true
                        }
                        .disabled(store.enrolledStudents.isEmpty)
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Student report and import options")
                }
            }
            .fileExporter(isPresented: $showExporter, document: exportDocument, contentType: exportDocument.contentType, defaultFilename: exportDocument.contentType == .pdf ? "CityU-Board-Report" : "CityU-Student-Roster") { result in
                if case .failure(let error) = result { exportError = error.localizedDescription }
            }
            .fileImporter(isPresented: $showExcelImporter, allowedContentTypes: [.excelWorkbook]) { result in
                do {
                    let url = try result.get()
                    let hasAccess = url.startAccessingSecurityScopedResource()
                    defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
                    let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize
                    guard let size, size <= 32 * 1024 * 1024 else {
                        throw ExcelRoster.ImportError("Choose an Excel workbook up to 32 MB.")
                    }
                    let data = try Data(contentsOf: url)
                    let plan = try ExcelRoster.planImport(data, existing: store.students)
                    guard plan.added + plan.updated > 0 else {
                        importResult = "The workbook contains no student changes."
                        showImportResult = true
                        return
                    }
                    pendingExcel = data
                    importSummary = "New students: \(plan.added)\nUpdated students: \(plan.updated)"
                    showImportConfirmation = true
                } catch {
                    exportError = error.localizedDescription
                }
            }
            .confirmationDialog("Apply Excel changes?", isPresented: $showImportConfirmation, titleVisibility: .visible) {
                Button("Apply Changes", action: applyExcelImport)
                Button("Cancel", role: .cancel) { pendingExcel = nil }
            } message: {
                Text(importSummary)
            }
            .alert("Excel Import", isPresented: $showImportResult) {
                Button("OK", role: .cancel) { importResult = nil }
            } message: {
                Text(importResult ?? "")
            }
            .alert("Report Error", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) {
                Button("OK", role: .cancel) { exportError = nil }
            } message: {
                Text(exportError ?? "")
            }
        }
    }
    
    private func applyExcelImport() {
        guard let data = pendingExcel else { return }
        pendingExcel = nil
        do {
            let plan = try store.importExcelRoster(data)
            importResult = "Added \(plan.added) and updated \(plan.updated) student records."
            showImportResult = true
        } catch {
            exportError = error.localizedDescription
        }
    }

    private var studentPaymentsSection: some View {
        let groups = IntakeMonth.groups(store.enrolledStudents)
        return VStack(alignment: .leading, spacing: 16) {
            Text("Student Payments to Date").font(.headline)
            Text("Sorted by intake, then name. Includes withdrawn students. Unrecorded amounts count as RM 0.00.").font(.caption).foregroundStyle(.secondary)
            if groups.isEmpty { Text("No students").foregroundStyle(.secondary) }
            ForEach(groups, id: \.intake) { group in
                Text(group.intake).font(.subheadline.bold())
                ForEach(group.students) { student in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(student.fullName).font(.subheadline.bold())
                        Text("\(student.status.rawValue) • \(student.funding.rawValue)").foregroundStyle(.secondary)
                        LabeledContent("Application paid", value: String(format: "RM %.2f", student.applicationPayment ?? 0))
                        LabeledContent("Registration paid", value: String(format: "RM %.2f", student.registrationPayment ?? 0))
                        LabeledContent("Total paid", value: String(format: "RM %.2f", student.totalPaid)).fontWeight(.semibold)
                    }.font(.caption).padding(.vertical, 6)
                    Divider()
                }
            }
        }.padding().background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Status Chart
    private var statusChartSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Status Distribution")
                .font(.headline)
            
            Chart {
                BarMark(
                    x: .value("Status", "Active"),
                    y: .value("Count", store.activeCount)
                )
                .foregroundStyle(.green.gradient)
                
                BarMark(
                    x: .value("Status", "Application"),
                    y: .value("Count", store.applicationCount)
                )
                .foregroundStyle(.orange.gradient)
                
                BarMark(
                    x: .value("Status", "ANE"),
                    y: .value("Count", store.abrCount)
                )
                .foregroundStyle(.red.gradient)

                BarMark(
                    x: .value("Status", "Withdraw"),
                    y: .value("Count", store.withdrawnCount)
                )
                .foregroundStyle(.gray.gradient)
            }
            .frame(height: 200)
            .chartYAxis {
                AxisMarks(position: .leading)
            }
            
            // Legend
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading) {
                LegendItem(color: .green, label: "Active (\(store.activeCount))")
                LegendItem(color: .orange, label: "App (\(store.applicationCount))")
                LegendItem(color: .red, label: "ANE (\(store.abrCount))")
                LegendItem(color: .gray, label: "Withdraw (\(store.withdrawnCount))")
            }
            .font(.caption)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    
    // MARK: - Campus
    private var campusSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("By Campus")
                .font(.headline)
            
            let campusCounts = Dictionary(grouping: store.enrolledStudents, by: { $0.campus ?? "Unknown" })
                .mapValues { $0.count }
                .sorted { $0.value > $1.value }
            
            ForEach(campusCounts, id: \.key) { campus, count in
                HStack {
                    Text(campus)
                    Spacer()
                    Text("\(count)")
                        .fontWeight(.semibold)
                    Text("(\(Int(Double(count) / Double(max(store.totalStudents, 1)) * 100))%)")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                }
                .padding(.vertical, 4)
                
                ProgressView(value: Double(count), total: Double(max(store.totalStudents, 1)))
                    .tint(campus == "CityU" ? .blue : .teal)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    
    // MARK: - Course
    private var courseSection: some View {
        let counts = Dictionary(grouping: store.enrolledStudents.filter { $0.status != .withdrawn }, by: { CourseCatalogue.displayName($0.course) }).mapValues { $0.count }
        let otherCourses = counts.keys.filter { CourseCatalogue.match($0) == nil }.sorted()
        return VStack(alignment: .leading, spacing: 12) {
            Text("Course Breakdown").font(.headline)
            Text("Withdrawn students excluded").font(.caption).foregroundStyle(.secondary)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(CourseCatalogue.columns, id: \.self) { group in
                        let courses = CourseCatalogue.courses(in: group)
                        VStack(alignment: .leading, spacing: 12) {
                            Text(group).font(.headline)
                            ForEach(courses) { course in
                                HStack {
                                    Text(course.displayName)
                                    Spacer()
                                    Text("\(counts[course.id] ?? 0)").fontWeight(.semibold)
                                }
                                .font(.subheadline)
                            }
                            Divider()
                            HStack {
                                Text("Total").fontWeight(.semibold)
                                Spacer()
                                Text("\(courses.reduce(0) { $0 + (counts[$1.id] ?? 0) })").fontWeight(.bold)
                            }
                        }
                        .frame(width: 175, alignment: .leading)
                        .padding(14)
                        .background(Color.indigo.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
            if !otherCourses.isEmpty {
                Text("Other / Existing Course").font(.subheadline.weight(.semibold))
                ForEach(otherCourses, id: \.self) { course in
                    HStack {
                        Text(course)
                        Spacer()
                        Text("\(counts[course] ?? 0)").fontWeight(.semibold)
                    }
                    .font(.subheadline)
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Batch
    private var batchSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("By Batch")
                .font(.headline)
            
            let batchCounts = Dictionary(grouping: store.enrolledStudents, by: { $0.batch ?? "Unknown" })
                .mapValues { $0.count }
                .sorted { $0.key < $1.key }
            
            Chart {
                ForEach(batchCounts, id: \.key) { batch, count in
                    BarMark(
                        x: .value("Batch", batch),
                        y: .value("Count", count)
                    )
                    .foregroundStyle(.indigo.gradient)
                }
            }
            .frame(height: 180)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    
    private var exGratiaSummarySection: some View {
        let claimed = store.enrolledStudents.filter { $0.exGratiaClaimed }.count
        return VStack(alignment: .leading, spacing: 12) {
            Text("Ex-gratia Summary").font(.headline)
            Label("Ex-gratia claimed: \(claimed)", systemImage: "checkmark.seal.fill")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.teal)
            Text("Ex-gratia not yet claimed: \(store.enrolledStudents.count - claimed)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var withdrawnStudentsSection: some View {
        let withdrawn = StudentIntakeTable.withdrawnStudents(store.enrolledStudents)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Withdrawn Students (\(withdrawn.count))").font(.headline)
            if withdrawn.isEmpty {
                Text("No withdrawn students").foregroundStyle(.secondary)
            }
            ForEach(withdrawn) { student in
                VStack(alignment: .leading, spacing: 4) {
                    Label(student.fullName, systemImage: "person.crop.circle.badge.xmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.red)
                    Text("\(CourseCatalogue.displayName(student.course)) • Intake \(student.batch ?? "Unknown")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Students by Intake
    private var studentIntakeSection: some View {
        let groups = StudentIntakeTable.groups(store.enrolledStudents)
        return VStack(alignment: .leading, spacing: 16) {
            Text("Students by Intake").font(.headline)
            ForEach(groups, id: \.intake) { group in
                VStack(alignment: .leading, spacing: 0) {
                    Text("Intake \(group.intake)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.indigo)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color.indigo.opacity(0.09))
                    HStack(alignment: .top, spacing: 12) {
                        Text("Full Name").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Course").frame(width: 96, alignment: .leading)
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    if group.students.isEmpty {
                        Text("No students")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(12)
                    } else {
                        ForEach(Array(group.students.enumerated()), id: \.element.id) { index, student in
                            HStack(alignment: .top, spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(student.fullName)
                                    if student.status == .withdrawn {
                                        Label("Withdrawn", systemImage: "person.crop.circle.badge.xmark")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.red)
                                    }
                                    if student.exGratiaClaimed {
                                        Label("Ex-gratia claimed", systemImage: "checkmark.seal.fill")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.teal)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Text(CourseCatalogue.displayName(student.course))
                                    .fontWeight(.medium)
                                    .frame(width: 96, alignment: .leading)
                            }
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 12)
                            .background(student.status == .withdrawn ? Color.red.opacity(0.08) : student.exGratiaClaimed ? Color.teal.opacity(0.12) : (index.isMultiple(of: 2) ? Color.indigo.opacity(0.035) : Color.clear))
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.15)))
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Payments
    private var paymentSummarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Payment Summary")
                .font(.headline)
            
            HStack(spacing: 16) {
                PaymentStatCard(
                    title: "Application",
                    amount: store.totalApplicationPaid,
                    color: .blue
                )
                
                PaymentStatCard(
                    title: "Registration",
                    amount: store.totalRegistrationPaid,
                    color: .purple
                )
            }
            
            HStack {
                Text("Grand Total Collected")
                    .font(.subheadline)
                Spacer()
                Text("RM \(store.totalApplicationPaid + store.totalRegistrationPaid, specifier: "%.0f")")
                    .font(.title3.weight(.bold))
            }
            .padding(.top, 8)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

private enum StudentIntakeTable {
    static func withdrawnStudents(_ students: [Student]) -> [Student] {
        students.filter { !$0.isPotential && $0.status == .withdrawn }.sorted { left, right in
            let comparison = left.fullName.localizedCaseInsensitiveCompare(right.fullName)
            return comparison == .orderedSame ? left.id < right.id : comparison == .orderedAscending
        }
    }

    static func groups(_ students: [Student]) -> [(intake: String, students: [Student])] {
        IntakeMonth.groups(students.filter { $0.status != .withdrawn })
    }

}

extension UTType {
    static let excelWorkbook = UTType(filenameExtension: "xlsx")
        ?? UTType(importedAs: "org.openxmlformats.spreadsheetml.sheet")
}

private struct BoardExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.pdf, .commaSeparatedText, .excelWorkbook] }
    var data: Data
    var contentType: UTType

    init(data: Data, contentType: UTType) {
        self.data = data
        self.contentType = contentType
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
        contentType = configuration.contentType
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

private enum BoardReportBuilder {
    static func csv(students: [Student]) -> Data {
        let headers = ["Full Name", "Student ID No.", "MyKad", "Email", "Contact", "Course", "Campus", "Status", "Batch", "Application Fee (RM)", "Application Paid (RM)", "Application Balance (RM)", "Registration Fee (RM)", "Registration Paid (RM)", "Registration Balance (RM)", "Application Form", "MyKad Document", "Academic Result", "Addendum", "Photo", "Offer Letter", "Notes", "Ex-gratia Claimed", "Funding", "Area", "Interview Date (ISO 8601)"]
        let rows = IntakeMonth.groups(students).flatMap { $0.students }.map { student in
            let courseCode = student.course.map { CourseCatalogue.displayName($0) } ?? ""
            return [student.fullName, student.studentID ?? "", student.myKad ?? "", student.email ?? "", student.contact ?? "", courseCode, student.campus ?? "", student.status.rawValue, student.batch ?? "", student.applicationFee.map { amount($0) } ?? "", amount(student.applicationPayment), student.applicationBalance.map { amount($0) } ?? "", student.registrationFee.map { amount($0) } ?? "", amount(student.registrationPayment), student.registrationBalance.map { amount($0) } ?? "", flag(student.documents.applicationForm), flag(student.documents.myKad), flag(student.documents.academicResult), flag(student.documents.addendum), flag(student.documents.photo), flag(student.documents.offerLetter), student.notes ?? "", flag(student.exGratiaClaimed), student.funding.rawValue, student.area ?? "", student.interviewDate.map { $0.ISO8601Format() } ?? ""]
        }
        return ([headers] + rows).map { $0.map(escapeCSV).joined(separator: ",") }.joined(separator: "\r\n").data(using: .utf8) ?? Data()
    }

    static func pdf(students: [Student]) throws -> Data {
        let students = students.filter { !$0.isPotential }
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        // Fixed colours keep exported pages readable in either appearance mode.
        let ink = UIColor(white: 0.12, alpha: 1)
        let muted = UIColor(white: 0.40, alpha: 1)
        let background = UIColor(white: 0.96, alpha: 1)
        let blue = UIColor(red: 0.10, green: 0.40, blue: 0.85, alpha: 1)
        let teal = UIColor(red: 0.04, green: 0.55, blue: 0.57, alpha: 1)
        let amber = UIColor(red: 0.60, green: 0.32, blue: 0.02, alpha: 1)
        let purple = UIColor(red: 0.56, green: 0.27, blue: 0.78, alpha: 1)
        let indigo = UIColor(red: 0.32, green: 0.31, blue: 0.78, alpha: 1)
        let statuses: [(String, Int, UIColor)] = [
            ("Active", students.filter { $0.status == .active }.count, UIColor(red: 0.12, green: 0.60, blue: 0.30, alpha: 1)),
            ("Applications", students.filter { $0.status == .application }.count, UIColor(red: 0.85, green: 0.42, blue: 0.06, alpha: 1)),
            ("ANE", students.filter { $0.status == .abr }.count, UIColor(red: 0.80, green: 0.20, blue: 0.22, alpha: 1)),
            ("Withdraw", students.filter { !$0.isPotential && $0.status == .withdrawn }.count, muted)
        ]
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_MY")
        formatter.numberStyle = .currencyAccounting
        formatter.currencyCode = "MYR"
        formatter.currencySymbol = "RM"
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.usesGroupingSeparator = true
        func payment(_ value: Double) -> String {
            formatter.string(from: NSNumber(value: value)) ?? "RM 0.00"
        }
        let applicationPayments = students.compactMap(\.applicationPayment).reduce(0, +)
        let registrationPayments = students.compactMap(\.registrationPayment).reduce(0, +)
        let campusCounts = grouped(students, by: { $0.campus ?? "Unknown" })
        let courseCounts = grouped(students.filter { $0.status != .withdrawn }, by: { CourseCatalogue.displayName($0.course) })
        let batches = IntakeMonth.groups(students).map { ($0.intake, $0.students.count) }
        let prepared = Date.now.formatted(date: .long, time: .shortened)
        return renderer.pdfData { context in
            var y: CGFloat = 0
            var pageNumber = 0
            func text(_ value: String, _ rect: CGRect, size: CGFloat = 10, bold: Bool = false, color: UIColor? = nil, alignment: NSTextAlignment = .left) {
                let paragraph = NSMutableParagraphStyle()
                paragraph.alignment = alignment
                (value as NSString).draw(in: rect, withAttributes: [
                    .font: bold ? UIFont.boldSystemFont(ofSize: size) : UIFont.systemFont(ofSize: size),
                    .foregroundColor: color ?? ink, .paragraphStyle: paragraph
                ])
            }
            func rounded(_ rect: CGRect, color: UIColor, radius: CGFloat = 12) {
                color.setFill()
                UIBezierPath(roundedRect: rect, cornerRadius: radius).fill()
            }
            func startPage() {
                context.beginPage()
                pageNumber += 1
                background.setFill()
                context.cgContext.fill(page)
                text("CityU Student Monitor", CGRect(x: 36, y: 24, width: 400, height: 16), size: 10, bold: true, color: muted)
                text("Board Report", CGRect(x: 36, y: 44, width: 540, height: 30), size: 24, bold: true)
                text("Prepared \(prepared)", CGRect(x: 36, y: 78, width: 540, height: 16), size: 9, color: muted)
                text("Page \(pageNumber)", CGRect(x: 476, y: 760, width: 100, height: 14), size: 8, color: muted, alignment: .right)
                y = 110
            }
            func card(_ title: String, height: CGFloat) -> CGFloat {
                if y + height > 738 { startPage() }
                let top = y
                rounded(CGRect(x: 36, y: top, width: 540, height: height), color: .white, radius: 16)
                text(title, CGRect(x: 52, y: top + 14, width: 508, height: 20), size: 13, bold: true)
                y += height + 16
                return top
            }
            startPage()
            let summaryTop = card("Executive Summary", height: 300)
            text("Total Students", CGRect(x: 52, y: summaryTop + 44, width: 350, height: 18), size: 11, color: muted)
            text("\(students.count)", CGRect(x: 420, y: summaryTop + 37, width: 140, height: 32), size: 26, bold: true, alignment: .right)
            let statusMax = max(statuses.map { $0.1 }.max() ?? 0, 1)
            for (index, status) in statuses.enumerated() {
                let left = CGFloat(52 + index * 130)
                let rect = CGRect(x: left, y: summaryTop + 82, width: 118, height: 124)
                rounded(rect, color: status.2.withAlphaComponent(0.08))
                text(status.0, CGRect(x: left + 10, y: rect.minY + 10, width: 98, height: 16), size: 9, bold: true, color: status.2)
                text("\(status.1)", CGRect(x: left + 10, y: rect.minY + 32, width: 98, height: 30), size: 24, bold: true)
                rounded(CGRect(x: left + 10, y: rect.minY + 72, width: 98, height: 36), color: status.2.withAlphaComponent(0.08), radius: 4)
                let barHeight = CGFloat(status.1) / CGFloat(statusMax) * 36
                if barHeight > 0 {
                    rounded(CGRect(x: left + 10, y: rect.minY + 108 - barHeight, width: 98, height: barHeight), color: status.2, radius: 4)
                }
            }
            let claimedCount = students.filter { $0.exGratiaClaimed }.count
            rounded(CGRect(x: 52, y: summaryTop + 218, width: 508, height: 28), color: teal.withAlphaComponent(0.12), radius: 6)
            text("Ex-gratia claimed: \(claimedCount)", CGRect(x: 62, y: summaryTop + 225, width: 488, height: 16), size: 10, bold: true, color: teal)
            rounded(CGRect(x: 52, y: summaryTop + 252, width: 508, height: 28), color: amber.withAlphaComponent(0.12), radius: 6)
            text("Ex-gratia not yet claimed: \(students.count - claimedCount)", CGRect(x: 62, y: summaryTop + 259, width: 488, height: 16), size: 10, bold: true, color: amber)
            let paymentTop = card("Payment Summary", height: 150)
            for (index, item) in [("Applications Payment Received", applicationPayments, blue), ("Registration Payment Received", registrationPayments, purple)].enumerated() {
                let left = CGFloat(52 + index * 260)
                rounded(CGRect(x: left, y: paymentTop + 42, width: 248, height: 58), color: item.2.withAlphaComponent(0.08))
                text(item.0, CGRect(x: left + 12, y: paymentTop + 51, width: 224, height: 14), size: 9, color: item.2)
                text(payment(item.1), CGRect(x: left + 12, y: paymentTop + 71, width: 224, height: 22), size: 16, bold: true, color: item.2)
            }
            text("Total Payment", CGRect(x: 52, y: paymentTop + 116, width: 160, height: 20), size: 11, bold: true)
            text(payment(applicationPayments + registrationPayments), CGRect(x: 212, y: paymentTop + 111, width: 348, height: 26), size: 20, bold: true, alignment: .right)

            func breakdown(_ title: String, values: [(String, Int)], campus: Bool) {
                let rowHeight: CGFloat = campus ? 48 : 24
                var offset = 0
                if values.isEmpty {
                    let top = card(title, height: 76)
                    text("No data", CGRect(x: 52, y: top + 43, width: 508, height: 16), color: muted)
                    return
                }
                let sectionHeight = 44 + CGFloat(values.count) * rowHeight
                if sectionHeight <= 628 && y + sectionHeight > 738 { startPage() }
                while offset < values.count {
                    if y + 44 + rowHeight > 738 { startPage() }
                    let capacity = max(1, Int((738 - y - 44) / rowHeight))
                    let rows = Array(values.dropFirst(offset).prefix(capacity))
                    let top = card(offset == 0 ? title : "\(title) (continued)", height: 44 + CGFloat(rows.count) * rowHeight)
                    for (index, item) in rows.enumerated() {
                        let rowY = top + 42 + CGFloat(index) * rowHeight
                        // Allow long course names to wrap by reserving two lines when needed.
                        text(item.0, CGRect(x: 52, y: rowY, width: campus ? 350 : 438, height: 24), size: 10)
                        let count = campus ? "\(item.1)  (\(Int(Double(item.1) / Double(max(students.count, 1)) * 100))%)" : "\(item.1)"
                        text(count, CGRect(x: campus ? 410 : 500, y: rowY, width: campus ? 150 : 60, height: 18), size: 10, bold: true, color: muted, alignment: .right)
                        if campus {
                            let track = CGRect(x: 52, y: rowY + 24, width: 508, height: 6)
                            rounded(track, color: background, radius: 3)
                            let width = 508 * CGFloat(item.1) / CGFloat(max(students.count, 1))
                            if width > 0 { rounded(CGRect(x: track.minX, y: track.minY, width: width, height: 6), color: item.0 == "CityU" ? blue : teal, radius: 3) }
                        }
                    }
                    offset += rows.count
                }
            }
            breakdown("Campus Breakdown", values: campusCounts, campus: true)
            let courseTotals = Dictionary(uniqueKeysWithValues: courseCounts)
            let otherCourses = courseCounts.filter { CourseCatalogue.match($0.0) == nil }
            let otherText = otherCourses.map { "\($0.0): \($0.1)" }.joined(separator: "   |   ")
            let otherAttributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 9)]
            let otherHeight = otherCourses.isEmpty ? CGFloat(0) : ceil(("Other / Existing Course: " + otherText as NSString).boundingRect(with: CGSize(width: 508, height: 10_000), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: otherAttributes, context: nil).height) + 14
            let maximumRows = CourseCatalogue.columns.map { group in CourseCatalogue.courses(in: group).count }.max() ?? 0
            let courseTop = card("Course Breakdown (withdrawn students excluded)", height: 106 + CGFloat(maximumRows) * 20 + otherHeight)
            let columnWidth: CGFloat = (508 - 8 * CGFloat(CourseCatalogue.columns.count - 1)) / CGFloat(CourseCatalogue.columns.count)
            for (index, group) in CourseCatalogue.columns.enumerated() {
                let left = 52 + CGFloat(index) * (columnWidth + 8)
                let courses = CourseCatalogue.courses(in: group)
                rounded(CGRect(x: left, y: courseTop + 42, width: columnWidth, height: 30), color: indigo.withAlphaComponent(0.08), radius: 5)
                text(group, CGRect(x: left + 5, y: courseTop + 50, width: columnWidth - 10, height: 18), size: 9, bold: true, color: indigo)
                for (row, course) in courses.enumerated() {
                    let rowY = courseTop + 80 + CGFloat(row) * 20
                    text(course.displayName, CGRect(x: left + 5, y: rowY, width: columnWidth - 35, height: 16), size: 9)
                    text("\(courseTotals[course.id] ?? 0)", CGRect(x: left + columnWidth - 28, y: rowY, width: 23, height: 16), size: 9, bold: true, alignment: .right)
                }
                let totalY = courseTop + 80 + CGFloat(maximumRows) * 20
                text("Total", CGRect(x: left + 5, y: totalY, width: 65, height: 16), size: 9, bold: true)
                text("\(courses.reduce(0) { $0 + (courseTotals[$1.id] ?? 0) })", CGRect(x: left + columnWidth - 35, y: totalY, width: 30, height: 16), size: 9, bold: true, alignment: .right)
            }
            if !otherCourses.isEmpty {
                text("Other / Existing Course: " + otherText, CGRect(x: 52, y: courseTop + 100 + CGFloat(maximumRows) * 20, width: 508, height: otherHeight), size: 9, color: muted)
            }
            for offset in stride(from: 0, to: batches.count, by: 8) {
                let chunk = Array(batches.dropFirst(offset).prefix(8))
                let batchTop = card("Intake Breakdown", height: 220)
                let maximum = max(chunk.map { $0.1 }.max() ?? 0, 1)
                let baseline = batchTop + 182
                let width = CGFloat(508) / CGFloat(max(chunk.count, 1))
                for (index, batch) in chunk.enumerated() {
                    let left = 52 + CGFloat(index) * width
                    let height = CGFloat(batch.1) / CGFloat(maximum) * 122
                    rounded(CGRect(x: left + width * 0.3, y: baseline - height, width: width * 0.4, height: max(height, 1)), color: indigo, radius: 3)
                    text("\(batch.1)", CGRect(x: left, y: baseline - height - 17, width: width, height: 14), size: 9, bold: true, color: indigo, alignment: .center)
                    text(batch.0, CGRect(x: left, y: baseline + 10, width: width, height: 22), size: 7, color: muted, alignment: .center)
                }
            }

            // Recorded payments include withdrawals and use the same intake/name order as Analytics.
            startPage()
            for group in IntakeMonth.groups(students) {
                var offset = 0
                while offset < group.students.count {
                    if y + 160 > 738 { startPage() }
                    var rows: [(Student, CGFloat)] = []
                    var rowsHeight: CGFloat = 0
                    for student in group.students.dropFirst(offset) {
                        let nameHeight = ceil((student.fullName as NSString).boundingRect(with: CGSize(width: 210, height: 10000), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: UIFont.boldSystemFont(ofSize: 10)], context: nil).height)
                        let height = min(500, max(48, nameHeight + 30))
                        if y + 84 + rowsHeight + height > 738 { break }
                        rows.append((student, height))
                        rowsHeight += height
                    }
                    let top = card("Payments to Date - \(group.intake)" + (offset > 0 ? " (continued)" : ""), height: 84 + rowsHeight)
                    text("Name / Status / Funding", CGRect(x: 62, y: top + 48, width: 210, height: 18), size: 9, bold: true)
                    text("Application", CGRect(x: 278, y: top + 48, width: 90, height: 18), size: 9, bold: true, alignment: .right)
                    text("Registration", CGRect(x: 373, y: top + 48, width: 90, height: 18), size: 9, bold: true, alignment: .right)
                    text("Total Paid", CGRect(x: 468, y: top + 48, width: 82, height: 18), size: 9, bold: true, alignment: .right)
                    var rowY = top + 74
                    for (student, height) in rows {
                        rounded(CGRect(x: 52, y: rowY, width: 508, height: height - 2), color: blue.withAlphaComponent(0.05), radius: 3)
                        text(student.fullName, CGRect(x: 62, y: rowY + 6, width: 210, height: height - 26), size: 10, bold: true)
                        text("\(student.status.rawValue) • \(student.funding.rawValue)", CGRect(x: 62, y: rowY + height - 18, width: 210, height: 14), size: 8, color: muted)
                        text(payment(student.applicationPayment ?? 0), CGRect(x: 278, y: rowY + 8, width: 90, height: 24), size: 9, alignment: .right)
                        text(payment(student.registrationPayment ?? 0), CGRect(x: 373, y: rowY + 8, width: 90, height: 24), size: 9, alignment: .right)
                        text(payment(student.totalPaid), CGRect(x: 468, y: rowY + 8, width: 82, height: 24), size: 9, bold: true, alignment: .right)
                        rowY += height
                    }
                    offset += rows.count
                }
            }

            // Dedicated withdrawal roster, including students without a known intake.
            let withdrawn = StudentIntakeTable.withdrawnStudents(students)
            startPage()
            if withdrawn.isEmpty {
                let top = card("Withdrawn Students (0)", height: 78)
                text("No withdrawn students", CGRect(x: 52, y: top + 44, width: 508, height: 18), color: muted)
            } else {
                var offset = 0
                while offset < withdrawn.count {
                    if y + 100 > 738 { startPage() }
                    var rows: [(Student, CGFloat)] = []
                    var height: CGFloat = 0
                    for student in withdrawn.dropFirst(offset) {
                        let nameHeight = ceil((student.fullName as NSString).boundingRect(with: CGSize(width: 488, height: 10_000), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: UIFont.boldSystemFont(ofSize: 10)], context: nil).height)
                        let detail = "Intake: \(student.batch ?? "Unknown") • Course: \(CourseCatalogue.displayName(student.course))"
                        let detailHeight = ceil((detail as NSString).boundingRect(with: CGSize(width: 488, height: 10_000), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: UIFont.systemFont(ofSize: 9)], context: nil).height)
                        let rowHeight = max(48, nameHeight + detailHeight + 24)
                        if y + 44 + height + rowHeight > 738 { break }
                        rows.append((student, rowHeight))
                        height += rowHeight
                    }
                    let title = "Withdrawn Students (\(withdrawn.count))" + (offset > 0 ? " (continued)" : "")
                    let top = card(title, height: 44 + height)
                    var rowY = top + 40
                    for (student, rowHeight) in rows {
                        rounded(CGRect(x: 52, y: rowY, width: 508, height: rowHeight - 4), color: UIColor.systemRed.withAlphaComponent(0.08), radius: 4)
                        let nameHeight = ceil((student.fullName as NSString).boundingRect(with: CGSize(width: 488, height: 10_000), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: UIFont.boldSystemFont(ofSize: 10)], context: nil).height)
                        text(student.fullName, CGRect(x: 62, y: rowY + 6, width: 488, height: nameHeight + 2), size: 10, bold: true)
                        text("Intake: \(student.batch ?? "Unknown") • Course: \(CourseCatalogue.displayName(student.course))", CGRect(x: 62, y: rowY + nameHeight + 12, width: 488, height: rowHeight - nameHeight - 16), size: 9, color: muted)
                        rowY += rowHeight
                    }
                    offset += rows.count
                }
            }

            // Intake tables begin after the chart; headers repeat at page breaks.
            startPage()
            for group in StudentIntakeTable.groups(students.filter { $0.status != .withdrawn }) {
                let font = UIFont.systemFont(ofSize: 10)
                func rowHeight(_ student: Student) -> CGFloat {
                    let name = (student.fullName as NSString).boundingRect(with: CGSize(width: 346, height: 10_000), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil).height
                    let course = (CourseCatalogue.displayName(student.course) as NSString).boundingRect(with: CGSize(width: 126, height: 10_000), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font], context: nil).height
                    return max(32, ceil(max(name + (student.status == .withdrawn ? 34 : 18), course)) + 18)
                }
                let sectionHeight = 84 + (group.students.isEmpty ? 32 : group.students.reduce(CGFloat(0)) { $0 + rowHeight($1) })
                if sectionHeight <= 628 && y + sectionHeight > 738 { startPage() }
                var offset = 0
                repeat {
                    let minimumRow = group.students.isEmpty ? CGFloat(32) : rowHeight(group.students[offset])
                    if y + 84 + minimumRow > 738 { startPage() }
                    var rows: [(Student, CGFloat)] = []
                    var rowsHeight: CGFloat = 0
                    for student in group.students.dropFirst(offset) {
                        let height = rowHeight(student)
                        if y + 84 + rowsHeight + height > 738 { break }
                        rows.append((student, height))
                        rowsHeight += height
                    }
                    let title = "Students by Intake - \(group.intake)" + (offset > 0 ? " (continued)" : "")
                    let top = card(title, height: 84 + (group.students.isEmpty ? 32 : rowsHeight))
                    rounded(CGRect(x: 52, y: top + 42, width: 508, height: 28), color: indigo.withAlphaComponent(0.08), radius: 5)
                    text("Full Name", CGRect(x: 62, y: top + 50, width: 346, height: 16), size: 9, bold: true, color: indigo)
                    text("Course", CGRect(x: 424, y: top + 50, width: 126, height: 16), size: 9, bold: true, color: indigo)
                    var rowY = top + 74
                    if group.students.isEmpty {
                        text("No students", CGRect(x: 62, y: rowY + 9, width: 488, height: 16), color: muted)
                    }
                    for row in rows {
                        let claimColor = row.0.exGratiaClaimed ? teal : amber
                        rounded(CGRect(x: 52, y: rowY, width: 508, height: row.1), color: claimColor.withAlphaComponent(0.12), radius: 3)
                        rounded(CGRect(x: 52, y: rowY, width: 3, height: row.1), color: claimColor, radius: 1)
                        text(row.0.fullName, CGRect(x: 62, y: rowY + 9, width: 346, height: row.1 - (row.0.status == .withdrawn ? 50 : 34)), size: 10, bold: true)
                        if row.0.status == .withdrawn {
                            text("WITHDRAWN", CGRect(x: 62, y: rowY + row.1 - 39, width: 346, height: 14), size: 8, bold: true, color: .systemRed)
                        }
                        text(row.0.exGratiaClaimed ? "EX-GRATIA CLAIMED" : "EX-GRATIA NOT YET CLAIMED", CGRect(x: 62, y: rowY + row.1 - 23, width: 346, height: 14), size: 8, bold: true, color: claimColor)
                        text(CourseCatalogue.displayName(row.0.course), CGRect(x: 424, y: rowY + 9, width: 126, height: row.1 - 16), size: 10)
                        rowY += row.1
                    }
                    offset += rows.count
                } while offset < group.students.count
            }
        }
    }

    private static func grouped(_ students: [Student], by key: (Student) -> String) -> [(String, Int)] {
        Dictionary(grouping: students, by: key).map { ($0.key, $0.value.count) }.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1 }
    }

    private static func escapeCSV(_ value: String) -> String { "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\"" }
    private static func value(_ value: String?) -> String { value?.isEmpty == false ? value! : "—" }
    private static func flag(_ value: Bool) -> String { value ? "Yes" : "No" }
    private static func amount(_ value: Double?) -> String { value.map { String(format: "%.2f", $0) } ?? "0.00" }
}

// MARK: - Helpers

struct LegendItem: View {
    let color: Color
    let label: String
    
    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
            Text(label)
        }
    }
}

struct PaymentStatCard: View {
    let title: String
    let amount: Double
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("RM \(amount, specifier: "%.0f")")
                .font(.title3.weight(.bold))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    AnalyticsView()
        .environment(StudentStore())
}
