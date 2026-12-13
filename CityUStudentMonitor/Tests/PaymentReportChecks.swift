import Foundation
import PDFKit
@main struct PaymentReportChecks {
 static func main() throws {
  var students = (1...40).reversed().map { i in
   Student(id: i, fullName: String(format: "Student %02d", i), status: i == 1 ? .withdrawn : .active, applicationPayment: i == 2 ? nil : 50.25, registrationPayment: 100.50, documents: DocumentsStatus(), batch: i <= 35 ? "202611" : "202701")
  }
  for i in students.indices { students[i].funding = StudentFunding.allCases[i % StudentFunding.allCases.count] }
  let encoded = try JSONEncoder().encode(students)
  let decoded = try JSONDecoder().decode([Student].self, from: encoded)
  precondition(decoded == students)
  var legacy = try JSONSerialization.jsonObject(with: encoded) as! [[String: Any]]
  for i in legacy.indices { legacy[i].removeValue(forKey: "funding") }
  let old = try JSONDecoder().decode([Student].self, from: JSONSerialization.data(withJSONObject: legacy))
  precondition(old.allSatisfy { $0.funding == .unspecified })
  let groups = IntakeMonth.groups(Array(students))
  precondition(groups[0].students.first!.id == 1)
  precondition(groups[1].students.first!.id == 36)
  let data = try BoardReportBuilder.pdf(students: Array(students))
  let doc = PDFDocument(data: data)!
  let text = doc.string!
  let paymentPages = (0..<doc.pageCount).compactMap { doc.page(at: $0) }.filter { ($0.string ?? "").contains("Payments to Date") }
  let ledger = paymentPages.map { $0.string ?? "" }.joined(separator: "\n")
  precondition(paymentPages.count >= 3)
  for funding in StudentFunding.allCases { precondition(ledger.contains(funding.rawValue)) }
  let csv = String(data: BoardReportBuilder.csv(students: students), encoding: .utf8)!
  for funding in StudentFunding.allCases { precondition(csv.contains(funding.rawValue)) }
  for i in 1...40 { precondition(ledger.contains(String(format: "Student %02d", i))) }
  precondition(ledger.contains("50.25") && ledger.contains("100.50") && ledger.contains("150.75"))
  precondition(ledger.contains("0.00"))
  precondition(text.contains("Withdrawn Students"))
  precondition(ledger.range(of: "Student 01")!.lowerBound < ledger.range(of: "Student 02")!.lowerBound)
  precondition(ledger.range(of: "November 2026")!.lowerBound < ledger.range(of: "January 2027")!.lowerBound)
  try data.write(to: URL(fileURLWithPath: "/tmp/cityu-payment-check.pdf"))
  try paymentPages[0].thumbnail(of: CGSize(width: 1224, height: 1584), for: .mediaBox).pngData()!.write(to: URL(fileURLWithPath: "/tmp/cityu-payment-check.png"))
  print("PASS: funding persistence, legacy data defaults, PDF/CSV funding labels; all 40 payments, decimals, missing amount, withdrawn payment, intake/name sorting and multipage headers")
 }
}
