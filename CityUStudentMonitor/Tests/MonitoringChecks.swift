import Foundation
@main struct MonitoringChecks {
 static func main() throws {
  let expected=["Beaufort","Beluran","Kalabakan","Keningau","Kinabatangan","Kota Belud","Kota Kinabalu","Kota Marudu","Kuala Penyu","Kudat","Kunak","Lahad Datu","Nabawan","Papar","Penampang","Pitas","Putatan","Ranau","Sandakan","Semporna","Sipitang","Tambunan","Tawau","Telupid","Tenom","Tongod","Tuaran"]
  precondition(StudentArea.sabah==expected && Set(StudentArea.sabah).count==27)
  let root=URL(fileURLWithPath:CommandLine.arguments[1])
  let old=try JSONDecoder().decode([Student].self,from:Data(contentsOf:root.appendingPathComponent("Saved-Students.json")))
  precondition(old.count==52 && old.allSatisfy{$0.area==nil && $0.interviewDate==nil})
  var a=Student(id:90001,fullName:"Aisyah",status:.application,documents:DocumentsStatus(),isPotential:true)
  a.area="Kota Kinabalu"
  let first=ISO8601DateFormatter().date(from:"2026-11-01T16:30:00Z")!
  a.selectPotentialStage("Interview scheduled",now:first)
  precondition(a.scheduledInterviewDate==first)
  a.selectPotentialStage("Contacted",now:first.addingTimeInterval(3600))
  precondition(a.scheduledInterviewDate==nil && a.interviewDate==first)
  a.selectPotentialStage("Interview",now:first.addingTimeInterval(7200))
  precondition(a.scheduledInterviewDate==first,"Reselecting Interview keeps the chosen date")
  var b=Student(id:90002,fullName:"Badrul",status:.application,documents:DocumentsStatus(),isPotential:true)
  b.area="Labuan";b.selectPotentialStage("Interview scheduled",now:first.addingTimeInterval(3600))
  var c=Student(id:90003,fullName:"Chong",status:.application,documents:DocumentsStatus(),isPotential:true)
  c.area="Kuching, Sarawak";c.selectPotentialStage("Interview scheduled",now:first.addingTimeInterval(86400))
  var d=Student(id:90004,fullName:"No date",status:.application,documents:DocumentsStatus(),isPotential:true,potentialStage:"Interview scheduled")
  let values=[d,c,b,a]
  precondition(StudentArea.options(for:values).contains("Labuan") && StudentArea.options(for:values).contains("Kuching, Sarawak"))
  precondition(PotentialSort.area.sorted(values).map(\.fullName)==["Aisyah","Chong","Badrul","No date"])
  precondition(PotentialSort.interview.sorted(values).map(\.id)==[a.id,b.id,c.id,d.id])
  precondition(PotentialMonitoring.filtered(values,search:"sarawak").map(\.id)==[c.id])
  precondition(PotentialMonitoring.filtered(values,area:"kota kinabalu").map(\.id)==[a.id])
  var calendar=Calendar(identifier:.gregorian);calendar.timeZone=TimeZone(identifier:"Asia/Kuching")!
  let nov2=calendar.date(from:DateComponents(year:2026,month:11,day:2))!
  precondition(PotentialMonitoring.interviewDays(values,calendar:calendar)==[nov2,calendar.date(byAdding:.day,value:1,to:nov2)!])
  let nov1=calendar.date(from:DateComponents(year:2026,month:11,day:1))!
  precondition(Set(PotentialMonitoring.filtered(values,interviewDay:nov2,calendar:calendar).map(\.id))==Set([a.id,b.id]))
  precondition(PotentialMonitoring.filtered(values,interviewDay:nov1,calendar:calendar).isEmpty)
  precondition(PotentialMonitoring.filtered(values,area:"Labuan",interviewDay:nov2,calendar:calendar).map(\.id)==[b.id])
  d.interviewDate=first;d.potentialStage="Not interested"
  precondition(PotentialMonitoring.filtered([d],interviewDay:nov2,calendar:calendar).isEmpty)
  let temp=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at:temp,withIntermediateDirectories:true)
  defer{try? FileManager.default.removeItem(at:temp)}
  let url=temp.appendingPathComponent("students.json")
  let store=StudentStore(dataURL:url)
  for student in values {precondition(store.addStudent(student)==nil)}
  precondition(store.totalStudents==0 && store.activeCount==0 && store.potentialStudents.count==4)
  let roundTrip=try JSONDecoder().decode([Student].self,from:store.exportStudents())
  precondition(roundTrip==values,"Areas and interview timestamps must survive JSON backups")
  let restored=StudentStore(dataURL:url);restored.loadStudents()
  let deadline=Date().addingTimeInterval(10)
  while restored.isLoading && Date()<deadline {RunLoop.current.run(until:Date().addingTimeInterval(0.01))}
  precondition(restored.students==values && restored.errorMessage==nil)
  try restored.importStudents(from:JSONEncoder().encode(values));precondition(restored.students==values)
  var enrolled=a;enrolled.selectIntake("202611")
  precondition(restored.updateStudent(enrolled)==nil)
  precondition(restored.enrolledStudents.first?.area==a.area && restored.enrolledStudents.first?.interviewDate==first)
  print("PASS: exact 27-area A–Z list, custom places, scheduling/reselection, area search/filter/sort, interview chronology and Malaysia day boundaries, legacy defaults, JSON/import/load preservation and intake promotion")
 }
}
