import Foundation
@main struct DeviceDataChecks {
 static func main() throws {
  for path in CommandLine.arguments.dropFirst() {
   let original=try JSONDecoder().decode([Student].self,from:Data(contentsOf:URL(fileURLWithPath:path)))
   let expected=original
   precondition(Set(expected.map(\.id)).count==original.count)
   let store=StudentStore(dataURL:URL(fileURLWithPath:path))
   store.loadStudents()
   let deadline=Date().addingTimeInterval(10)
   while store.isLoading && Date()<deadline {RunLoop.current.run(until:Date().addingTimeInterval(0.01))}
   precondition(store.errorMessage==nil && store.students==expected)
   let roundTrip=try JSONDecoder().decode([Student].self,from:store.exportStudents())
   precondition(roundTrip==expected)
   print("PASS: device backup loads and round-trips all \(original.count) records with classifications unchanged")
  }
 }
}
