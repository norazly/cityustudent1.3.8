import SwiftUI

struct FilterSheet: View {
    @Environment(StudentStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            List {
                // Status
                Section("Status") {
                    ForEach(StudentStatus.allCases) { status in
                        Toggle(isOn: Binding(
                            get: { store.selectedStatuses.contains(status) },
                            set: { isOn in
                                if isOn {
                                    store.selectedStatuses.insert(status)
                                } else {
                                    store.selectedStatuses.remove(status)
                                }
                            }
                        )) {
                            HStack {
                                Image(systemName: status.icon)
                                    .foregroundStyle(status.color)
                                Text(status.displayName)
                            }
                        }
                    }
                }
                
                // Campus
                Section("Campus") {
                    ForEach(store.allCampuses, id: \.self) { campus in
                        Toggle(isOn: Binding(
                            get: { store.selectedCampuses.contains(campus) },
                            set: { isOn in
                                if isOn {
                                    store.selectedCampuses.insert(campus)
                                } else {
                                    store.selectedCampuses.remove(campus)
                                }
                            }
                        )) {
                            Text(campus)
                        }
                    }
                }
                
                Section {
                    ForEach(CourseCatalogue.columns, id: \.self) { group in
                        Toggle(group, isOn: Binding(
                            get: { store.selectedCourseGroups.contains(group) },
                            set: { isOn in
                                if isOn { store.selectedCourseGroups.insert(group) }
                                else { store.selectedCourseGroups.remove(group) }
                            }
                        ))
                    }
                } header: {
                    Text("Course Level")
                } footer: {
                    Text("Choose one or more levels. UTM courses have their own group. Individual course choices narrow the results further.")
                }
                ForEach(CourseCatalogue.columns, id: \.self) { group in
                    Section(group) {
                        ForEach(CourseCatalogue.courses(in: group)) { course in
                            courseToggle(course.id)
                        }
                    }
                }
                let existingCourses = store.allCourses.filter { CourseCatalogue.match($0) == nil }
                if !existingCourses.isEmpty {
                    Section("Other / Existing Course") {
                        ForEach(existingCourses, id: \.self) { course in
                            courseToggle(course)
                        }
                    }
                }

                // Batch
                Section("Batch") {
                    ForEach(store.allBatches, id: \.self) { batch in
                        Toggle(isOn: Binding(
                            get: { store.selectedBatches.contains(batch) },
                            set: { isOn in
                                if isOn {
                                    store.selectedBatches.insert(batch)
                                } else {
                                    store.selectedBatches.remove(batch)
                                }
                            }
                        )) {
                            Text(batch)
                        }
                    }
                }
                
                // Quick filters
                Section("Quick Filters") {
                    Toggle(isOn: Binding(
                        get: { store.showOnlyIncompleteDocs },
                        set: { store.showOnlyIncompleteDocs = $0 }
                    )) {
                        Label("Incomplete Documents Only", systemImage: "doc.badge.ellipsis")
                    }
                    
                    Toggle(isOn: Binding(
                        get: { store.showOnlyPendingPayments },
                        set: { store.showOnlyPendingPayments = $0 }
                    )) {
                        Label("Pending Payments Only", systemImage: "creditcard")
                    }
                }
            }
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Clear") {
                        store.clearAllFilters()
                    }
                    .disabled(!store.hasActiveFilters)
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
    private func courseToggle(_ course: String) -> some View {
        Toggle(CourseCatalogue.displayName(course), isOn: Binding(
            get: { store.selectedCourses.contains(course) },
            set: { isOn in
                if isOn { store.selectedCourses.insert(course) }
                else { store.selectedCourses.remove(course) }
            }
        ))
    }

}

#Preview {
    FilterSheet()
        .environment(StudentStore())
}
