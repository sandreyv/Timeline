import Foundation

public enum TimelineSeed {
    public static func make(calendar: Calendar = .current, now: Date = Date()) -> TimelineDocument {
        let today = calendar.startOfDay(for: now)
        let relocationID = UUID()
        let workID = UUID()
        let personalID = UUID()

        let docsID = UUID()
        let portfolioID = UUID()
        let savingsID = UUID()
        let healthID = UUID()
        let launchID = UUID()
        let studyID = UUID()

        let bankStatementsID = UUID()

        let areas = [
            TimelineArea(
                id: relocationID,
                name: "Relocation",
                symbolName: "globe.europe.africa.fill",
                colorHex: "#4D8BFF",
                sortOrder: 0
            ),
            TimelineArea(
                id: workID,
                name: "Work",
                symbolName: "briefcase.fill",
                colorHex: "#5C9D78",
                sortOrder: 1
            ),
            TimelineArea(
                id: personalID,
                name: "Personal",
                symbolName: "person.crop.circle.fill",
                colorHex: "#D9798D",
                sortOrder: 2
            )
        ]

        let projects = [
            TimelineProject(id: docsID, areaID: relocationID, title: "Documents", notes: "Visa, bank statements, and applications", colorHex: "#4D8BFF", sortOrder: 0),
            TimelineProject(id: portfolioID, areaID: relocationID, title: "Portfolio", notes: "Prepare case studies and CV package", colorHex: "#8C6BE8", sortOrder: 1),
            TimelineProject(id: savingsID, areaID: relocationID, title: "Savings", notes: "Financial runway and deposits", colorHex: "#C49A3A", sortOrder: 2),
            TimelineProject(id: healthID, areaID: relocationID, title: "Health", notes: "Checkups before moving", colorHex: "#54A876", sortOrder: 3),
            TimelineProject(id: launchID, areaID: workID, title: "Timeline Release", notes: "Ship v0.2 macOS app", colorHex: "#5C9D78", sortOrder: 0),
            TimelineProject(id: studyID, areaID: personalID, title: "Language Study", notes: "Daily reading and flashcards", colorHex: "#D9798D", sortOrder: 0)
        ]

        let tasks = [
            TimelineTask(
                id: bankStatementsID,
                projectID: docsID,
                title: "Bank statements and accounts",
                notes: "Collect signed balance letters for every account",
                startDate: today,
                dueDate: addDays(14, to: today, calendar: calendar),
                tags: ["visa"],
                sortOrder: 0
            ),
            TimelineTask(projectID: docsID, parentTaskID: bankStatementsID, title: "Checking account", dueDate: addDays(4, to: today, calendar: calendar), tags: ["bank"], sortOrder: 0),
            TimelineTask(projectID: docsID, parentTaskID: bankStatementsID, title: "Savings account", dueDate: addDays(7, to: today, calendar: calendar), tags: ["bank"], sortOrder: 1),
            TimelineTask(projectID: docsID, parentTaskID: bankStatementsID, title: "Tax residency certificate", dueDate: addDays(10, to: today, calendar: calendar), tags: ["bank"], sortOrder: 2),
            TimelineTask(projectID: docsID, title: "Book visa appointment", startDate: addDays(17, to: today, calendar: calendar), dueDate: addDays(45, to: today, calendar: calendar), tags: ["visa"], sortOrder: 1),
            TimelineTask(projectID: portfolioID, title: "Compile case studies into PDF", startDate: addDays(3, to: today, calendar: calendar), dueDate: addDays(28, to: today, calendar: calendar), tags: ["portfolio"], sortOrder: 0),
            TimelineTask(projectID: savingsID, title: "Build 6-month runway", startDate: today, dueDate: addDays(150, to: today, calendar: calendar), tags: ["finance"], sortOrder: 0),
            TimelineTask(projectID: healthID, title: "Annual health checkup", startDate: addDays(2, to: today, calendar: calendar), dueDate: addDays(21, to: today, calendar: calendar), tags: ["health"], sortOrder: 0),
            TimelineTask(projectID: healthID, title: "Review lab results", dueDate: addDays(24, to: today, calendar: calendar), tags: ["health"], sortOrder: 1),
            TimelineTask(projectID: launchID, title: "Polish SwiftUI canvas", dueDate: today, tags: ["release"], sortOrder: 0),
            TimelineTask(projectID: launchID, title: "Run tests and checks", dueDate: addDays(1, to: today, calendar: calendar), tags: ["release"], sortOrder: 1),
            TimelineTask(projectID: studyID, title: "Review vocabulary flashcards", tags: ["habit"], sortOrder: 0)
        ]

        return TimelineDocument(areas: areas, projects: projects, tasks: tasks, updatedAt: now)
    }

    private static func addDays(_ days: Int, to date: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date.addingTimeInterval(TimeInterval(days) * 60 * 60 * 24)
    }
}
