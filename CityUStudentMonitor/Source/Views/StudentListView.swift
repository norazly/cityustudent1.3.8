import SwiftUI
import UniformTypeIdentifiers

enum StudentListCategory {
    case all
    case active
    case application
    case withdrawn

    var title: String {
        switch self {
        case .all: "All Students"
        case .active: "Active Students"
        case .application: "Application"
        case .withdrawn: "Withdraw"
        }
    }

    var emptyMessage: String {
        switch self {
        case .all: "No student data loaded."
        case .active: "There are no active students matching this view."
        case .application: "There are no application records matching this view."
        case .withdrawn: "There are no withdrawn students matching this view."
        }
    }

    func includes(_ student: Student) -> Bool {
        switch self {
        case .all: !student.isPotential
        case .active: student.status == .active
        case .application: student.status == .application || student.status == .abr
        case .withdrawn: student.status == .withdrawn
        }
    }
}

struct StudentListView: View {
    @Environment(StudentStore.self) private var store
    private let category: StudentListCategory
    @State private var presentedSheet: StudentListSheet?
    @State private var showImporter = false
    @State private var showExporter = false
    @State private var showDataAlert = false
    @State private var dataAlertMessage = ""
    @State private var pendingFullImport: [Student] = []
    @State private var showFullImportConfirmation = false
    @State private var studentPendingDeletion: Student?
    @State private var showDeleteConfirmation = false
    @State private var exportDocument = StudentDataDocument(data: Data())

    init(category: StudentListCategory = .all) {
        self.category = category
    }

    private var displayedStudents: [Student] {
        store.filteredStudents.filter(category.includes)
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Search + Filter bar
                searchAndFilterBar
                
                // Active filters chips
                if store.hasActiveFilters {
                    activeFiltersBar
                }
                
                // List
                if displayedStudents.isEmpty && !store.isLoading {
                    emptyState
                } else {
                    List {
                        ForEach(displayedStudents) { student in
                            NavigationLink {
                                StudentDetailView(student: student)
                            } label: {
                                StudentRow(student: student)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    requestDelete(student)
                                }
                            }
                            .contextMenu {
                                Button("Delete Student", systemImage: "trash", role: .destructive) {
                                    requestDelete(student)
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(category.title)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button("Course Catalogue", systemImage: "book.closed") { presentedSheet = .catalogue }
                        Button("Import Full Backup (JSON)…", systemImage: "square.and.arrow.down") {
                            showImporter = true
                        }
                        Button("Export All Student Data (JSON)…", systemImage: "square.and.arrow.up") {
                            do {
                                exportDocument = StudentDataDocument(data: try store.exportStudents())
                                showExporter = true
                            } catch {
                                showDataError(error)
                            }
                        }
                        .disabled(store.students.isEmpty)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("Full student data backup and restore")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Sort Students", selection: Binding(
                            get: { store.studentSortOption },
                            set: { store.studentSortOption = $0 }
                        )) {
                            ForEach(StudentSortOption.allCases) { option in
                                Text(option.title).tag(option)
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }
                    .accessibilityLabel("Sort students")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        presentedSheet = .filters
                    } label: {
                        Image(systemName: store.hasActiveFilters ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                    }
                }
            }
            .sheet(item: $presentedSheet) { sheet in
                switch sheet {
                case .catalogue:
                    NavigationStack {
                        CourseCatalogueView()
                            .toolbar {
                                ToolbarItem(placement: .topBarTrailing) {
                                    Button("Done") { presentedSheet = nil }
                                }
                            }
                    }
                case .filters:
                    FilterSheet()
                case .addStudent(let draft):
                    StudentEditSheet(student: draft) { newStudent in
                        let error = store.addStudent(newStudent)
                        if error == nil { presentedSheet = nil }
                        return error
                    }
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
                do {
                    guard let url = try result.get().first else { return }
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    pendingFullImport = try StudentStore.decodeStudents(from: Data(contentsOf: url))
                    showFullImportConfirmation = true
                } catch {
                    showDataError(error)
                }
            }
            .fileExporter(isPresented: $showExporter, document: exportDocument, contentType: .json, defaultFilename: "students-and-potential") { result in
                if case .failure(let error) = result {
                    showDataError(error)
                }
            }
            .alert("Student Data", isPresented: $showDataAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(dataAlertMessage)
            }
            .confirmationDialog("Replace All Student Data?", isPresented: $showFullImportConfirmation, titleVisibility: .visible) {
                Button("Replace All Student Data", role: .destructive) {
                    do {
                        try store.replaceAllStudents(with: pendingFullImport)
                        dataAlertMessage = "Restored \(store.totalStudents) students and \(store.potentialStudents.count) potential students."
                        showDataAlert = true
                    } catch {
                        showDataError(error)
                    }
                    pendingFullImport = []
                }
                Button("Cancel", role: .cancel) { pendingFullImport = [] }
            } message: {
                Text("This backup contains \(pendingFullImport.count) records, including active, application, withdrawn, and potential students. Importing replaces every student record currently saved on this device. Export a backup first if you may need the current data.")
            }
            .confirmationDialog("Delete Student?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
                if let student = studentPendingDeletion {
                    Button("Delete \(student.fullName)", systemImage: "trash", role: .destructive) {
                        if !store.deleteStudent(withID: student.id) {
                            dataAlertMessage = store.errorMessage ?? "Could not delete student."
                            showDataAlert = true
                        }
                        studentPendingDeletion = nil
                    }
                }
                Button("Cancel", role: .cancel) {
                    studentPendingDeletion = nil
                }
            } message: {
                Text("This permanently removes the student's record from this device.")
            }
        }
    }

    private func requestDelete(_ student: Student) {
        studentPendingDeletion = student
        showDeleteConfirmation = true
    }

    private func showDataError(_ error: Error) {
        dataAlertMessage = error.localizedDescription
        showDataAlert = true
    }
    
    // MARK: - Search Bar
    private var searchAndFilterBar: some View {
        HStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search name, ID, MyKad...", text: Binding(
                    get: { store.searchText },
                    set: { store.searchText = $0 }
                ))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                
                if !store.searchText.isEmpty {
                    Button {
                        store.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(10)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            Button {
                startAddingStudent()
            } label: {
                Label("Add Student", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private func startAddingStudent() {
        let draft = Student(
            id: store.nextStudentID,
            fullName: "",
            studentID: nil,
            myKad: nil,
            email: nil,
            contact: nil,
            course: nil,
            campus: nil,
            status: .application,
            applicationPayment: nil,
            registrationPayment: nil,
            documents: DocumentsStatus(),
            notes: nil,
            batch: nil
        )
        presentedSheet = .addStudent(draft)
    }
    
    // MARK: - Active Filters
    private var activeFiltersBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if store.hasActiveFilters {
                    Button {
                        store.clearAllFilters()
                    } label: {
                        Text("Clear All")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.red.opacity(0.15))
                            .foregroundStyle(.red)
                            .clipShape(Capsule())
                    }
                }
                
                ForEach(Array(store.selectedStatuses), id: \.self) { status in
                    FilterChip(text: status.displayName, color: status.color) {
                        store.selectedStatuses.remove(status)
                    }
                }
                
                ForEach(Array(store.selectedCampuses), id: \.self) { campus in
                    FilterChip(text: campus, color: .blue) {
                        store.selectedCampuses.remove(campus)
                    }
                }
                
                ForEach(CourseCatalogue.columns.filter { store.selectedCourseGroups.contains($0) }, id: \.self) { group in
                    FilterChip(text: group, color: .purple) {
                        store.selectedCourseGroups.remove(group)
                    }
                }

                ForEach(Array(store.selectedCourses), id: \.self) { course in
                    FilterChip(text: CourseCatalogue.displayName(course), color: .indigo) {
                        store.selectedCourses.remove(course)
                    }
                }
                
                ForEach(Array(store.selectedBatches), id: \.self) { batch in
                    FilterChip(text: batch, color: .teal) {
                        store.selectedBatches.remove(batch)
                    }
                }
                
                if store.showOnlyIncompleteDocs {
                    FilterChip(text: "Incomplete Docs", color: .orange) {
                        store.showOnlyIncompleteDocs = false
                    }
                }
                
                if store.showOnlyPendingPayments {
                    FilterChip(text: "Pending Payment", color: .purple) {
                        store.showOnlyPendingPayments = false
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
    }
    
    // MARK: - Empty State
    private var emptyState: some View {
        ContentUnavailableView {
            Label("No Students Found", systemImage: "person.slash")
        } description: {
            Text(store.hasActiveFilters ? "Try adjusting your filters or search." : category.emptyMessage)
        } actions: {
            if store.hasActiveFilters {
                Button("Clear Filters") {
                    store.clearAllFilters()
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }
}

private enum StudentListSheet: Identifiable {
    case catalogue
    case filters
    case addStudent(Student)

    var id: String {
        switch self {
        case .catalogue: "catalogue"
        case .filters: "filters"
        case .addStudent(let student): "add-\(student.id)"
        }
    }
}

private struct StudentDataDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

// MARK: - Filter Chip
struct FilterChip: View {
    let text: String
    let color: Color
    let onRemove: () -> Void
    
    var body: some View {
        HStack(spacing: 4) {
            Text(text)
                .font(.caption.weight(.medium))
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color.opacity(0.15))
        .foregroundStyle(color)
        .clipShape(Capsule())
    }
}

#Preview {
    StudentListView()
        .environment(StudentStore())
}
