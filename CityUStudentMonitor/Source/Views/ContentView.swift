import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct ContentView: View {
    @Environment(StudentStore.self) private var store
    
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "chart.bar.fill")
                }
            
            StudentListView(category: .all)
                .tabItem {
                    Label("All Students", systemImage: "person.2.fill")
                }

            StudentListView(category: .active)
                .tabItem {
                    Label("Active Students", systemImage: "person.3.fill")
                }

            StudentListView(category: .application)
                .tabItem {
                    Label("Application", systemImage: "doc.text.fill")
                }
            
            PotentialStudentsView()
                .tabItem { Label("Potential", systemImage: "person.crop.circle.badge.clock") }

            StudentListView(category: .withdrawn)
                .tabItem {
                    Label("Withdraw", systemImage: "person.crop.circle.badge.xmark")
                }

            AnalyticsView()
                .tabItem {
                    Label("Analytics", systemImage: "chart.pie.fill")
                }
        }
        .tint(.blue)
    }
}

#Preview {
    ContentView()
        .environment(StudentStore())
}

struct PotentialStudentsView: View {
    @Environment(StudentStore.self) private var store
    @State private var searchText = ""
    @State private var draft: Student?
    @State private var deleteCandidate: Student?
    @State private var errorMessage: String?

    @State private var sort: PotentialSort = .area
    @State private var selectedArea = ""
    @State private var lastSeenPotentialRevision = 0
    @State private var showInterviewCalendar = false
    @State private var interviewDay = Date()
    @State private var showImporter = false
    @State private var importingExcel = false
    @State private var pendingExcel: Data?
    @State private var excelImportSummary = ""
    @State private var showExporter = false
    @State private var pendingImport: [Student] = []
    @State private var showImportConfirmation = false
    @State private var exportDocument = PotentialExportDocument(data: Data(), contentType: .json)

    private var records: [Student] {
        sort.sorted(PotentialMonitoring.filtered(store.potentialStudents, search: searchText, area: selectedArea,
                                                  interviewDay: showInterviewCalendar ? interviewDay : nil))
    }

    private func revealNewPotentialIfNeeded() {
        guard lastSeenPotentialRevision != store.potentialListRevision else { return }
        searchText = ""
        selectedArea = ""
        showInterviewCalendar = false
        lastSeenPotentialRevision = store.potentialListRevision
    }
    private var areaOptions: [String] {
        let options = StudentArea.options(for: store.potentialStudents)
        return selectedArea.isEmpty || options.contains(selectedArea) ? options : (options + [selectedArea]).sorted()
    }
    private var scheduledDates: some View {
        let all = PotentialMonitoring.filtered(store.potentialStudents, search: searchText, area: selectedArea)
        let days = PotentialMonitoring.interviewDays(all)
        return VStack(alignment: .leading, spacing: 8) {
            Text("Scheduled interview dates").font(.caption).foregroundStyle(.secondary)
            if days.isEmpty { Text("No dated interviews for these area and search filters.").font(.caption).foregroundStyle(.secondary) }
            ScrollView(.horizontal) {
                HStack {
                    ForEach(days, id: \.self) { day in
                        Button {
                            interviewDay = day
                        } label: {
                            VStack {
                                Text(day.formatted(date: .abbreviated, time: .omitted))
                                Text("\(PotentialMonitoring.filtered(all, interviewDay: day).count) interviews").font(.caption)
                            }
                        }
                        .buttonStyle(.bordered)
                        .tint(Calendar.current.isDate(day, inSameDayAs: interviewDay) ? .blue : .secondary)
                    }
                }
            }
        }
    }
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("\(store.potentialStudents.count) potential students. Potential records stay here even with an expected intake and are excluded from student totals. Choosing a new intake can move a record into Students; your explicit Potential selection takes priority.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Section {
                    Picker("Area", selection: $selectedArea) {
                        Text("All areas").tag("")
                        ForEach(areaOptions, id: \.self) { Text($0).tag($0) }
                    }
                    Picker("Sort by", selection: $sort) {
                        ForEach(PotentialSort.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Text("Showing \(records.count) of \(store.potentialStudents.count). Excel exports all potential students. PDF and CSV export the displayed list.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Interview calendar") {
                    Toggle("Show interviews by date", isOn: $showInterviewCalendar)
                    if showInterviewCalendar {
                        DatePicker("Interview day", selection: $interviewDay, displayedComponents: .date)
                            .datePickerStyle(.graphical)
                        scheduledDates
                        Text("Showing interviews on \(interviewDay.formatted(date: .complete, time: .omitted)). Area and search filters also apply.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Section(showInterviewCalendar ? "Interviews on selected day" : "Follow-up List") {
                    ForEach(records) { student in
                        NavigationLink {
                            StudentDetailView(student: student)
                        } label: {
                            HStack(spacing: 12) {
                                StudentAvatar(student: student, size: 48)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(student.fullName).font(.headline)
                                    Text(student.potentialStage ?? "New enquiry").font(.subheadline).foregroundStyle(.blue)
                                    Text([student.contact, student.course].compactMap { $0 }.joined(separator: " • "))
                                        .font(.caption).foregroundStyle(.secondary)
                                    if let area = student.area, !area.isEmpty {
                                        Label(area, systemImage: "mappin.and.ellipse").font(.caption).foregroundStyle(.secondary)
                                    }
                                    if let date = student.scheduledInterviewDate {
                                        Label(date.formatted(date: .abbreviated, time: .shortened), systemImage: "calendar")
                                            .font(.caption).foregroundStyle(.blue)
                                    } else if student.isInterviewStage {
                                        Text("Interview date not set").font(.caption).foregroundStyle(.orange)
                                    }
                                    FeeStatusIndicators(student: student)
                                    if let date = student.followUpDate {
                                        Text("Follow-up: \(date.formatted(date: .abbreviated, time: .omitted))")
                                            .font(.caption).foregroundStyle(Calendar.current.startOfDay(for: date) < Calendar.current.startOfDay(for: Date()) ? .red : .secondary)
                                    }
                                }
                            }
                        }
                        .swipeActions(allowsFullSwipe: false) {
                            Button("Delete", role: .destructive) { deleteCandidate = student }
                        }
                    }
                    if records.isEmpty { Text(showInterviewCalendar ? "No interviews for this date and these filters." : "No potential students found. Try another area or search, or use + to add an enquiry.").foregroundStyle(.secondary) }
                }
            }
            .onAppear { revealNewPotentialIfNeeded() }
            .onChange(of: store.potentialListRevision) { _, _ in revealNewPotentialIfNeeded() }
            .navigationTitle("Potential Students")
            .searchable(text: $searchText, prompt: "Search name, phone, course, area or stage")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button("Export Potential Report (Excel)…", systemImage: "tablecells") {
                            exportDocument = PotentialExportDocument(
                                data: ExcelRoster.workbook(students: store.potentialStudents, potentialOnly: true),
                                contentType: .excelWorkbook
                            )
                            showExporter = true
                        }
                        Button("Import Potential Report (Excel)…", systemImage: "square.and.arrow.down") {
                            importingExcel = true
                            showImporter = true
                        }
                        .disabled(store.isLoading)
                        Button("Import Potential JSON…", systemImage: "square.and.arrow.down") {
                            importingExcel = false
                            showImporter = true
                        }
                        Button("Export All Potential JSON…", systemImage: "square.and.arrow.up") {
                            do {
                                let encoder = JSONEncoder()
                                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                                exportDocument = PotentialExportDocument(data: try encoder.encode(sort.sorted(store.potentialStudents)), contentType: .json)
                                showExporter = true
                            } catch { errorMessage = error.localizedDescription }
                        }.disabled(store.potentialStudents.isEmpty)
                        Button("Export Displayed PDF…", systemImage: "doc.richtext") {
                            exportDocument = PotentialExportDocument(data: PotentialReport.pdf(records, sort: sort.rawValue), contentType: .pdf)
                            showExporter = true
                        }.disabled(records.isEmpty)
                        Button("Export Displayed CSV…", systemImage: "tablecells") {
                            exportDocument = PotentialExportDocument(data: PotentialReport.csv(records), contentType: .commaSeparatedText)
                            showExporter = true
                        }.disabled(records.isEmpty)
                    } label: { Image(systemName: "ellipsis.circle") }
                    .accessibilityLabel("Import and export potential students")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add Potential Student", systemImage: "plus") {
                        draft = Student(id: store.nextStudentID, fullName: "", status: .application,
                                        documents: DocumentsStatus(), isPotential: true, potentialStage: "New enquiry")
                    }
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: importingExcel ? [.excelWorkbook] : [.json]) { result in
                do {
                    let url = try result.get()
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    if importingExcel {
                        guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                              size <= 32 * 1024 * 1024 else {
                            throw ExcelRoster.ImportError("Choose an Excel workbook up to 32 MB.")
                        }
                        let data = try Data(contentsOf: url)
                        let plan = try ExcelRoster.planImport(data, existing: store.students, potentialOnly: true)
                        guard plan.added + plan.updated > 0 else {
                            errorMessage = "The workbook contains no potential student changes."
                            return
                        }
                        pendingExcel = data
                        excelImportSummary = "New potential students: \(plan.added)\nUpdated potential students: \(plan.updated)"
                    } else {
                        pendingImport = try StudentStore.decodePotential(Data(contentsOf: url))
                    }
                    showImportConfirmation = true
                } catch { errorMessage = error.localizedDescription }
            }
            .fileExporter(isPresented: $showExporter, document: exportDocument, contentType: exportDocument.contentType, defaultFilename: "CityU-Potential-Students") { result in
                if case .failure(let error) = result { errorMessage = error.localizedDescription }
            }
            .confirmationDialog(importingExcel ? "Apply potential student changes?" : "Import \(pendingImport.count) potential students?", isPresented: $showImportConfirmation, titleVisibility: .visible) {
                Button("Merge Potential Students") {
                    do {
                        if importingExcel, let data = pendingExcel {
                            pendingExcel = nil
                            _ = try store.importExcelRoster(data, potentialOnly: true)
                        } else {
                            try store.importPotentialStudents(pendingImport)
                            pendingImport = []
                        }
                    } catch { errorMessage = error.localizedDescription }
                }
                Button("Cancel", role: .cancel) {
                    pendingImport = []
                    pendingExcel = nil
                }
            } message: {
                Text(importingExcel ? excelImportSummary : "Matching potential record IDs and names will be updated. Other records will be added. Enrolled students will be kept. Export All Potential JSON first if you need a backup.")
            }
            .sheet(item: $draft) { student in
                StudentEditSheet(student: student) { store.addStudent($0) }
            }
            .confirmationDialog("Delete Potential Student?", isPresented: Binding(get: { deleteCandidate != nil }, set: { if !$0 { deleteCandidate = nil } })) {
                Button("Delete", role: .destructive) {
                    if let student = deleteCandidate, !store.deleteStudent(withID: student.id) { errorMessage = store.errorMessage }
                    deleteCandidate = nil
                }
                Button("Cancel", role: .cancel) { deleteCandidate = nil }
            } message: { Text("This permanently removes the enquiry from this device.") }
            .alert("Potential Students", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: { Text(errorMessage ?? "") }
        }
    }
}

struct IntakeMonthPicker: View {
    @Binding var batch: String
    private var normalized: String { IntakeMonth.key(batch) }
    private var year: Int { Int(normalized.prefix(4)) ?? Calendar.current.component(.year, from: Date()) }
    private var month: Int { Int(normalized.suffix(2)) ?? 1 }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Intake month", isOn: Binding(get: { !batch.isEmpty }, set: { enabled in
                batch = enabled ? String(format: "%04d%02d", Calendar.current.component(.year, from: Date()), Calendar.current.component(.month, from: Date())) : ""
            }))
            if !batch.isEmpty {
                if !IntakeMonth.isValid(normalized) {
                    Text("Saved intake: \(batch). Choose a month and year to standardise it.").font(.caption).foregroundStyle(.secondary)
                }
                Picker("Month", selection: Binding(get: { month }, set: { batch = String(format: "%04d%02d", year, $0) })) {
                    ForEach(1...12, id: \.self) { value in
                        Text(IntakeMonth.label(String(format: "2000%02d", value)).replacingOccurrences(of: " 2000", with: "")).tag(value)
                    }
                }
                Picker("Year", selection: Binding(get: { year }, set: { batch = String(format: "%04d%02d", $0, (1...12).contains(month) ? month : 1) })) {
                    ForEach(Array(Set(Array(2000...2100) + [year])).sorted(), id: \.self) { Text(String($0)).tag($0) }
                }
            }
        }
    }
}

struct PotentialExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .pdf, .commaSeparatedText, .excelWorkbook] }
    var data: Data
    var contentType: UTType
    init(data: Data, contentType: UTType) { self.data = data; self.contentType = contentType }
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
        contentType = configuration.contentType
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct StudentAreaPicker: View {
    @Binding var area: String
    @State private var custom = false
    private var selection: Binding<String> {
        Binding(get: {
            custom || (!area.isEmpty && !StudentArea.sabah.contains(area)) ? "__custom__" : area
        }, set: { value in
            if value == "__custom__" { custom = true; if StudentArea.sabah.contains(area) { area = "" } }
            else { custom = false; area = value }
        })
    }
    var body: some View {
        Picker("Area", selection: selection) {
            Text("Not specified").tag("")
            ForEach(StudentArea.sabah, id: \.self) { Text($0).tag($0) }
            Text("Other / enter manually").tag("__custom__")
        }
        if selection.wrappedValue == "__custom__" {
            TextField("Area, e.g. Labuan or Kuching, Sarawak", text: $area)
                .textInputAutocapitalization(.words)
        }
    }
}

enum PotentialReport {
    static func csv(_ students: [Student]) -> Data {
        func quote(_ text: String) -> String {
            // Prevent spreadsheet formula evaluation while retaining readable text.
            let safe = ["=", "+", "-", "@", "\t", "\r"].contains { text.hasPrefix($0) } ? "'" + text : text
            return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        let header = ["Name", "Phone", "Email", "Course", "Campus", "Expected Intake", "Stage", "Follow-up Date", "Application Fee Status", "Registration Fee Status", "Notes", "Funding", "Area", "Interview Date (ISO 8601)"]
        let rows = students.map { s in
            [s.fullName, s.contact ?? "", s.email ?? "", s.courseDisplay, s.campus ?? "", IntakeMonth.label(s.batch), s.potentialStage ?? "New enquiry", s.followUpDate.map { $0.formatted(.iso8601.year().month().day().dateSeparator(.dash)) } ?? "", s.applicationFeeStatus.rawValue, s.registrationFeeStatus.rawValue, s.notes ?? "", s.funding.rawValue, s.area ?? "", s.interviewDate.map { $0.ISO8601Format() } ?? ""]
        }
        return Data(("\u{FEFF}" + ([header] + rows).map { $0.map(quote).joined(separator: ",") }.joined(separator: "\r\n")).utf8)
    }

    static func pdf(_ students: [Student], sort: String) -> Data {
        let bounds = CGRect(x: 0, y: 0, width: 595, height: 842)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)
        return renderer.pdfData { context in
            var y: CGFloat = 0
            var page = 0
            let width: CGFloat = 515
            func newPage() {
                context.beginPage(); page += 1; y = 44
                ("CityU | Potential Students" as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 19), .foregroundColor: UIColor.black])
                y += 30
                ("\(students.count) records • \(sort)" as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: [.font: UIFont.systemFont(ofSize: 10), .foregroundColor: UIColor.darkGray])
                y += 22
                ("Prepared \(Date.now.formatted(date: .abbreviated, time: .shortened)) • Page \(page)" as NSString).draw(at: CGPoint(x: 40, y: 800), withAttributes: [.font: UIFont.systemFont(ofSize: 9), .foregroundColor: UIColor.darkGray])
            }
            // Draw by wrapped line, permitting notes of any length to continue
            // onto another page rather than clipping a fixed-height row.
            func paragraph(_ text: String, bold: Bool = false) {
                let font = bold ? UIFont.boldSystemFont(ofSize: 12) : UIFont.systemFont(ofSize: 11)
                let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black]
                let storage = NSTextStorage(string: text, attributes: attributes)
                let manager = NSLayoutManager()
                let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
                container.lineFragmentPadding = 0
                manager.addTextContainer(container); storage.addLayoutManager(manager)
                manager.ensureLayout(for: container)
                var index = 0
                while index < manager.numberOfGlyphs {
                    var range = NSRange()
                    let rect = manager.lineFragmentRect(forGlyphAt: index, effectiveRange: &range)
                    let height = max(15, rect.height + 2)
                    if y + height > 777 { newPage() }
                    let characters = manager.characterRange(forGlyphRange: range, actualGlyphRange: nil)
                    let line = (text as NSString).substring(with: characters).trimmingCharacters(in: .newlines)
                    (line as NSString).draw(in: CGRect(x: 40, y: y, width: width, height: height), withAttributes: attributes)
                    y += height
                    index = NSMaxRange(range)
                }
                y += 3
            }
            newPage()
            for (index, s) in students.enumerated() {
                if y > 660 { newPage() }
                paragraph("\(index + 1). \(s.fullName)", bold: true)
                paragraph("Phone: \(s.contact ?? "—") | Email: \(s.email ?? "—")")
                paragraph("Course: \(s.courseDisplay) | Campus: \(s.campusDisplay) | Intake: \(IntakeMonth.label(s.batch))")
                paragraph("Stage: \(s.potentialStage ?? "New enquiry") | Follow-up: \(s.followUpDate.map { $0.formatted(date: .abbreviated, time: .omitted) } ?? "Not set")")
                paragraph("Application fee: \(s.applicationFeeStatus.rawValue) | Registration fee: \(s.registrationFeeStatus.rawValue)")
                paragraph("Funding: \(s.funding.rawValue)")
                paragraph("Area: \(s.area ?? "Not specified") | Interview: \(s.interviewDate.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Not set")")
                if let notes = s.notes, !notes.isEmpty { paragraph("Notes: " + notes) }
                y += 12
            }
        }
    }
}
