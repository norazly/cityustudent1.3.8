import SwiftUI
import UIKit

struct StudentRow: View {
    let student: Student
    
    var body: some View {
        HStack(spacing: 14) {
            // Avatar
            StudentAvatar(student: student, size: 48)
            
            // Info
            VStack(alignment: .leading, spacing: 4) {
                Text(student.fullName)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                
                HStack(spacing: 6) {
                    if let course = student.course {
                        Text(CourseCatalogue.displayName(course))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    if let campus = student.campus {
                        Text("•")
                            .foregroundStyle(.tertiary)
                        Text(campus)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    if let batch = student.batch {
                        Text("•")
                            .foregroundStyle(.tertiary)
                        Text(batch)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                if student.exGratiaClaimed {
                    Label("Ex-gratia claimed", systemImage: "checkmark.seal.fill").font(.caption2).foregroundStyle(.teal)
                }
                Label(student.funding == .unspecified ? "Funding: Not specified" : student.funding.rawValue, systemImage: "graduationcap").font(.caption).foregroundStyle(.indigo)
                FeeStatusIndicators(student: student)
                // Indicators
                HStack(spacing: 8) {
                    // Document progress
                    HStack(spacing: 3) {
                        Image(systemName: student.documents.isComplete ? "checkmark.circle.fill" : "doc")
                            .font(.caption2)
                        Text("\(student.documents.completedCount)/6")
                            .font(.caption2)
                    }
                    .foregroundStyle(student.documents.isComplete ? .green : .orange)
                    
                    // Payment indicator
                    if student.hasAnyPendingPayment {
                        HStack(spacing: 3) {
                            Image(systemName: "creditcard")
                                .font(.caption2)
                            Text("Pending")
                                .font(.caption2)
                        }
                        .foregroundStyle(.purple)
                    }
                }
            }
            
            Spacer()
            
            // Status badge
            StatusBadge(status: student.status)
        }
        .padding(.vertical, 4)
    }
}

struct StatusBadge: View {
    let status: StudentStatus
    
    var body: some View {
        Text(status.displayName)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(status.color.opacity(0.15))
            .foregroundStyle(status.color)
            .clipShape(Capsule())
    }
}

#Preview {
    List {
        StudentRow(student: Student(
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
                applicationForm: true,
                myKad: true,
                academicResult: true,
                addendum: true,
                photo: true,
                offerLetter: true
            ),
            notes: "CMSPJ",
            batch: "202601"
        ))
    }
}

struct StudentAvatar: View {
    let student: Student
    let size: CGFloat
    var body: some View {
        Group {
            if let data = student.profilePhoto, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Text(student.initials).font(.system(size: size * 0.36, weight: .bold))
                    .foregroundStyle(.white).frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(student.status.color.gradient)
            }
        }
        .frame(width: size, height: size).clipShape(Circle())
        .accessibilityLabel("Profile picture of \(student.fullName)")
    }
}


struct FeeStatusIndicators: View {
    let student: Student
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            feeLabel("Application", student.applicationFeeStatus)
            feeLabel("Registration", student.registrationFeeStatus)
        }.font(.caption)
    }
    private func feeLabel(_ title: String, _ status: FeeCompletionStatus) -> some View {
        Label("\(title): \(status.rawValue)", systemImage: status == .complete ? "checkmark.circle.fill" : "clock")
            .foregroundStyle(status == .complete ? Color.green : Color.orange)
    }
}
