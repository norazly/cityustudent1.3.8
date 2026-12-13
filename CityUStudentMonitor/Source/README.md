CityUStudent Monitor 1.3.2 | 4 November 2026 | Build 2026110401

NEW FEATURES

1. Application and registration fee completion
Both fees now have individual status labels on student rows, the student payment section and Potential Students: Complete, Partial, Unpaid or Not confirmed.
When a total fee is entered, the amount paid determines completion. Partial payments remain in pending-payment filters and counts. A zero total fee is complete. If a payment exists without a recorded total, its status is Not confirmed. In Edit > Payments, without a total fee, use the separate fully-paid confirmation switches after checking the payment. Once a total is entered, the calculated balance takes priority over those switches.
Existing amounts are retained and old backups still load. The app does not assume older payments settled the full fee.

2. Potential Students sorting and exports
Open Potential. Choose Sort by: follow-up earliest/latest, name A-Z/Z-A, course, stage or intake. Undated enquiries stay last for follow-up sorts. Use search to narrow the list.
Open the ... menu:
- Export Displayed PDF exports the current search and sort order, including contact, email, course, campus, expected intake, stage, follow-up date, both fee statuses and notes. Long notes continue onto later pages.
- Export Displayed CSV exports the same displayed records for spreadsheet use.
- Export All Potential JSON backs up the entire Potential list, including photos, notes, payment details, fee confirmations and follow-up dates, even when search is active.
- Import Potential JSON previews the record count and asks to merge. It accepts this app's potential-only JSON exports. Matching record IDs AND names update existing potential records. Other records are added; occupied IDs get a new ID. Enrolled records are retained. Export a backup before merging. If an imported record received a new ID due to a collision, use a fresh export from this device for future merges to avoid adding it twice. JSON import is supported; CSV is for spreadsheet export, not restore.

Students > Import JSON remains the existing full-data restore operation and replaces both lists. Use Potential > Import Potential JSON to merge only potential records.

3. Full student data backup and restore
On Active Students, Application or Withdraw, open the toolbar menu with the ellipsis:
- Export All Student Data (JSON) saves every student record across Active, Application, Withdraw and Potential, including profile photos and the complete Codable student fields. The export is not limited by the current search, filters or sort order.
- Import Full Backup (JSON) accepts this app's full JSON export. It previews the record count and requires confirmation before replacing all records on this device. Export a backup first if you need to retain the current data. Potential-only files should be imported from Potential instead.

INSTALL / UPDATE
Open CityUStudentMonitor.xcodeproj in Xcode. Keep the existing bundle identifier com.cityu.studentmonitor and signing team. Build and run on iPhone or My Mac (Mac Catalyst). Do not uninstall the current app, since its saved data should be retained by updating the same app. Back up current data with Active Students > Export All Student Data (JSON) before installation.
Version 1.3.2 is installed on the Mac and was built, installed and launched on the paired iPhone through Xcode. The Android package is separate and is not modified by this native iPhone/Mac project.

VALIDATION
Xcode 27.2 built the Mac Catalyst app and installed and launched the iPhone app on the paired device. The Mac app was launched and its full-data import/export menu verified. No automated tests were run for this update.
Run Tests/run-checks.sh on a Mac with Xcode. Tests/run-export-checks.sh checks PDF and CSV rendering and writes only temporary synthetic output.

DATA RETAINED
Saved-Students.json remains the original 52-record fixture. Source/Resources/students.json remains the original 48-record starter dataset. The existing pre-update Mac/iPhone backup snapshots are retained unchanged. An existing installation reads its saved students.json; a fresh installation starts from the bundled dataset.
Previous profile photos, Malay reminders, ex-gratia, withdrawal reports, course filters and potential/enrolled separation remain available.

AUTOMATED INSTALL AND SSD BACKUP
Connect and unlock your iPhone and mount Samsung SSD Mario. Double-click Update-iPhone-Mac-and-Backup.command from the extracted project folder. It backs up the current Mac/iPhone student data, builds signed updates using your existing Xcode signing team, installs without uninstalling, checks student data remains unchanged and verifies SSD backups with SHA-256. If signing or device access fails, the result file states which steps completed. Allow signing-key access if macOS requests it. The updater itself has been syntax checked; its installation steps could not run in this restricted session.

DASHBOARD INTAKE SORT UPDATE
Needs Attention now defaults to intake, oldest first, with names A-Z within each intake. Each attention card shows its intake. Sorting occurs before the existing eight-record dashboard limit. The toolbar still lets you select another sort order. Missing or unrecognised intake values appear after valid dated intakes. This source update still requires installation.

WITHDRAWN STUDENTS IN NEEDS ATTENTION
Withdrawn students are now excluded from dashboard Needs Attention before sorting and applying the eight-record limit. When no eligible students need attention, the section is hidden. Intake sorting remains oldest first, then names A-Z. Other dashboard counts and reports are unchanged.
