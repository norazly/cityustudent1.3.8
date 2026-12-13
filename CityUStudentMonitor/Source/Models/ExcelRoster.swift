import Foundation
import zlib

enum ExcelRoster {
    static func workbook(students: [Student], potentialOnly: Bool = false) -> Data {
        var rows = [row(headers.map(text))]
        let roster = potentialOnly ? students.filter(\.isPotential) : students
        for student in roster.sorted(by: {
            let left = IntakeMonth.key($0.batch)
            let right = IntakeMonth.key($1.batch)
            if left != right { return IntakeMonth.precedes(left, right) }
            let result = $0.fullName.localizedCaseInsensitiveCompare($1.fullName)
            return result == .orderedSame ? $0.id < $1.id : result == .orderedAscending
        }) {
            let details = [
                student.fullName, student.studentID ?? "", student.myKad ?? "",
                student.email ?? "", student.contact ?? "", student.course ?? "", student.area ?? "",
                student.batch ?? "", student.funding.rawValue, student.exGratiaClaimed ? "Claimed" : "Not yet claimed"
            ]
            let recordDetails = [String(student.id), student.campus ?? "", student.status.rawValue]
            let editableDetails = [
                yesNo(student.isPotential), student.potentialStage ?? "",
                student.followUpDate.map(dateString) ?? "", student.interviewDate.map(dateString) ?? "",
                student.notes ?? "", yesNo(student.applicationFeeCompleted), yesNo(student.registrationFeeCompleted),
                yesNo(student.documents.applicationForm), yesNo(student.documents.myKad),
                yesNo(student.documents.academicResult), yesNo(student.documents.addendum),
                yesNo(student.documents.photo), yesNo(student.documents.offerLetter),
                yesNo(student.profilePhoto != nil)
            ]
            rows.append(row(details.map(text) + [
                balance(student.applicationBalance, status: student.applicationFeeStatus),
                balance(student.registrationBalance, status: student.registrationFeeStatus)
            ] + recordDetails.map(text) + [
                number(student.applicationFee), number(student.applicationPayment),
                number(student.registrationFee), number(student.registrationPayment)
            ] + editableDetails.map(text)))
        }

        return zip([
            ("[Content_Types].xml", """
            <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
            <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
            <Default Extension="xml" ContentType="application/xml"/>
            <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
            <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
            <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
            </Types>
            """),
            ("_rels/.rels", relationships([("officeDocument", "xl/workbook.xml")])),
            ("xl/workbook.xml", """
            <workbook xmlns="\(sheetNamespace)" xmlns:r="\(relationshipNamespace)">
            <sheets><sheet name="\(potentialOnly ? "Potential Students" : "Student Report")" sheetId="1" r:id="rId1"/></sheets>
            </workbook>
            """),
            ("xl/_rels/workbook.xml.rels", relationships([
                ("worksheet", "worksheets/sheet1.xml"), ("styles", "styles.xml")
            ])),
            ("xl/styles.xml", """
            <styleSheet xmlns="\(sheetNamespace)">
            <fonts count="1"><font><sz val="11"/><name val="Calibri"/></font></fonts>
            <fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>
            <borders count="1"><border/></borders>
            <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
            <cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="2" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs>
            <cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>
            </styleSheet>
            """),
            ("xl/worksheets/sheet1.xml", """
            <worksheet xmlns="\(sheetNamespace)">
            <sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>
            <cols><col min="1" max="9" width="24" customWidth="1"/><col min="10" max="33" width="35" customWidth="1"/></cols>
            <sheetData>\(rows.joined())</sheetData>
            <autoFilter ref="A1:AG\(rows.count)"/>
            </worksheet>
            """)
        ])
    }

    private static let headers = [
        "Name", "Student ID No", "MyKad No", "Email", "Contact", "Course", "Area",
        "Intake Month", "Funding", "Ex-Gratia Claimed / not yet claimed",
        "Application Fee Balance", "Registration Fee Balance",
        "App Record ID", "Campus", "Status", "Total Application Fee", "Application Paid",
        "Total Registration Fee", "Registration Paid", "Potential Student", "Potential Stage",
        "Follow-up Date (ISO 8601)", "Interview Date (ISO 8601)", "Notes",
        "Application Fee Fully Paid (Confirmed)", "Registration Fee Fully Paid (Confirmed)",
        "Application Form", "MyKad Document", "Academic Result", "Addendum", "Photo Document",
        "Offer Letter", "Profile Photo On File"
    ]

    private static func yesNo(_ value: Bool) -> String { value ? "Yes" : "No" }

    private static func dateString(_ date: Date) -> String {
        date.ISO8601Format(.iso8601.time(includingFractionalSeconds: true))
    }

    private static let sheetNamespace = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
    private static let relationshipNamespace = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"

    private static func relationships(_ items: [(String, String)]) -> String {
        let links = items.enumerated().map { index, item in
            "<Relationship Id=\"rId\(index + 1)\" Type=\"\(relationshipNamespace)/\(item.0)\" Target=\"\(item.1)\"/>"
        }
        return "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">\(links.joined())</Relationships>"
    }

    private static func row(_ cells: [String]) -> String {
        "<row>\(cells.joined())</row>"
    }

    private static func text(_ value: String) -> String {
        let valid = value.unicodeScalars.filter {
            switch $0.value {
            case 9, 10, 13, 0x20...0xD7FF, 0xE000...0xFFFD, 0x10000...0x10FFFF: true
            default: false
            }
        }
        let escaped = String(String.UnicodeScalarView(valid))
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        return "<c t=\"inlineStr\"><is><t xml:space=\"preserve\">\(escaped)</t></is></c>"
    }

    private static func balance(_ value: Double?, status: FeeCompletionStatus) -> String {
        number(value ?? (status == .complete ? 0 : nil))
    }

    private static func number(_ value: Double?) -> String {
        guard let amount = value, amount.isFinite else {
            return "<c/>"
        }
        return "<c s=\"1\"><v>\(amount)</v></c>"
    }

    // XLSX parts are stored in a ZIP archive. These small XML parts need no compression.
    private static func zip(_ files: [(String, String)]) -> Data {
        var archive = Data()
        var directory = Data()
        for (path, xml) in files {
            let name = Data(path.utf8)
            let body = Data(xml.utf8)
            let offset = UInt32(archive.count)
            let checksum = crc32(body)
            let size = UInt32(body.count)

            archive.appendLE(UInt32(0x04034B50))
            directory.appendLE(UInt32(0x02014B50))
            directory.appendLE(UInt16(20))

            var fields = Data()
            fields.appendLE(UInt16(20)) // Version needed
            fields.appendLE(UInt16(0)) // Flags
            fields.appendLE(UInt16(0)) // Stored
            fields.appendLE(UInt16(0)) // DOS time
            fields.appendLE(UInt16(33)) // 1 Jan 1980
            fields.appendLE(checksum)
            fields.appendLE(size)
            fields.appendLE(size)
            fields.appendLE(UInt16(name.count))
            fields.appendLE(UInt16(0)) // Extra length
            archive.append(fields)
            archive.append(name)
            archive.append(body)

            directory.append(fields)
            directory.appendLE(UInt16(0)) // Comment length
            directory.appendLE(UInt16(0)) // Disk number
            directory.appendLE(UInt16(0)) // Internal attributes
            directory.appendLE(UInt32(0)) // External attributes
            directory.appendLE(offset)
            directory.append(name)
        }

        let directoryOffset = UInt32(archive.count)
        archive.append(directory)
        archive.appendLE(UInt32(0x06054B50))
        archive.appendLE(UInt16(0))
        archive.appendLE(UInt16(0))
        archive.appendLE(UInt16(files.count))
        archive.appendLE(UInt16(files.count))
        archive.appendLE(UInt32(directory.count))
        archive.appendLE(directoryOffset)
        archive.appendLE(UInt16(0))
        return archive
    }

    private static func crc32(_ data: Data) -> UInt32 {
        var crc = UInt32.max
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                crc = (crc >> 1) ^ (crc & 1 == 0 ? 0 : 0xEDB88320)
            }
        }
        return ~crc
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}

extension ExcelRoster {
    struct ImportPlan {
        let students: [Student]
        let added: Int
        let updated: Int
    }

    struct ImportError: LocalizedError {
        let message: String
        init(_ message: String) { self.message = message }
        var errorDescription: String? { message }
    }

    static func planImport(_ data: Data, existing: [Student], potentialOnly: Bool = false) throws -> ImportPlan {
        let parts = try workbookParts(data)
        guard let sheet = parts["xl/worksheets/sheet1.xml"] else {
            throw ImportError("The workbook is missing its first worksheet.")
        }
        let strings = try parts["xl/sharedStrings.xml"].map { try SheetXML.read($0).strings } ?? []
        let rows = try SheetXML.read(sheet, shared: strings).rows
        guard let header = rows.first, header.number == 1 else {
            throw ImportError("Use a Student Report workbook exported from the app.")
        }
        var columns: [String: Int] = [:]
        for (index, title) in header.cells where !title.isEmpty {
            guard columns.updateValue(index, forKey: title) == nil else {
                throw ImportError("The workbook contains a duplicate column: \(title).")
            }
        }
        guard headers.allSatisfy({ columns[$0] != nil }) else {
            throw ImportError("Use the latest Student Report workbook and keep its column headers.")
        }

        var result = existing
        var indexByID: [Int: Int] = [:]
        for (index, student) in existing.enumerated() {
            guard indexByID.updateValue(index, forKey: student.id) == nil else {
                throw ImportError("The app contains duplicate record IDs. Resolve them before importing.")
            }
        }
        let byStudentID = Dictionary(grouping: existing, by: { identity($0.studentID) })
        let byMyKad = Dictionary(grouping: existing, by: { identity($0.myKad) })
        let potentialByEmail = Dictionary(grouping: existing.filter(\.isPotential), by: { identity($0.email) })
        let potentialByContact = Dictionary(grouping: existing.filter(\.isPotential), by: { identity($0.contact) })
        var seenPotentialContacts = Set<String>()
        var seenPotentialEmails = Set<String>()
        var seen = Set<Int>()
        var usedIDs = Set(indexByID.keys)
        var nextID = 1
        var added = 0
        var updated = 0

        for row in rows.dropFirst() where row.cells.values.contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            func value(_ title: String) -> String {
                columns[title].flatMap { row.cells[$0] } ?? ""
            }
            func invalid(_ reason: String) -> ImportError { ImportError("Row \(row.number): \(reason)") }
            func optional(_ title: String) -> String? {
                let string = value(title)
                return string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : string
            }
            func boolean(_ title: String) throws -> Bool {
                switch identity(optional(title)) {
                case "", "no", "false", "0", "not yet claimed": return false
                case "yes", "true", "1", "claimed": return true
                default: throw invalid("\(title) needs Yes or No, or Claimed or Not yet claimed for Ex-Gratia.")
                }
            }
            func money(_ title: String) throws -> Double? {
                guard let input = optional(title) else { return nil }
                let clean = input.trimmingCharacters(in: .whitespacesAndNewlines)
                guard let amount = Double(clean), amount.isFinite, amount >= 0 else {
                    throw invalid("\(title) needs a nonnegative number.")
                }
                return amount
            }
            func date(_ title: String, current: Date?) throws -> Date? {
                guard let input = optional(title) else { return nil }
                let iso = input.trimmingCharacters(in: .whitespacesAndNewlines)
                if let current, dateString(current) == iso { return current }
                if let parsed = try? Date(iso, strategy: .iso8601.time(includingFractionalSeconds: true)) { return parsed }
                if let parsed = try? Date(iso, strategy: .iso8601) { return parsed }
                throw invalid("\(title) needs a date such as 2026-12-11T10:00:00+08:00.")
            }

            guard let name = optional("Name") else { throw invalid("Name is required.") }
            let studentID = identity(optional("Student ID No"))
            let myKad = identity(optional("MyKad No"))
            let matches = Set(
                (studentID.isEmpty ? [] : byStudentID[studentID, default: []].map(\.id)) +
                (myKad.isEmpty ? [] : byMyKad[myKad, default: []].map(\.id))
            )
            let email = identity(optional("Email"))
            let contact = identity(optional("Contact"))
            var candidates = matches
            if potentialOnly && optional("App Record ID") == nil && matches.isEmpty {
                if !email.isEmpty { candidates.formUnion(potentialByEmail[email, default: []].map(\.id)) }
                if !contact.isEmpty { candidates.formUnion(potentialByContact[contact, default: []].map(\.id)) }
            }
            let id: Int
            if let rawID = optional("App Record ID") {
                guard let recordID = Int(rawID.trimmingCharacters(in: .whitespacesAndNewlines)),
                      let recordIndex = indexByID[recordID] else {
                    throw invalid("App Record ID is unknown. Leave it blank for a new student.")
                }
                let original = existing[recordIndex]
                let changedIdentity = studentID != identity(original.studentID) || myKad != identity(original.myKad)
                guard !changedIdentity || matches.isEmpty || matches == [recordID] else {
                    throw invalid("Student ID No or MyKad No belongs to another record.")
                }
                id = recordID
            } else {
                guard candidates.count <= 1 else { throw invalid("The identifiers match multiple records. Keep the App Record ID for an existing student.") }
                if let match = candidates.first {
                    id = match
                } else {
                    if studentID.isEmpty && myKad.isEmpty {
                        guard potentialOnly && (!email.isEmpty || !contact.isEmpty) else {
                            throw invalid(potentialOnly
                                ? "Enter an email, contact, Student ID No, or MyKad No for a new potential student."
                                : "Enter Student ID No or MyKad No for a new student.")
                        }
                        guard (email.isEmpty || seenPotentialEmails.insert(email).inserted),
                              (contact.isEmpty || seenPotentialContacts.insert(contact).inserted) else {
                            throw invalid("New potential students need distinct email addresses or contacts when no student identifiers are provided.")
                        }
                    }
                    while usedIDs.contains(nextID) { nextID += 1 }
                    id = nextID
                    usedIDs.insert(id)
                }
            }
            guard seen.insert(id).inserted else { throw invalid("This student appears more than once.") }
            let index = indexByID[id]
            if potentialOnly, let index, !existing[index].isPotential {
                throw invalid("This row matches a non-potential student. Use the student report to update it.")
            }
            var student = index.map { result[$0] }
                ?? Student(id: id, fullName: name, status: .application, documents: DocumentsStatus())
            student.fullName = name
            student.studentID = optional("Student ID No")
            student.myKad = optional("MyKad No")
            student.email = optional("Email")
            student.contact = optional("Contact")
            student.course = optional("Course")
            student.area = optional("Area")
            student.batch = optional("Intake Month")
            student.campus = optional("Campus")
            student.notes = optional("Notes")
            student.potentialStage = optional("Potential Stage")
            if let status = optional("Status") {
                guard let parsed = StudentStatus.fromStoredValue(status) else {
                    throw invalid("Status needs ACTIVE, APPLICATION, ANE, or WITHDRAW.")
                }
                student.status = parsed
            }
            if let funding = optional("Funding") {
                guard let parsed = StudentFunding.allCases.first(where: { identity($0.rawValue) == identity(funding) }) else {
                    throw invalid("Unknown Funding value.")
                }
                student.funding = parsed
            } else { student.funding = .unspecified }
            student.exGratiaClaimed = try boolean("Ex-Gratia Claimed / not yet claimed")
            student.isPotential = try potentialOnly || boolean("Potential Student")
            student.applicationFeeCompleted = try boolean("Application Fee Fully Paid (Confirmed)")
            student.registrationFeeCompleted = try boolean("Registration Fee Fully Paid (Confirmed)")
            student.documents.applicationForm = try boolean("Application Form")
            student.documents.myKad = try boolean("MyKad Document")
            student.documents.academicResult = try boolean("Academic Result")
            student.documents.addendum = try boolean("Addendum")
            student.documents.photo = try boolean("Photo Document")
            student.documents.offerLetter = try boolean("Offer Letter")
            student.applicationFee = try money("Total Application Fee")
            student.registrationFee = try money("Total Registration Fee")
            student.applicationPayment = try money("Application Paid")
            student.registrationPayment = try money("Registration Paid")
            student.followUpDate = try date("Follow-up Date (ISO 8601)", current: student.followUpDate)
            student.interviewDate = try date("Interview Date (ISO 8601)", current: student.interviewDate)
            if let index {
                if result[index] != student { updated += 1 }
                result[index] = student
            } else {
                result.append(student)
                added += 1
            }
        }
        for field in [\Student.studentID, \Student.myKad] {
            let groups = Dictionary(grouping: result) { identity($0[keyPath: field]) }
            let previousGroups = Dictionary(grouping: existing) { identity($0[keyPath: field]) }
            for (value, group) in groups where !value.isEmpty && group.count > 1 {
                guard Set(group.map(\.id)) == Set(previousGroups[value, default: []].map(\.id)) else {
                    throw ImportError("The workbook would create duplicate Student ID No or MyKad No values.")
                }
            }
        }
        return ImportPlan(students: result, added: added, updated: updated)
    }

    private static func identity(_ text: String?) -> String {
        (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

private extension ExcelRoster {
    static func workbookParts(_ data: Data) throws -> [String: Data] {
        let error = ImportError("The Excel file is invalid or uses an unsupported ZIP format.")
        guard data.count >= 22, data.count <= 32 * 1024 * 1024 else { throw error }
        func u16(_ offset: Int) -> Int {
            Int(data[offset]) | (Int(data[offset + 1]) << 8)
        }
        func u32(_ offset: Int) -> Int { u16(offset) | (u16(offset + 2) << 16) }

        guard let end = stride(from: data.count - 22, through: max(0, data.count - 65_557), by: -1)
            .first(where: { u32($0) == 0x06054B50 && $0 + 22 + u16($0 + 20) == data.count }) else { throw error }
        var offset = u32(end + 16)
        let limit = offset + u32(end + 12)
        guard u16(end + 4) == 0, u16(end + 6) == 0, limit <= end else { throw error }
        var result: [String: Data] = [:]

        for _ in 0..<u16(end + 10) {
            guard offset + 46 <= limit, u32(offset) == 0x02014B50 else { throw error }
            let nameEnd = offset + 46 + u16(offset + 28)
            let next = nameEnd + u16(offset + 30) + u16(offset + 32)
            guard next <= limit else { throw error }
            let name = String(decoding: data[(offset + 46)..<nameEnd], as: UTF8.self)
            defer { offset = next }
            guard name == "xl/worksheets/sheet1.xml" || name == "xl/sharedStrings.xml" else { continue }

            let local = u32(offset + 42)
            let length = u32(offset + 20)
            let size = u32(offset + 24)
            guard result[name] == nil, local + 30 <= limit, u32(local) == 0x04034B50,
                  u16(offset + 8) & 1 == 0, size <= 32 * 1024 * 1024 else { throw error }
            let start = local + 30 + u16(local + 26) + u16(local + 28)
            guard start + length <= limit else { throw error }
            let compressed = data.subdata(in: start..<(start + length))
            let part: Data
            switch u16(offset + 10) {
            case 0: part = compressed
            case 8: part = try inflatePart(compressed, size: size)
            default: throw error
            }
            guard part.count == size, Int(crc32(part)) == u32(offset + 16) else { throw error }
            result[name] = part
        }
        return result
    }

    static func inflatePart(_ compressed: Data, size: Int) throws -> Data {
        let error = ImportError("Could not decompress the Excel worksheet.")
        guard size > 0 else { throw error }
        var stream = z_stream()
        guard inflateInit2_(&stream, -MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else {
            throw error
        }
        defer { inflateEnd(&stream) }
        var output = Data(count: size)
        let status = output.withUnsafeMutableBytes { destination in
            compressed.withUnsafeBytes { source in
                stream.next_in = UnsafeMutablePointer(mutating: source.bindMemory(to: Bytef.self).baseAddress)
                stream.avail_in = UInt32(compressed.count)
                stream.next_out = destination.bindMemory(to: Bytef.self).baseAddress
                stream.avail_out = UInt32(size)
                return inflate(&stream, Z_FINISH)
            }
        }
        guard status == Z_STREAM_END, stream.total_out == size else { throw error }
        return output
    }

    final class SheetXML: NSObject, XMLParserDelegate {
        struct Row {
            let number: Int
            var cells: [Int: String]
        }

        private(set) var rows: [Row] = []
        private(set) var strings: [String] = []
        private var row: Row?
        private var nextColumn = 0
        private var column: Int?
        private var cellType = ""
        private var cellText = ""
        private var sharedText = ""
        private var capturingText = false
        private var sharedItem = false
        private var failure: ImportError?
        private let shared: [String]
        private var path: [String] = []

        init(shared: [String]) { self.shared = shared }

        static func read(_ data: Data, shared: [String] = []) throws -> SheetXML {
            let delegate = SheetXML(shared: shared)
            let parser = XMLParser(data: data)
            parser.shouldProcessNamespaces = true
            parser.shouldResolveExternalEntities = false
            parser.delegate = delegate
            guard parser.parse(), delegate.failure == nil else {
                throw delegate.failure ?? ImportError("Could not read the Excel worksheet.")
            }
            return delegate
        }

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String]) {
            let parent = path.last
            path.append(name)
            switch (parent, name) {
            case ("sheetData", "row"):
                row = Row(number: attributes["r"].flatMap(Int.init) ?? ((rows.last?.number ?? 0) + 1), cells: [:])
                nextColumn = 0
            case ("row", "c"):
                column = attributes["r"].flatMap(Self.columnIndex) ?? nextColumn
                if let column { nextColumn = column + 1 }
                cellType = attributes["t"] ?? ""
                cellText = ""
            case ("sst", "si"):
                sharedItem = true
                sharedText = ""
            case ("c", "v"), ("is", "t"), ("si", "t"), ("r", "t"):
                capturingText = true
            case ("c", "f"):
                failure = ImportError("Row \(row?.number ?? 0): Replace Excel formulas with values before importing.")
                parser.abortParsing()
            default: break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            guard capturingText else { return }
            if sharedItem { sharedText += string }
            else { cellText += string }
        }

        func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
            self.parser(parser, foundCharacters: String(decoding: CDATABlock, as: UTF8.self))
        }

        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            path.removeLast()
            switch (path.last, name) {
            case ("sheetData", "row"):
                if let row { rows.append(row) }
                row = nil
            case ("row", "c"):
                if let column {
                    if cellType == "s" {
                        guard let index = Int(cellText), shared.indices.contains(index) else {
                            failure = ImportError("Row \(row?.number ?? 0): Invalid Excel text cell.")
                            parser.abortParsing()
                            return
                        }
                        cellText = shared[index]
                    } else if cellType == "e" {
                        failure = ImportError("Row \(row?.number ?? 0): Fix the Excel error cell before importing.")
                        parser.abortParsing()
                        return
                    }
                    row?.cells[column] = cellText
                }
                column = nil
            case ("sst", "si"):
                strings.append(sharedText)
                sharedItem = false
            case ("c", "v"), ("is", "t"), ("si", "t"), ("r", "t"):
                capturingText = false
            default: break
            }
        }

        private static func columnIndex(_ reference: String) -> Int? {
            let letters = reference.utf8.prefix { (65...90).contains($0) }
            guard (1...3).contains(letters.count) else { return nil }
            return letters.reduce(0) { $0 * 26 + Int($1 - 64) } - 1
        }
    }
}
