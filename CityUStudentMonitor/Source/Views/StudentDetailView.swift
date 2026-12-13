import SwiftUI
import PhotosUI
import ImageIO
import UniformTypeIdentifiers
import UIKit

struct StudentDetailView: View {
    @Environment(StudentStore.self) private var store
    @State private var student: Student
    @State private var showEditSheet = false
    @State private var showFeeReminder = false
    @State private var copiedFeeReminder = false
    
    init(student: Student) {
        _student = State(initialValue: student)
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Header
                headerSection
                
                // Quick Actions
                quickActionsSection
                
                // Personal Info
                infoSection
                
                if student.isPotential {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Potential Student").font(.headline)
                        Text(student.potentialStage ?? "New enquiry")
                        if let date = student.followUpDate { Text("Follow-up: \(date.formatted(date: .abbreviated, time: .omitted))") }
                        Text("Excluded from student totals and reports.").font(.footnote).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding()
                }
                if !student.isPotential {
                    VStack(alignment: .leading) {
                        SectionHeader(title: "Ex-gratia")
                        Toggle("Ex-gratia claimed", isOn: $student.exGratiaClaimed)
                    }.padding().background(Color(.secondarySystemGroupedBackground)).clipShape(RoundedRectangle(cornerRadius: 12))
                }
                // Payments
                paymentsSection
                
                // Documents
                documentsSection
                
                // Notes
                notesSection
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(student.fullName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit", systemImage: "pencil") {
                    beginEditing()
                }
            }
        }
        .onChange(of: student) { _, newValue in
            store.updateStudent(newValue)
        }
        .sheet(isPresented: $showEditSheet) {
            studentEditSheet
        }
    }

    private func beginEditing() {
        showEditSheet = true
    }
    
    // MARK: - Header
    private var headerSection: some View {
        VStack(spacing: 16) {
            // Avatar
            Button(action: beginEditing) {
                StudentAvatar(student: student, size: 90)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(student.profilePhoto == nil ? "Add profile photo" : "Change profile photo")
            
            VStack(spacing: 6) {
                Text(student.fullName)
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                
                StatusBadge(status: student.status)
                
                if let studentID = student.studentID {
                    Text(studentID)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
    
    // MARK: - Quick Actions
    private var quickActionsSection: some View {
        HStack(spacing: 12) {
            if let contact = student.contact, !contact.isEmpty {
                ActionButton(title: "Call", icon: "phone.fill", color: .green) {
                    let cleaned = contact.replacingOccurrences(of: "-", with: "")
                        .replacingOccurrences(of: " ", with: "")
                    if let url = URL(string: "tel://\(cleaned)") {
                        UIApplication.shared.open(url)
                    }
                }
                
                ActionButton(title: "WhatsApp", icon: "message.fill", color: .green) {
                    copiedFeeReminder = false
                    showFeeReminder = true
                }
                .sheet(isPresented: $showFeeReminder) {
                    feeReminderSheet(contact: contact)
                }
            }
            
            if let email = student.email, !email.isEmpty {
                ActionButton(title: "Email", icon: "envelope.fill", color: .blue) {
                    if let url = URL(string: "mailto:\(email)") {
                        UIApplication.shared.open(url)
                    }
                }
            }
        }
    }
    
    // MARK: - Info Section
    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: "Personal & Academic")
            
            VStack(spacing: 0) {
                InfoRow(label: "Student ID No.", value: student.studentID)
                Divider().padding(.leading, 16)
                InfoRow(label: "MyKad", value: student.myKad)
                Divider().padding(.leading, 16)
                InfoRow(label: "Email", value: student.email)
                Divider().padding(.leading, 16)
                InfoRow(label: "Contact", value: student.contact)
                Divider().padding(.leading, 16)
                InfoRow(label: "Course", value: student.course.map { CourseCatalogue.displayName($0) })
                Divider().padding(.leading, 16)
                InfoRow(label: "Area", value: student.area)
                Divider()
                InfoRow(label: "Interview", value: student.interviewDate.map { $0.formatted(date: .abbreviated, time: .shortened) })
                Divider()
                InfoRow(label: "Campus", value: student.campus)
                Divider().padding(.leading, 16)
                InfoRow(label: "Intake Month", value: IntakeMonth.label(student.batch))
                Divider().padding(.leading, 16)
                InfoRow(label: "Funding", value: student.funding.rawValue)
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
    
    // MARK: - Payments
    private var paymentsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: "Payments")
            
            VStack(spacing: 16) {
                FeeStatusIndicators(student: student).frame(maxWidth: .infinity, alignment: .leading)
                PaymentRow(
                    title: "Application Payment",
                    amount: student.applicationPayment,
                    isPending: student.hasPendingApplicationPayment
                )
                
                PaymentRow(
                    title: "Registration Payment",
                    amount: student.registrationPayment,
                    isPending: student.hasPendingRegistrationPayment
                )

                if let balance = student.applicationBalance {
                    balanceRow(title: "Application Fee Balance", amount: balance)
                }

                if let balance = student.registrationBalance {
                    balanceRow(title: "Registration Fee Balance", amount: balance)
                }
                
                Divider()
                
                HStack {
                    Text("Total Paid")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Text("RM \(student.totalPaid, specifier: "%.0f")")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                }

                if let totalBalance = totalOutstandingBalance {
                    HStack {
                        Text("Total Outstanding")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("RM \(totalBalance, specifier: "%.2f")")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(totalBalance > 0 ? .orange : .green)
                    }
                }
            }
            .padding()
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    private func feeReminderSheet(contact: String) -> some View {
        let message = student.feeReminderMessage
        return NavigationStack {
            Form {
                Section {
                    Text(message)
                        .textSelection(.enabled)
                }
                Section {
                    Button("Buka WhatsApp", systemImage: "message") {
                        openWhatsApp(contact: contact, message: message)
                    }
                    Button(copiedFeeReminder ? "Mesej disalin" : "Salin mesej", systemImage: copiedFeeReminder ? "checkmark" : "doc.on.doc") {
                        UIPasteboard.general.string = message
                        copiedFeeReminder = true
                    }
                }
            }
            .navigationTitle("Peringatan Yuran")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Tutup") { showFeeReminder = false }
                }
            }
        }
    }

    private func openWhatsApp(contact: String, message: String) {
        var number = contact.filter { "0123456789".contains($0) }
        if number.hasPrefix("00") {
            number = String(number.dropFirst(2))
        } else if number.hasPrefix("0") {
            number = "60" + number.dropFirst()
        }
        guard !number.isEmpty else { return }

        var appLink = URLComponents()
        appLink.scheme = "whatsapp"
        appLink.host = "send"
        appLink.queryItems = [
            URLQueryItem(name: "phone", value: number),
            URLQueryItem(name: "text", value: message)
        ]
        var webLink = URLComponents()
        webLink.scheme = "https"
        webLink.host = "wa.me"
        webLink.path = "/\(number)"
        webLink.queryItems = [URLQueryItem(name: "text", value: message)]
        appLink.percentEncodedQuery = appLink.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        webLink.percentEncodedQuery = webLink.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let appURL = appLink.url, let webURL = webLink.url else { return }
        UIApplication.shared.open(appURL) { opened in
            if !opened { UIApplication.shared.open(webURL) }
        }
    }

    private var totalOutstandingBalance: Double? {
        guard student.applicationBalance != nil || student.registrationBalance != nil else { return nil }
        return (student.applicationBalance ?? 0) + (student.registrationBalance ?? 0)
    }

    private func balanceRow(title: String, amount: Double) -> some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.medium))
            Spacer()
            Text("RM \(amount, specifier: "%.2f")")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(amount > 0 ? .orange : .green)
        }
    }
    
    // MARK: - Documents
    private var documentsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                SectionHeader(title: "CMS Documents")
                Spacer()
                Text("\(student.documents.completedCount)/6")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(student.documents.isComplete ? .green : .orange)
            }
            
            // Progress bar
            ProgressView(value: student.documents.progress)
                .tint(student.documents.isComplete ? .green : .orange)
                .padding(.bottom, 12)
            
            VStack(spacing: 0) {
                ForEach(student.documents.items, id: \.key) { item in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            student.documents.toggle(item.key)
                        }
                    } label: {
                        HStack {
                            Image(systemName: item.value ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(item.value ? .green : .secondary)
                            
                            Text(item.label)
                                .foregroundStyle(.primary)
                            
                            Spacer()
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    
                    if item.key != "offerLetter" {
                        Divider().padding(.leading, 52)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
    
    // MARK: - Notes
    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: "Notes / Remarks")
            
            Text(student.notes?.isEmpty == false ? student.notes! : "No notes yet")
                .font(.body)
                .foregroundStyle(student.notes?.isEmpty == false ? .primary : .secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
    
    private var studentEditSheet: some View {
        StudentEditSheet(student: student) { updatedStudent in
            if let error = store.updateStudent(updatedStudent) {
                return error
            }
            student = updatedStudent
            return nil
        }
    }
}

struct StudentEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var student: Student
    @State private var explicitlyKeepPotential = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var showPhotoImporter = false
    @State private var applicationPaymentText: String
    @State private var registrationPaymentText: String
    @State private var applicationFeeText: String
    @State private var registrationFeeText: String
    @State private var saveErrorMessage: String?
    let onSave: (Student) -> String?

    init(student: Student, onSave: @escaping (Student) -> String?) {
        _student = State(initialValue: student)
        _applicationPaymentText = State(initialValue: student.applicationPayment.map { String($0) } ?? "")
        _registrationPaymentText = State(initialValue: student.registrationPayment.map { String($0) } ?? "")
        _applicationFeeText = State(initialValue: student.applicationFee.map { String($0) } ?? "")
        _registrationFeeText = State(initialValue: student.registrationFee.map { String($0) } ?? "")
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Profile Picture") {
                    HStack(spacing: 16) {
                        StudentAvatar(student: student, size: 64)
                        PhotosPicker(selection: $selectedPhoto, matching: .images) {
                            Label(student.profilePhoto == nil ? "Add Picture" : "Change Picture", systemImage: "photo")
                        }
                        .disabled(isLoadingPhoto)
                        if isLoadingPhoto { ProgressView() }
                    }
                    Button("Choose Image File", systemImage: "folder") {
                        showPhotoImporter = true
                    }
                    .disabled(isLoadingPhoto)
                    if student.profilePhoto != nil {
                        Button("Remove Picture", role: .destructive) {
                            student.profilePhoto = nil
                            selectedPhoto = nil
                        }
                        .disabled(isLoadingPhoto)
                    }
                }
                Section("Monitoring") {
                    Toggle("Potential student", isOn: Binding(get: { student.isPotential }, set: { value in
                        student.isPotential = value
                        explicitlyKeepPotential = value
                    }))
                    Text(student.isPotential ? "This record appears under Potential Students and is excluded from all student totals and reports." : "This record is included in student totals. Enable Potential student for an enquiry that has not enrolled.")
                        .font(.footnote).foregroundStyle(.secondary)
                    if student.isPotential {
                        Picker("Follow-up stage", selection: Binding(get: { student.isInterviewStage ? "Interview scheduled" : student.potentialStage ?? "New enquiry" }, set: { student.selectPotentialStage($0) })) {
                            ForEach(["New enquiry", "Contacted", "Interview scheduled", "Awaiting documents", "Ready to enrol", "Not interested"], id: \.self) { Text($0 == "Interview scheduled" ? "Interview" : $0).tag($0) }
                        }
                        if student.isInterviewStage {
                            if student.interviewDate != nil {
                                DatePicker("Interview date and time", selection: Binding(get: { student.interviewDate ?? Date() }, set: { student.interviewDate = $0 }), displayedComponents: [.date, .hourAndMinute])
                                    .datePickerStyle(.graphical)
                                Text("Interview times use your device time zone: \(TimeZone.current.identifier).")
                                    .font(.caption).foregroundStyle(.secondary)
                            } else {
                                Button("Set interview date and time") { student.interviewDate = Date() }
                                Text("Choose a date to include this interview in the calendar.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        Toggle("Schedule follow-up", isOn: Binding(get: { student.followUpDate != nil }, set: { student.followUpDate = $0 ? Date() : nil }))
                        if student.followUpDate != nil {
                            DatePicker("Follow-up date", selection: Binding(get: { student.followUpDate ?? Date() }, set: { student.followUpDate = $0 }), displayedComponents: .date)
                        }
                        Text("Choosing a new intake can move this record into Students. Keep Potential student enabled if this is still an enquiry.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section("Personal & Academic") {
                    TextField("Full name", text: $student.fullName)
                    TextField("Student ID No.", text: optionalText(\.studentID))
                    TextField("MyKad", text: optionalText(\.myKad))
                    TextField("Email", text: optionalText(\.email))
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                    TextField("Contact", text: optionalText(\.contact))
                        .keyboardType(.phonePad)
                    NavigationLink {
                        CourseCatalogueView(currentCourse: student.course) { student.course = $0 }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Course")
                            Text(student.courseDisplay)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    StudentAreaPicker(area: optionalText(\.area))
                    TextField("Campus", text: optionalText(\.campus))
                    IntakeMonthPicker(batch: Binding(get: { student.batch ?? "" }, set: { student.selectIntake($0, keepingPotential: explicitlyKeepPotential) }))
                    Text("Choosing a new intake moves an enquiry into Students unless you explicitly keep Potential student enabled. An existing intake does not override your Potential selection.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Picker("Status", selection: $student.status) {
                        ForEach(StudentStatus.allCases) { status in
                            Text(status.displayName).tag(status)
                        }
                    }
                }

                Section("Study Funding") {
                    Picker("Funding", selection: $student.funding) {
                        ForEach(StudentFunding.allCases) { funding in
                            Text(funding.rawValue).tag(funding)
                        }
                    }
                }
                Section("Payments (RM)") {
                    TextField("Total application fee", text: $applicationFeeText)
                        .keyboardType(.decimalPad)
                    TextField("Total registration fee", text: $registrationFeeText)
                        .keyboardType(.decimalPad)
                    TextField("Application payment", text: $applicationPaymentText)
                        .keyboardType(.decimalPad)
                    TextField("Registration payment", text: $registrationPaymentText)
                        .keyboardType(.decimalPad)
                    if applicationFeeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Toggle("Application fee fully paid (confirmed)", isOn: $student.applicationFeeCompleted)
                    }
                    if registrationFeeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Toggle("Registration fee fully paid (confirmed)", isOn: $student.registrationFeeCompleted)
                    }
                    Text("When a total fee is entered, completion is calculated from the amount paid. Without a total, confirm completion only after checking payment. A payment alone does not confirm completion.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Text("Leave blank when unpaid. Enter 0 to record zero paid.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if !student.isPotential {
                    Section("Ex-gratia") { Toggle("Ex-gratia claimed", isOn: $student.exGratiaClaimed) }
                }
                Section("CMS Documents") {
                    ForEach(student.documents.items, id: \.key) { item in
                        Toggle(item.label, isOn: documentBinding(for: item.key))
                    }
                }

                Section("Notes / Remarks") {
                    TextEditor(text: Binding(
                        get: { student.notes ?? "" },
                        set: { student.notes = $0.isEmpty ? nil : $0 }
                    ))
                    .frame(minHeight: 120)
                }
            }
            .navigationTitle(student.isPotential ? "Potential Student Info" : "Student Info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        student.applicationFee = paymentAmount(from: applicationFeeText)
                        student.registrationFee = paymentAmount(from: registrationFeeText)
                        student.applicationPayment = paymentAmount(from: applicationPaymentText)
                        student.registrationPayment = paymentAmount(from: registrationPaymentText)
                        student.area = student.area?.trimmingCharacters(in: .whitespacesAndNewlines)
                        if student.area?.isEmpty == true { student.area = nil }
                        let savedStudent = student
                        if let error = onSave(savedStudent) {
                            saveErrorMessage = error
                        } else {
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(student.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoadingPhoto || !isValidPayment(applicationFeeText) || !isValidPayment(registrationFeeText) || !isValidPayment(applicationPaymentText) || !isValidPayment(registrationPaymentText))
                }
            }
        }
        .fileImporter(isPresented: $showPhotoImporter, allowedContentTypes: [.image]) { result in
            do {
                let url = try result.get()
                let hasAccess = url.startAccessingSecurityScopedResource()
                defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
                applyProfilePhoto(from: CGImageSourceCreateWithURL(url as CFURL, nil))
            } catch {
                saveErrorMessage = "Could not open the selected photo: \(error.localizedDescription)"
            }
        }
        .task(id: selectedPhoto) {
            guard let selectedPhoto else { return }
            isLoadingPhoto = true
            defer {
                self.selectedPhoto = nil
                isLoadingPhoto = false
            }
            do {
                let data = try await selectedPhoto.loadTransferable(type: Data.self)
                try Task.checkCancellation()
                let source = data.flatMap { CGImageSourceCreateWithData($0 as CFData, nil) }
                applyProfilePhoto(from: source)
            } catch is CancellationError { }
            catch { saveErrorMessage = "Could not load photo: \(error.localizedDescription)" }
        }
        .presentationDetents([.large])
        .alert("Could Not Save Student", isPresented: Binding(
            get: { saveErrorMessage != nil },
            set: { if !$0 { saveErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { saveErrorMessage = nil }
        } message: {
            Text(saveErrorMessage ?? "")
        }
    }

    private func applyProfilePhoto(from source: CGImageSource?) {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 640
        ]
        guard let source,
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let jpeg = UIImage(cgImage: thumbnail).jpegData(compressionQuality: 0.8) else {
            saveErrorMessage = "Could not read this image. Please choose another photo."
            return
        }
        student.profilePhoto = jpeg
    }

    private func optionalText(_ keyPath: WritableKeyPath<Student, String?>) -> Binding<String> {
        Binding(
            get: { student[keyPath: keyPath] ?? "" },
            set: { student[keyPath: keyPath] = $0.isEmpty ? nil : $0 }
        )
    }

    private func documentBinding(for key: String) -> Binding<Bool> {
        Binding(
            get: { student.documents.items.first(where: { $0.key == key })?.value ?? false },
            set: { isComplete in
                if documentBindingValue(for: key) != isComplete {
                    student.documents.toggle(key)
                }
            }
        )
    }

    private func documentBindingValue(for key: String) -> Bool {
        student.documents.items.first(where: { $0.key == key })?.value ?? false
    }

    private func isValidPayment(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        guard let amount = Double(trimmed) else { return false }
        return amount.isFinite && amount >= 0
    }

    private func paymentAmount(from value: String) -> Double? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : Double(trimmed)
    }
}

// MARK: - Supporting Components

struct SectionHeader: View {
    let title: String
    
    var body: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .padding(.bottom, 8)
            .padding(.leading, 4)
    }
}

struct InfoRow: View {
    let label: String
    let value: String?
    
    var body: some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value ?? "—")
                .foregroundStyle(.primary)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

struct PaymentRow: View {
    let title: String
    let amount: Double?
    let isPending: Bool
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                
                if isPending {
                    Text("Pending")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            
            Spacer()
            
            if let amount {
                Text("RM \(amount, specifier: "%.0f")")
                    .font(.body.weight(.semibold))
            } else {
                Text("—")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct ActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title3)
                Text(title)
                    .font(.caption)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(color.opacity(0.12))
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack {
        StudentDetailView(student: Student(
            id: 1,
            fullName: "VISHALLAN BIN MOHAMAD VINOD",
            studentID: "202601010540",
            myKad: "050827-10-1869",
            email: "vishallan2708@gmail.com",
            contact: "018-7022708",
            course: "BCSCS",
            campus: "CityU",
            status: .active,
            applicationPayment: 200,
            registrationPayment: 300,
            documents: DocumentsStatus(
                applicationForm: true, myKad: true, academicResult: true,
                addendum: true, photo: true, offerLetter: true
            ),
            notes: "CMSPJ",
            batch: "202601"
        ))
    }
    .environment(StudentStore())
}


struct CourseCatalogueView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var customCourse: String
    let currentCourse: String?
    let onSelect: ((String?) -> Void)?

    init(currentCourse: String? = nil, onSelect: ((String?) -> Void)? = nil) {
        self.currentCourse = currentCourse
        self.onSelect = onSelect
        _customCourse = State(initialValue: currentCourse ?? "")
    }

    var body: some View {
        ScrollView {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(CourseCatalogue.columns, id: \.self) { group in
                        VStack(alignment: .leading, spacing: 16) {
                            Text(group).font(.headline)
                            let courses = CourseCatalogue.courses(in: group).filter {
                                (search.isEmpty || ($0.displayName + " " + $0.name + " " + $0.campuses + " " + $0.aliases.joined(separator: " ")).localizedCaseInsensitiveContains(search))
                            }
                            ForEach(courses) { course in
                                if let onSelect {
                                    Button {
                                        onSelect(course.id)
                                        dismiss()
                                    } label: {
                                        HStack {
                                            courseLabel(course)
                                            Spacer()
                                            if CourseCatalogue.match(currentCourse)?.id == course.id {
                                                Image(systemName: "checkmark").foregroundStyle(.tint)
                                            }
                                        }
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    courseLabel(course)
                                }
                            }
                            if courses.isEmpty {
                                Text("No matching courses").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .frame(width: 190, alignment: .leading)
                        .padding(16)
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding()
            }
            if let onSelect {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Other / Existing Course").font(.headline)
                    TextField("Course name or code", text: $customCourse)
                        .textFieldStyle(.roundedBorder)
                    Button("Use This Course") {
                        onSelect(customCourse.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    }
                    .disabled(customCourse.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Button("Clear Course") { onSelect(nil); dismiss() }
                }
                .padding()
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Course Catalogue")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Search course, code or campus")
    }

    private func courseLabel(_ course: CourseCatalogue.Course) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(course.displayName)
            Text(course.campuses).font(.caption).foregroundStyle(.secondary)
        }
    }
}
