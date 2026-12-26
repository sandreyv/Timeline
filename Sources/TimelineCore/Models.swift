import Foundation

public struct TimelineDocument: Codable, Equatable {
    public var schemaVersion: Int
    public var areas: [TimelineArea]
    public var projects: [TimelineProject]
    public var tasks: [TimelineTask]
    public var updatedAt: Date

    public init(
        schemaVersion: Int = 1,
        areas: [TimelineArea] = [],
        projects: [TimelineProject] = [],
        tasks: [TimelineTask] = [],
        updatedAt: Date = Date()
    ) {
        self.schemaVersion = schemaVersion
        self.areas = areas
        self.projects = projects
        self.tasks = tasks
        self.updatedAt = updatedAt
    }
}

public struct TimelineArea: Identifiable, Codable, Equatable, Hashable {
    public var id: UUID
    public var name: String
    public var symbolName: String
    public var colorHex: String
    public var sortOrder: Int

    public init(
        id: UUID = UUID(),
        name: String,
        symbolName: String = "rectangle.3.group",
        colorHex: String = "#4D8BFF",
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.symbolName = symbolName
        self.colorHex = colorHex
        self.sortOrder = sortOrder
    }
}

public enum ProjectStatus: String, CaseIterable, Codable, Identifiable {
    case active
    case paused
    case completed

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .active:
            return "Active"
        case .paused:
            return "Paused"
        case .completed:
            return "Completed"
        }
    }
}

public struct TimelineProject: Identifiable, Codable, Equatable, Hashable {
    public var id: UUID
    public var areaID: UUID
    public var title: String
    public var status: ProjectStatus
    public var notes: String
    public var colorHex: String
    public var sortOrder: Int

    public init(
        id: UUID = UUID(),
        areaID: UUID,
        title: String,
        status: ProjectStatus = .active,
        notes: String = "",
        colorHex: String = "#4D8BFF",
        sortOrder: Int = 0
    ) {
        self.id = id
        self.areaID = areaID
        self.title = title
        self.status = status
        self.notes = notes
        self.colorHex = colorHex
        self.sortOrder = sortOrder
    }
}

public struct TimelineTask: Identifiable, Codable, Equatable, Hashable {
    public var id: UUID
    public var projectID: UUID
    public var parentTaskID: UUID?
    public var title: String
    public var notes: String
    public var startDate: Date?
    public var dueDate: Date?
    public var isCompleted: Bool
    public var completedAt: Date?
    public var tags: [String]
    public var sortOrder: Int

    public init(
        id: UUID = UUID(),
        projectID: UUID,
        parentTaskID: UUID? = nil,
        title: String,
        notes: String = "",
        startDate: Date? = nil,
        dueDate: Date? = nil,
        isCompleted: Bool = false,
        completedAt: Date? = nil,
        tags: [String] = [],
        sortOrder: Int = 0
    ) {
        self.id = id
        self.projectID = projectID
        self.parentTaskID = parentTaskID
        self.title = title
        self.notes = notes
        self.startDate = startDate
        self.dueDate = dueDate
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.tags = tags
        self.sortOrder = sortOrder
    }

    public var hasDateRange: Bool {
        startDate != nil || dueDate != nil
    }

    public var effectiveStartDate: Date? {
        switch (startDate, dueDate) {
        case let (start?, due?):
            return min(start, due)
        default:
            return startDate ?? dueDate
        }
    }

    public var effectiveEndDate: Date? {
        switch (startDate, dueDate) {
        case let (start?, due?):
            return max(start, due)
        default:
            return dueDate ?? startDate
        }
    }
}

public enum TimelineScope: Equatable, Hashable {
    case all
    case area(UUID)
    case project(UUID)
}

public enum TimelineZoom: String, CaseIterable, Identifiable {
    case week
    case month
    case quarter
    case halfYear
    case year
    case all

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .week:
            return "Week"
        case .month:
            return "Month"
        case .quarter:
            return "Quarter"
        case .halfYear:
            return "Half-year"
        case .year:
            return "Year"
        case .all:
            return "All"
        }
    }

    public var dayCount: Int? {
        switch self {
        case .week:
            return 7
        case .month:
            return 31
        case .quarter:
            return 92
        case .halfYear:
            return 183
        case .year:
            return 365
        case .all:
            return nil
        }
    }
}
