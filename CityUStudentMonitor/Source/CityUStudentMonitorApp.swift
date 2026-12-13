import SwiftUI

@main
struct CityUStudentMonitorApp: App {
    @State private var store = StudentStore()
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .onAppear {
                    store.loadStudents()
                }
        }
    }
}
