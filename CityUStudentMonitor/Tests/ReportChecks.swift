import Foundation
import PDFKit
@main struct ReportChecks {
    static func main() throws {
        var a = Student(id: 1, fullName: "Aisyah Anak Sabah", contact: "+60123456789", course: "DECE", status: .application, documents: DocumentsStatus(), notes: String(repeating: "Pelajar berminat menyambung pengajian. ", count: 400), isPotential: true, potentialStage: "Interview scheduled")
        a.area = "Kuching, Sarawak"
        a.interviewDate = Date(timeIntervalSince1970: 1793671200)
        let b = Student(id: 2, fullName: "FINAL STUDENT", contact: "0123456789", status: .application, documents: DocumentsStatus(), isPotential: true)
        let data = PotentialReport.pdf([a, b], sort: "Name (A–Z)")
        let pdf = PDFDocument(data: data)!
        precondition(pdf.pageCount > 2)
        precondition(pdf.string!.contains("FINAL STUDENT"))
        precondition(pdf.string!.contains("Application fee: Unpaid"))
        precondition(pdf.string!.contains("Kuching, Sarawak") && pdf.string!.contains("Interview:"))
        try data.write(to: URL(fileURLWithPath: CommandLine.arguments[1] + "/potential-report.pdf"))
        a.fullName = "=SUM(1,2)"; a.notes = "Quote \"Sabah\", comma\nand newline"
        let csv = String(data: PotentialReport.csv([a]), encoding: .utf8)!
        precondition(csv.contains("'=SUM(1,2)"))
        precondition(csv.contains("Kuching, Sarawak") && csv.contains(a.interviewDate!.ISO8601Format()))
        precondition(csv.contains("Interview Date (ISO 8601)") && csv.contains("Area"))
        precondition(csv.contains("\"\"Sabah\"\""))
        precondition(csv.contains("'+60123456789"))
        let first = pdf.page(at: 0)!
        let image = first.thumbnail(of: CGSize(width: 595, height: 842), for: .mediaBox)
        try image.pngData()!.write(to: URL(fileURLWithPath: CommandLine.arguments[1] + "/potential-report.png"))
        print("PASS: PDF pagination (\(pdf.pageCount) pages), final record and fees retained, CSV quotes/newlines and formula safety")
    }
}
