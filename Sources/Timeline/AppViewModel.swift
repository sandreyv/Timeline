import Foundation
import SwiftUI
import TimelineCore

enum AppScope: Hashable, Identifiable {
    case all
    case area(UUID)
    case project(UUID)

    var id: String {
        switch self {
        case .all:
            return "all"
        case .area(let id):
            return "area-\(id.uuidString)"
        case .project(let id):
            return "project-\(id.uuidString)"
        }
    }
}

enum TimelineSheet: Identifiable {
    case newArea
    case newProject
    case newTask(parentID: UUID?)
    case editTask(UUID)

    var id: String {
        switch self {
        case .newArea:
            return "new-area"
        case .newProject:
            return "new-project"
        case .newTask(let parentID):
            return "new-task-\(parentID?.uuidString ?? "root")"
        case .editTask(let id):
            return "edit-task-\(id.uuidString)"
        }
    }
}

@MainActor
final class TimelineViewModel: ObservableObject {
    @Published var document: TimelineDocument
    @Published var selectedScope: AppScope = .all
    @Published var camera = TimelineCamera(centerDate: Date(), pixelsPerDay: 10)
    @Published var assistantViewport = TimelineViewport(width: 1200, height: 700)
    @Published var displayLevel: TimelineDisplayLevel = .areas
    @Published var activeSheet: TimelineSheet?
    @Published var storeMessage: String?

    let store: TimelineStore
    private let calendar: Calendar

    init(store: TimelineStore = TimelineStore(), calendar: Calendar = .current) {
        self.store = store
        self.calendar = calendar

        do {
            document = try store.loadOrCreate()
        } catch {
            let backupURL = store.backupUnreadableFile()
            document = TimelineSeed.make(calendar: calendar)
            if let backupURL {
                storeMessage = "Timeline data could not be read. A backup was saved as \(backupURL.lastPathComponent), and a temporary seed is open."
            } else {
                storeMessage = "Timeline data could not be read. A temporary seed is open, and the next edit will save a clean JSON file."
            }
        }
    }

    var sortedAreas: [TimelineArea] {
        document.areas.sorted {
            if $0.sortOrder == $1.sortOrder {
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            return $0.sortOrder < $1.sortOrder
        }
    }

    var sortedProjects: [TimelineProject] {
        document.projects.sorted {
            if $0.sortOrder == $1.sortOrder {
                return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }
            return $0.sortOrder < $1.sortOrder
        }
    }

    var displayTasks: [TimelineTask] {
        tasks(for: selectedScope)
    }

    func tasks(for scope: AppScope) -> [TimelineTask] {
        scopedTasks(for: scope, includeCompleted: true)
    }

    var activeBounds: DateInterval? {
        TimelineAnalyzer.activeBounds(for: scopedTasks(for: selectedScope, includeCompleted: true))
    }

    var projection: TimelineProjection {
        TimelineAnalyzer.projection(
            in: coreScopeForSelection(),
            document: projectionDocument(),
            zoom: .all,
            now: Date(),
            calendar: calendar
        )
    }

    var noDateNodes: [TimelineNode] {
        TimelineAnalyzer.projection(
            in: .all,
            document: document,
            zoom: .all,
            now: Date(),
            calendar: calendar
        )
        .undatedNodes
    }

    func layout(for viewport: TimelineViewport) -> TimelineAxisLayout {
        layout(for: projection, viewport: viewport)
    }

    func layout(for projection: TimelineProjection, viewport: TimelineViewport) -> TimelineAxisLayout {
        TimelineLayoutEngine.layout(
            projection: projection,
            camera: camera,
            viewport: viewport,
            displayLevel: displayLevel,
            calendar: calendar
        )
    }

    func updateAssistantViewport(_ viewport: TimelineViewport) {
        assistantViewport = viewport
    }

    func panTimeline(xDelta: Double, in viewport: TimelineViewport) {
        camera = camera.pannedBy(xDelta: xDelta, in: viewport)
    }

    func zoomTimeline(factor: Double, anchorX: Double, in viewport: TimelineViewport) {
        camera = camera.zoomed(by: factor, anchorX: anchorX, in: viewport)
    }

    func zoomIn(in viewport: TimelineViewport) {
        camera = camera.zoomed(by: 1.55, anchorX: viewport.width / 2, in: viewport)
    }

    func zoomOut(in viewport: TimelineViewport) {
        camera = camera.zoomed(by: 1 / 1.55, anchorX: viewport.width / 2, in: viewport)
    }

    func centerToday() {
        camera = TimelineCamera(centerDate: Date(), pixelsPerDay: camera.pixelsPerDay)
    }

    func fitActiveTasks(in viewport: TimelineViewport) {
        if let interval = TimelineLayoutEngine.activeFitInterval(for: projection) {
            camera = TimelineCamera.fitting(interval: interval, viewport: viewport)
        } else {
            camera = TimelineCamera(centerDate: Date(), pixelsPerDay: 10)
        }
    }

    func zoomIntoCluster(_ cluster: TimelineCluster, viewport: TimelineViewport) {
        camera = TimelineCamera.fitting(interval: cluster.interval, viewport: viewport, paddingRatio: 0.32)
    }

    var scopeTitle: String {
        switch selectedScope {
        case .all:
            return "All Timeline"
        case .area(let id):
            return area(id)?.name ?? "Area"
        case .project(let id):
            return project(id)?.title ?? "Project"
        }
    }

    var scopeIcon: String {
        switch selectedScope {
        case .all:
            return "point.topleft.down.curvedto.point.bottomright.up"
        case .area(let id):
            return area(id)?.symbolName ?? "rectangle.3.group"
        case .project:
            return "circle.dotted"
        }
    }

    var selectedTint: Color {
        switch selectedScope {
        case .area(let id):
            return Color(hex: area(id)?.colorHex ?? "#4D8BFF")
        case .project(let id):
            return Color(hex: project(id)?.colorHex ?? "#4D8BFF")
        default:
            return TimelineTheme.accent
        }
    }

    func projects(for areaID: UUID) -> [TimelineProject] {
        sortedProjects.filter { $0.areaID == areaID }
    }

    func area(_ id: UUID) -> TimelineArea? {
        document.areas.first { $0.id == id }
    }

    func project(_ id: UUID) -> TimelineProject? {
        document.projects.first { $0.id == id }
    }

    func projectCompletionRatio(_ projectID: UUID) -> Double {
        let projectTasks = document.tasks.filter { $0.projectID == projectID }
        guard !projectTasks.isEmpty else { return 0 }
        let completed = projectTasks.filter(\.isCompleted).count
        return min(1, max(0, Double(completed) / Double(projectTasks.count)))
    }

    func task(_ id: UUID) -> TimelineTask? {
        document.tasks.first { $0.id == id }
    }

    func projectTitle(for projectID: UUID) -> String {
        project(projectID)?.title ?? "No project"
    }

    func areaTitle(for projectID: UUID) -> String {
        guard let project = project(projectID), let area = area(project.areaID) else {
            return "No area"
        }
        return area.name
    }

    func projectTint(for projectID: UUID) -> Color {
        Color(hex: project(projectID)?.colorHex ?? "#4D8BFF")
    }

    func children(of taskID: UUID) -> [TimelineTask] {
        TimelineAnalyzer.children(of: taskID, tasks: displayTasks)
    }

    func topLevelTasks() -> [TimelineTask] {
        TimelineAnalyzer.topLevelTasks(in: displayTasks)
    }

    func undatedTasks() -> [TimelineTask] {
        displayTasks.filter { !$0.hasDateRange }
    }

    func datedTopLevelTasks() -> [TimelineTask] {
        topLevelTasks().filter(\.hasDateRange)
    }

    func descendantWeight(for taskID: UUID) -> TimelineTaskWeight {
        TimelineAnalyzer.weight(for: taskID, tasks: displayTasks)
    }

    func visibleProjects() -> [TimelineProject] {
        let coreScope = coreScopeForSelection()
        return TimelineAnalyzer.projects(in: coreScope, document: document)
    }

    func datedOpenTasks(for projectID: UUID) -> [TimelineTask] {
        document.tasks
            .filter { $0.projectID == projectID && !$0.isCompleted && $0.hasDateRange }
    }

    func defaultAreaIDForNewProject() -> UUID? {
        switch selectedScope {
        case .area(let areaID):
            return area(areaID)?.id ?? sortedAreas.first?.id
        case .project(let projectID):
            if let project = project(projectID), let matchedArea = area(project.areaID) {
                return matchedArea.id
            }
            return sortedAreas.first?.id
        case .all:
            return sortedAreas.first?.id
        }
    }

    func sourceTask(for node: TimelineNode) -> TimelineTask? {
        guard let taskID = node.taskID else {
            return nil
        }
        return task(taskID)
    }

    func defaultProjectID(parentTaskID: UUID?) -> UUID? {
        if let parentTaskID, let parent = task(parentTaskID) {
            return parent.projectID
        }

        if case .project(let projectID) = selectedScope {
            return projectID
        }

        if case .area(let areaID) = selectedScope {
            return projects(for: areaID).first?.id
        }

        return sortedProjects.first?.id
    }

    func openNode(_ node: TimelineNode) {
        switch node.kind {
        case .area:
            selectedScope = .area(node.sourceID)
        case .project:
            selectedScope = .project(node.sourceID)
        case .task, .subtask:
            if let taskID = node.taskID {
                activeSheet = .editTask(taskID)
            }
        }
    }

    func openNoDateNode(_ node: TimelineNode) {
        openNode(node)
    }

    func isSelectedNoDateNode(_ node: TimelineNode) -> Bool {
        switch (selectedScope, node.kind) {
        case (.area(let selectedID), .area):
            return selectedID == node.sourceID
        case (.project(let selectedID), .project):
            return selectedID == node.sourceID
        default:
            return false
        }
    }

    func createArea(name: String, symbolName: String, colorHex: String) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { return }
        let cleanSymbol = symbolName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanColor = colorHex.trimmingCharacters(in: .whitespacesAndNewlines)
        let area = TimelineArea(
            name: cleanName,
            symbolName: cleanSymbol.isEmpty ? "rectangle.3.group" : cleanSymbol,
            colorHex: cleanColor.isEmpty ? "#4D8BFF" : cleanColor,
            sortOrder: document.areas.count
        )
        document.areas.append(area)
        selectedScope = .area(area.id)
        save()
    }

    func createProject(title: String, areaID: UUID, notes: String) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty, area(areaID) != nil else { return }
        let project = TimelineProject(
            areaID: areaID,
            title: cleanTitle,
            notes: notes,
            colorHex: area(areaID)?.colorHex ?? "#4D8BFF",
            sortOrder: document.projects.count
        )
        document.projects.append(project)
        selectedScope = .project(project.id)
        save()
    }

    @discardableResult
    func upsertTask(
        id: UUID?,
        projectID: UUID,
        parentTaskID: UUID?,
        title: String,
        notes: String,
        startDate: Date?,
        dueDate: Date?,
        tags: [String]
    ) -> UUID? {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty, project(projectID) != nil else { return nil }

        let normalizedStart: Date?
        let normalizedDue: Date?
        if let startDate, let dueDate, startDate > dueDate {
            normalizedStart = dueDate
            normalizedDue = startDate
        } else {
            normalizedStart = startDate
            normalizedDue = dueDate
        }

        if let id, let index = document.tasks.firstIndex(where: { $0.id == id }) {
            let previousProjectID = document.tasks[index].projectID
            document.tasks[index].projectID = projectID
            document.tasks[index].parentTaskID = parentTaskID
            document.tasks[index].title = cleanTitle
            document.tasks[index].notes = notes
            document.tasks[index].startDate = normalizedStart
            document.tasks[index].dueDate = normalizedDue
            document.tasks[index].tags = tags

            if projectID != previousProjectID {
                let childIDs = descendantIDs(of: id)
                for childIndex in document.tasks.indices where childIDs.contains(document.tasks[childIndex].id) {
                    document.tasks[childIndex].projectID = projectID
                }
            }

            save()
            return id
        } else {
            let task = TimelineTask(
                projectID: projectID,
                parentTaskID: parentTaskID,
                title: cleanTitle,
                notes: notes,
                startDate: normalizedStart,
                dueDate: normalizedDue,
                tags: tags,
                sortOrder: document.tasks.count
            )
            document.tasks.append(task)
            save()
            return task.id
        }
    }

    func createSubtasks(parentTaskID: UUID, projectID: UUID, items: [(title: String, isCompleted: Bool)]) {
        let cleanItems = items
            .map { (title: $0.title.trimmingCharacters(in: .whitespacesAndNewlines), isCompleted: $0.isCompleted) }
            .filter { !$0.title.isEmpty }
        guard !cleanItems.isEmpty else { return }
        guard document.tasks.contains(where: { $0.id == parentTaskID && $0.projectID == projectID }) else { return }

        for item in cleanItems {
            let isCompleted = item.isCompleted
            document.tasks.append(
                TimelineTask(
                    projectID: projectID,
                    parentTaskID: parentTaskID,
                    title: item.title,
                    isCompleted: isCompleted,
                    completedAt: isCompleted ? Date() : nil,
                    sortOrder: document.tasks.count
                )
            )
        }
        save()
    }

    func toggleCompletion(_ taskID: UUID) {
        guard let index = document.tasks.firstIndex(where: { $0.id == taskID }) else {
            return
        }

        document.tasks[index].isCompleted.toggle()
        document.tasks[index].completedAt = document.tasks[index].isCompleted ? Date() : nil
        save()
    }

    func deleteTask(_ taskID: UUID) {
        let idsToDelete = descendantIDs(of: taskID).union([taskID])
        document.tasks.removeAll { idsToDelete.contains($0.id) }
        save()
    }

    func assistantSnapshot() -> TimelineAssistantSnapshot {
        TimelineAssistantSnapshotBuilder.snapshot(
            document: document,
            scope: coreScopeForSelection(),
            displayLevel: displayLevel,
            camera: camera,
            viewport: assistantViewport
        )
    }

    func applyMutationProposal(_ proposal: TimelineMutationProposal, selectedOperationIDs: Set<String>) throws {
        let nextDocument = try TimelineMutationApplicator.applying(
            proposal: proposal,
            selectedOperationIDs: selectedOperationIDs,
            to: document
        )
        document = nextDocument
        do {
            try store.save(document)
            storeMessage = nil
        } catch {
            storeMessage = "Could not save Timeline data: \(error.localizedDescription)"
            throw error
        }
    }

    private func scopedTasks(includeCompleted: Bool) -> [TimelineTask] {
        scopedTasks(for: selectedScope, includeCompleted: includeCompleted)
    }

    private func scopedTasks(for scope: AppScope, includeCompleted: Bool) -> [TimelineTask] {
        TimelineAnalyzer.tasks(
            in: coreScope(for: scope),
            document: document,
            includeCompleted: includeCompleted
        )
    }

    private func coreScopeForSelection() -> TimelineScope {
        coreScope(for: selectedScope)
    }

    private func coreScope(for scope: AppScope) -> TimelineScope {
        switch scope {
        case .area(let id):
            return .area(id)
        case .project(let id):
            return .project(id)
        default:
            return .all
        }
    }

    private func projectionDocument() -> TimelineDocument {
        document
    }

    private func descendantIDs(of taskID: UUID) -> Set<UUID> {
        var visited: Set<UUID> = [taskID]
        var descendants: Set<UUID> = []
        var queue = [taskID]
        while !queue.isEmpty {
            let current = queue.removeFirst()
            for task in document.tasks where task.parentTaskID == current {
                if visited.insert(task.id).inserted {
                    descendants.insert(task.id)
                    queue.append(task.id)
                }
            }
        }
        return descendants
    }

    private func save() {
        document.updatedAt = Date()
        do {
            try store.save(document)
            storeMessage = nil
        } catch {
            storeMessage = "Could not save Timeline data: \(error.localizedDescription)"
        }
    }
}
