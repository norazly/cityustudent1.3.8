import SwiftUI

struct DashboardView: View {
    @Environment(StudentStore.self) private var store
    @State private var attentionSortOption: StudentSortOption = .batchAscending

    private var attentionStudents: [Student] {
        Array(store.sortedStudents(
            store.enrolledStudents.filter {
                $0.status != .withdrawn && ($0.needsDocuments || $0.hasAnyPendingPayment)
            },
            by: attentionSortOption
        ).prefix(8))
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
        VStack(spacing: 20) {
            // Header Stats
            headerSection
                    
                    // Status Cards
                    statusCardsSection
                    
                    // Alerts
                    alertsSection
                    
                    // Quick Actions / Recent
                    if !attentionStudents.isEmpty {
                        needsAttentionSection
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Dashboard")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Sort Needs Attention", selection: $attentionSortOption) {
                            ForEach(StudentSortOption.allCases) { option in
                                Text(option.title).tag(option)
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }
                    .accessibilityLabel("Sort dashboard students")
                }
            }
            .overlay {
                if store.isLoading {
                    ProgressView("Loading students...")
                        .padding()
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }
    
    // MARK: - Header
    private var headerSection: some View {
        VStack(spacing: 8) {
            Text("City University Malaysia")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            Text("\(store.activeCount)")
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
            
            Text("Active Students")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }
    
    // MARK: - Status Cards
    private var statusCardsSection: some View {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: 12) {
            StatusCard(
                title: "Total Students",
                count: store.totalStudents,
                color: .green,
                icon: "checkmark.circle.fill"
            )
            
            StatusCard(
                title: "Application",
                count: store.applicationCount,
                color: .orange,
                icon: "hourglass"
            )
            
            StatusCard(
                title: "ANE",
                count: store.abrCount,
                color: .red,
                icon: "exclamationmark.triangle.fill"
            )

            StatusCard(
                title: "Withdraw",
                count: store.withdrawnCount,
                color: .gray,
                icon: "person.crop.circle.badge.xmark"
            )
        }
    }
    
    // MARK: - Alerts
    private var alertsSection: some View {
        VStack(spacing: 12) {
            AlertCard(
                title: "Incomplete Documents",
                count: store.incompleteDocsCount,
                total: store.totalStudents,
                color: .orange,
                icon: "doc.badge.ellipsis"
            )
            
            AlertCard(
                title: "Pending Payments",
                count: store.pendingPaymentCount,
                total: store.totalStudents,
                color: .purple,
                icon: "creditcard"
            )
        }
    }
    
    // MARK: - Needs Attention
    private var needsAttentionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Needs Attention")
                .font(.headline)
                .padding(.horizontal, 4)
            
            ForEach(attentionStudents) { student in
                NavigationLink {
                    StudentDetailView(student: student)
                } label: {
                    AttentionRow(student: student)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Supporting Views

struct StatusCard: View {
    let title: String
    let count: Int
    let color: Color
    let icon: String
    
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
            
            Text("\(count)")
                .font(.system(size: 28, weight: .bold, design: .rounded))
            
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

struct AlertCard: View {
    let title: String
    let count: Int
    let total: Int
    let color: Color
    let icon: String
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 40)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                
                Text("\(count) of \(total)")
                    .font(.title3.weight(.semibold))
            }
            
            Spacer()
            
            // Mini progress
            ZStack {
                Circle()
                    .stroke(color.opacity(0.2), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: total > 0 ? Double(count) / Double(total) : 0)
                    .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 36, height: 36)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

struct AttentionRow: View {
    let student: Student
    
    var body: some View {
        HStack(spacing: 12) {
            // Avatar
            StudentAvatar(student: student, size: 40)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(student.fullName)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Text("Intake: \(IntakeMonth.label(student.batch))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                HStack(spacing: 6) {
                    if student.needsDocuments {
                        Label("Docs", systemImage: "doc.badge.ellipsis")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                    if student.hasAnyPendingPayment {
                        Label("Payment", systemImage: "creditcard")
                            .font(.caption2)
                            .foregroundStyle(.purple)
                    }
                }
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    DashboardView()
        .environment(StudentStore())
}
