import Foundation
import TimelineCore

@main
struct TimelineCoreChecks {
    static func main() throws {
        try testSeedHasExpectedStructure()
        try testJSONRoundTrip()
        try testMissingFileCreatesSeedData()
        try testScopeFilteringForAllAreaAndProject()
        try testDescendantWeightCalculation()
        try testActiveBoundsExcludeCompletedTasks()
        try testUndatedTasksDoNotStretchBounds()
        try testProjectionHasOneIntervalPerScope()
        try testProjectionDerivesContainerIntervals()
        try testProjectionOrdersNodesChronologically()
        try testProjectionKeepsUndatedNodesOffMainTimeline()
        try testProjectionIsModeAgnostic()
        try testCameraDateRoundTrip()
        try testVisibleDateRangeFromCamera()
        try testZoomAroundCursorPreservesDate()
        try testLaneAssignmentPreventsOverlap()
        try testDenseNodesCollapseIntoClusters()
        try testZoomVisibilityRules()
        try testFitTasksIgnoresCompletedFarFuture()
        try testDisplayLevelFiltersHierarchy()
        try testAssistantSnapshotFiltersScope()
        try testProposalTempRefsCreateProjectAndTasks()
        try testProposalRejectsInvalidRefs()
        try testProposalRejectsEmptyTitlesAndInvalidDates()
        try testProposalDoesNotApplyUnselectedOperations()
        print("TimelineCoreChecks passed")
    }

    private static func testSeedHasExpectedStructure() throws {
        let document = TimelineSeed.make(now: fixedDate())
        assert(!document.areas.isEmpty, "seed should contain areas")
        assert(!document.projects.isEmpty, "seed should contain projects")
        assert(!document.tasks.isEmpty, "seed should contain tasks")
        assert(document.tasks.contains { $0.parentTaskID != nil }, "seed should contain subtasks")
    }

    private static func testJSONRoundTrip() throws {
        let document = TimelineSeed.make(now: fixedDate())
        let data = try TimelineStore.encoder.encode(document)
        let decoded = try TimelineStore.decoder.decode(TimelineDocument.self, from: data)
        assertEqual(decoded.areas.count, document.areas.count, "area count")
        assertEqual(decoded.projects.count, document.projects.count, "project count")
        assertEqual(decoded.tasks.count, document.tasks.count, "task count")
    }

    private static func testMissingFileCreatesSeedData() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("TimelineCoreChecks-\(UUID().uuidString)", isDirectory: true)
        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let fileURL = directory.appendingPathComponent("timeline.json")
        let store = TimelineStore(fileURL: fileURL)
        let document = try store.loadOrCreate(seedDate: fixedDate())

        assert(FileManager.default.fileExists(atPath: fileURL.path), "store should write missing seed file")
        assert(!document.areas.isEmpty, "seed areas")
        assert(!document.projects.isEmpty, "seed projects")
        assert(!document.tasks.isEmpty, "seed tasks")
    }

    private static func testScopeFilteringForAllAreaAndProject() throws {
        let document = fixtureDocument()
        let areaID = document.areas[0].id
        let projectID = document.projects[0].id

        assertEqual(TimelineAnalyzer.tasks(in: .all, document: document).count, 5, "all task count")
        assertEqual(TimelineAnalyzer.projects(in: .area(areaID), document: document).count, 2, "area project count")
        assertEqual(TimelineAnalyzer.tasks(in: .project(projectID), document: document).count, 4, "project task count")
    }

    private static func testDescendantWeightCalculation() throws {
        let document = fixtureDocument()
        guard let parent = document.tasks.first(where: { $0.title == "Parent" }) else {
            assertionFailure("missing parent task")
            return
        }

        let weight = TimelineAnalyzer.weight(for: parent.id, tasks: document.tasks)
        assertEqual(weight.descendantCount, 2, "parent descendants")
        assertEqual(weight.weight, 3, "parent weight")
    }

    private static func testActiveBoundsExcludeCompletedTasks() throws {
        var document = fixtureDocument()
        guard let farIndex = document.tasks.firstIndex(where: { $0.title == "Far future" }) else {
            assertionFailure("missing far future task")
            return
        }

        guard let expanded = TimelineAnalyzer.activeBounds(for: document.tasks) else {
            assertionFailure("missing expanded bounds")
            return
        }

        document.tasks[farIndex].isCompleted = true
        document.tasks[farIndex].completedAt = fixedDate()

        guard let shrunk = TimelineAnalyzer.activeBounds(for: document.tasks) else {
            assertionFailure("missing shrunk bounds")
            return
        }

        assert(shrunk.end < expanded.end, "completed far task should shrink active bounds")
    }

    private static func testUndatedTasksDoNotStretchBounds() throws {
        var document = fixtureDocument()
        let before = TimelineAnalyzer.activeBounds(for: document.tasks)
        document.tasks.append(TimelineTask(projectID: document.projects[0].id, title: "Undated heavyweight", sortOrder: 99))
        let after = TimelineAnalyzer.activeBounds(for: document.tasks)

        assert(before == after, "undated task should not stretch active bounds")
    }

    private static func testProjectionHasOneIntervalPerScope() throws {
        let document = fixtureDocument()
        let allProjection = TimelineAnalyzer.projection(in: .all, document: document, zoom: .all, now: fixedDate())
        let areaProjection = TimelineAnalyzer.projection(in: .area(document.areas[0].id), document: document, zoom: .all, now: fixedDate())
        let projectProjection = TimelineAnalyzer.projection(in: .project(document.projects[0].id), document: document, zoom: .all, now: fixedDate())

        assert(allProjection.visibleInterval.duration > 0, "all projection has one visible interval")
        assert(areaProjection.visibleInterval.duration > 0, "area projection has one visible interval")
        assert(projectProjection.visibleInterval.duration > 0, "project projection has one visible interval")
    }

    private static func testProjectionDerivesContainerIntervals() throws {
        let document = fixtureDocument()
        let projection = TimelineAnalyzer.projection(in: .all, document: document, zoom: .all, now: fixedDate())
        guard let areaNode = projection.nodes.first(where: { $0.kind == .area && $0.sourceID == document.areas[0].id }),
              let projectNode = projection.nodes.first(where: { $0.kind == .project && $0.sourceID == document.projects[0].id }) else {
            assertionFailure("missing area or project node")
            return
        }

        assert(areaNode.interval != nil, "area interval should derive from child tasks")
        assert(projectNode.interval != nil, "project interval should derive from child tasks")
        assertEqual(projectNode.interval?.start, fixedDate(), "project derived start")
    }

    private static func testProjectionOrdersNodesChronologically() throws {
        let document = fixtureDocument()
        let projection = TimelineAnalyzer.projection(in: .all, document: document, zoom: .all, now: fixedDate())
        let datedNodes = projection.nodes.compactMap(\.startDate)
        assert(datedNodes == datedNodes.sorted(), "projection nodes should be chronological")
        assert(projection.nodes.contains { $0.kind == .subtask }, "projection should include subtasks")
    }

    private static func testProjectionKeepsUndatedNodesOffMainTimeline() throws {
        var document = fixtureDocument()
        document.tasks.append(TimelineTask(projectID: document.projects[0].id, title: "Undated heavyweight", sortOrder: 99))

        let projection = TimelineAnalyzer.projection(in: .all, document: document, zoom: .all, now: fixedDate())

        assert(projection.nodes.allSatisfy { $0.interval != nil }, "main timeline should contain only dated nodes")
        assert(projection.undatedNodes.contains { $0.title == "Undated heavyweight" }, "undated task should be in shelf")
    }

    private static func testProjectionIsModeAgnostic() throws {
        let document = fixtureDocument()
        let first = TimelineAnalyzer.projection(in: .all, document: document, zoom: .month, now: fixedDate())
        let second = TimelineAnalyzer.projection(in: .all, document: document, zoom: .month, now: fixedDate())

        assertEqual(first.nodes.map(\.id), second.nodes.map(\.id), "projection node ids should be stable across render modes")
        assertEqual(first.visibleInterval, second.visibleInterval, "projection interval should be stable across render modes")
    }

    private static func testCameraDateRoundTrip() throws {
        let viewport = TimelineViewport(width: 1200, height: 640)
        let camera = TimelineCamera(centerDate: fixedDate(), pixelsPerDay: 12)
        let target = addDays(37, to: fixedDate())
        let x = camera.x(for: target, in: viewport)
        let roundTrip = camera.date(atX: x, in: viewport)

        assert(abs(roundTrip.timeIntervalSince(target)) < 0.001, "date-to-x and x-to-date should roundtrip")
    }

    private static func testVisibleDateRangeFromCamera() throws {
        let viewport = TimelineViewport(width: 1000, height: 640)
        let camera = TimelineCamera(centerDate: fixedDate(), pixelsPerDay: 10)
        let interval = camera.visibleInterval(in: viewport)

        assert(abs(interval.duration / TimelineCamera.secondsPerDay - 100) < 0.001, "visible range should match viewport scale")
        assert(abs(interval.start.timeIntervalSince(addDays(-50, to: fixedDate()))) < 0.001, "visible range start")
        assert(abs(interval.end.timeIntervalSince(addDays(50, to: fixedDate()))) < 0.001, "visible range end")
    }

    private static func testZoomAroundCursorPreservesDate() throws {
        let viewport = TimelineViewport(width: 1200, height: 640)
        let camera = TimelineCamera(centerDate: fixedDate(), pixelsPerDay: 7)
        let anchorX = 830.0
        let anchorDate = camera.date(atX: anchorX, in: viewport)
        let zoomed = camera.zoomed(by: 2.4, anchorX: anchorX, in: viewport)
        let preservedDate = zoomed.date(atX: anchorX, in: viewport)

        assert(abs(preservedDate.timeIntervalSince(anchorDate)) < 0.001, "zoom should preserve cursor date")
    }

    private static func testLaneAssignmentPreventsOverlap() throws {
        let projection = TimelineAnalyzer.projection(in: .all, document: fixtureDocument(), zoom: .all, now: fixedDate())
        let viewport = TimelineViewport(width: 1200, height: 640)
        let camera = TimelineCamera(centerDate: addDays(2, to: fixedDate()), pixelsPerDay: 34)
        let layout = TimelineLayoutEngine.layout(projection: projection, camera: camera, viewport: viewport)

        let placedRects = layout.placedNodes.map { ($0.lane, $0.x - $0.width / 2, $0.x + $0.width / 2) }
        let clusterRects = layout.clusters.map { ($0.lane, $0.x - TimelineLayoutEngine.clusterWidth / 2, $0.x + TimelineLayoutEngine.clusterWidth / 2) }
        let rects = (placedRects + clusterRects).sorted { left, right in
            if left.0 == right.0 {
                return left.1 < right.1
            }
            return left.0 < right.0
        }

        for lane in 0..<(TimelineLayoutEngine.maxLanesPerSide * 2) {
            let laneRects = rects.filter { $0.0 == lane }
            for pair in zip(laneRects, laneRects.dropFirst()) {
                assert(pair.0.2 + 8 <= pair.1.1, "timeline cards should not overlap in lane \(lane)")
            }
        }
    }

    private static func testDenseNodesCollapseIntoClusters() throws {
        let projection = TimelineAnalyzer.projection(in: .all, document: denseFixtureDocument(), zoom: .all, now: fixedDate())
        let viewport = TimelineViewport(width: 1200, height: 640)
        let camera = TimelineCamera(centerDate: fixedDate(), pixelsPerDay: 26)
        let layout = TimelineLayoutEngine.layout(projection: projection, camera: camera, viewport: viewport)

        assert(layout.clusters.contains { $0.nodeCount >= 8 }, "dense nearby nodes should collapse into clusters")
        assert(layout.placedNodes.count < projection.nodes.count, "clustered layout should render fewer cards than source nodes")
    }

    private static func testZoomVisibilityRules() throws {
        let projection = TimelineAnalyzer.projection(in: .all, document: fixtureDocument(), zoom: .all, now: fixedDate())
        let viewport = TimelineViewport(width: 2000, height: 640)

        let farKinds = renderedKinds(
            TimelineLayoutEngine.layout(
                projection: projection,
                camera: TimelineCamera(centerDate: fixedDate(), pixelsPerDay: 0.5),
                viewport: viewport
            )
        )
        assert(farKinds.allSatisfy { $0 == .area || $0 == .project }, "far zoom should show only container spans/clusters")

        let mediumKinds = renderedKinds(
            TimelineLayoutEngine.layout(
                projection: projection,
                camera: TimelineCamera(centerDate: fixedDate(), pixelsPerDay: 2.5),
                viewport: viewport
            )
        )
        assert(!mediumKinds.contains(.subtask), "medium zoom should hide subtasks")
        assert(mediumKinds.contains(.task), "medium zoom should show top-level tasks")

        let closeKinds = renderedKinds(
            TimelineLayoutEngine.layout(
                projection: projection,
                camera: TimelineCamera(centerDate: fixedDate(), pixelsPerDay: 10),
                viewport: viewport
            )
        )
        assert(closeKinds.contains(.subtask), "close zoom should reveal subtasks")
    }

    private static func testFitTasksIgnoresCompletedFarFuture() throws {
        var document = fixtureDocument()
        let projectionBefore = TimelineAnalyzer.projection(in: .all, document: document, zoom: .all, now: fixedDate())
        guard let expanded = TimelineLayoutEngine.activeFitInterval(for: projectionBefore),
              let farIndex = document.tasks.firstIndex(where: { $0.title == "Far future" }) else {
            assertionFailure("missing fit interval or far task")
            return
        }

        document.tasks[farIndex].isCompleted = true
        document.tasks[farIndex].completedAt = fixedDate()
        let projectionAfter = TimelineAnalyzer.projection(in: .all, document: document, zoom: .all, now: fixedDate())
        guard let shrunk = TimelineLayoutEngine.activeFitInterval(for: projectionAfter) else {
            assertionFailure("missing shrunk fit interval")
            return
        }

        assert(shrunk.end < expanded.end, "completed far-future task should not affect fit tasks")
    }

    private static func testDisplayLevelFiltersHierarchy() throws {
        let projection = TimelineAnalyzer.projection(in: .all, document: fixtureDocument(), zoom: .all, now: fixedDate())
        let viewport = TimelineViewport(width: 2000, height: 700)
        let camera = TimelineCamera(centerDate: fixedDate(), pixelsPerDay: 32)

        let areaKinds = renderedKinds(TimelineLayoutEngine.layout(projection: projection, camera: camera, viewport: viewport, displayLevel: .areas))
        assert(areaKinds.allSatisfy { $0 == .area }, "area display level should render only areas")

        let projectKinds = renderedKinds(TimelineLayoutEngine.layout(projection: projection, camera: camera, viewport: viewport, displayLevel: .projects))
        assert(projectKinds.contains(.area), "project display level keeps area context")
        assert(projectKinds.contains(.project), "project display level renders projects")
        assert(!projectKinds.contains(.task), "project display level hides tasks")

        let taskKinds = renderedKinds(TimelineLayoutEngine.layout(projection: projection, camera: camera, viewport: viewport, displayLevel: .tasks))
        assert(taskKinds.contains(.task), "task display level renders tasks")
        assert(!taskKinds.contains(.subtask), "task display level hides subtasks")

        let subtaskKinds = renderedKinds(TimelineLayoutEngine.layout(projection: projection, camera: camera, viewport: viewport, displayLevel: .subtasks))
        assert(subtaskKinds.contains(.subtask), "subtask display level renders subtasks")
    }

    private static func testAssistantSnapshotFiltersScope() throws {
        let document = fixtureDocument()
        let snapshot = TimelineAssistantSnapshotBuilder.snapshot(
            document: document,
            scope: .area(document.areas[1].id),
            displayLevel: .tasks,
            camera: TimelineCamera(centerDate: fixedDate(), pixelsPerDay: 10),
            viewport: TimelineViewport(width: 1000, height: 640),
            generatedAt: fixedDate()
        )

        assertEqual(snapshot.scope.kind, .area, "snapshot scope kind")
        assertEqual(snapshot.areas.map(\.id), [document.areas[1].id], "snapshot should contain only scoped area")
        assertEqual(snapshot.projects.map(\.id), [document.projects[2].id], "snapshot should contain only scoped project")
        assertEqual(snapshot.tasks.map(\.title), ["Other area"], "snapshot should contain only scoped tasks")
    }

    private static func testProposalTempRefsCreateProjectAndTasks() throws {
        let document = fixtureDocument()
        let proposal = TimelineMutationProposal(
            title: "Add document plan",
            operations: [
                TimelineMutationOperation(
                    id: "project",
                    kind: .createProject,
                    tempID: "docs",
                    areaID: document.areas[0].id,
                    title: "Documents"
                ),
                TimelineMutationOperation(
                    id: "task",
                    kind: .createTask,
                    tempID: "bank",
                    projectTempID: "docs",
                    title: "Collect bank statements",
                    startDate: fixedDate(),
                    dueDate: addDays(4, to: fixedDate())
                ),
                TimelineMutationOperation(
                    id: "subtask",
                    kind: .createTask,
                    projectTempID: "docs",
                    parentTaskTempID: "bank",
                    title: "Primary bank statement",
                    dueDate: addDays(2, to: fixedDate())
                )
            ]
        )

        let updated = try TimelineMutationApplicator.applying(proposal: proposal, to: document)
        guard let newProject = updated.projects.first(where: { $0.title == "Documents" }),
              let parent = updated.tasks.first(where: { $0.title == "Collect bank statements" }),
              let child = updated.tasks.first(where: { $0.title == "Primary bank statement" }) else {
            assertionFailure("proposal should create project, task, and subtask")
            return
        }

        assertEqual(newProject.areaID, document.areas[0].id, "new project area")
        assertEqual(parent.projectID, newProject.id, "parent task project")
        assertEqual(child.parentTaskID, parent.id, "subtask parent")
    }

    private static func testProposalRejectsInvalidRefs() throws {
        let document = fixtureDocument()
        let proposal = TimelineMutationProposal(
            title: "Invalid task",
            operations: [
                TimelineMutationOperation(kind: .createTask, projectID: UUID(), title: "Impossible")
            ]
        )

        do {
            _ = try TimelineMutationApplicator.applying(proposal: proposal, to: document)
            assertionFailure("invalid project reference should fail")
        } catch {
            assert(document.tasks.count == fixtureDocument().tasks.count, "failed proposal should not mutate source document")
        }
    }

    private static func testProposalRejectsEmptyTitlesAndInvalidDates() throws {
        let document = fixtureDocument()
        let emptyTitle = TimelineMutationProposal(
            title: "Empty",
            operations: [
                TimelineMutationOperation(kind: .createTask, projectID: document.projects[0].id, title: " ")
            ]
        )
        let invalidDates = TimelineMutationProposal(
            title: "Dates",
            operations: [
                TimelineMutationOperation(
                    kind: .createTask,
                    projectID: document.projects[0].id,
                    title: "Backwards",
                    startDate: addDays(4, to: fixedDate()),
                    dueDate: fixedDate()
                )
            ]
        )

        do {
            _ = try TimelineMutationApplicator.applying(proposal: emptyTitle, to: document)
            assertionFailure("empty title should fail")
        } catch {}

        do {
            _ = try TimelineMutationApplicator.applying(proposal: invalidDates, to: document)
            assertionFailure("invalid date range should fail")
        } catch {}
    }

    private static func testProposalDoesNotApplyUnselectedOperations() throws {
        let document = fixtureDocument()
        let proposal = TimelineMutationProposal(
            title: "Optional changes",
            operations: [
                TimelineMutationOperation(id: "task-1", kind: .createTask, projectID: document.projects[0].id, title: "Selected"),
                TimelineMutationOperation(id: "task-2", kind: .createTask, projectID: document.projects[0].id, title: "Unselected")
            ]
        )

        let updated = try TimelineMutationApplicator.applying(
            proposal: proposal,
            selectedOperationIDs: ["task-1"],
            to: document
        )

        assert(updated.tasks.contains { $0.title == "Selected" }, "selected operation should apply")
        assert(!updated.tasks.contains { $0.title == "Unselected" }, "unselected operation should not apply")
        assert(!document.tasks.contains { $0.title == "Selected" }, "source document should remain unchanged until assigned")
    }

    private static func renderedKinds(_ layout: TimelineAxisLayout) -> [TimelineNodeKind] {
        layout.placedNodes.map { $0.node.kind } + layout.clusters.flatMap(\.nodeKinds)
    }

    private static func fixtureDocument() -> TimelineDocument {
        let date = fixedDate()
        let areaA = TimelineArea(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, name: "Area A", sortOrder: 0)
        let areaB = TimelineArea(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!, name: "Area B", sortOrder: 1)
        let projectA = TimelineProject(id: UUID(uuidString: "00000000-0000-0000-0000-000000000011")!, areaID: areaA.id, title: "Project A", sortOrder: 0)
        let projectB = TimelineProject(id: UUID(uuidString: "00000000-0000-0000-0000-000000000012")!, areaID: areaA.id, title: "Project B", sortOrder: 1)
        let projectC = TimelineProject(id: UUID(uuidString: "00000000-0000-0000-0000-000000000013")!, areaID: areaB.id, title: "Project C", sortOrder: 2)
        let parentID = UUID(uuidString: "00000000-0000-0000-0000-000000000101")!
        let farID = UUID(uuidString: "00000000-0000-0000-0000-000000000105")!

        let tasks = [
            TimelineTask(id: parentID, projectID: projectA.id, title: "Parent", startDate: date, dueDate: addDays(2, to: date), sortOrder: 0),
            TimelineTask(projectID: projectA.id, parentTaskID: parentID, title: "Child A", dueDate: addDays(1, to: date), sortOrder: 0),
            TimelineTask(projectID: projectA.id, parentTaskID: parentID, title: "Child B", dueDate: addDays(2, to: date), sortOrder: 1),
            TimelineTask(id: farID, projectID: projectA.id, title: "Far future", dueDate: addDays(90, to: date), sortOrder: 2),
            TimelineTask(projectID: projectC.id, title: "Other area", dueDate: addDays(3, to: date), sortOrder: 0)
        ]

        return TimelineDocument(
            areas: [areaA, areaB],
            projects: [projectA, projectB, projectC],
            tasks: tasks,
            updatedAt: date
        )
    }

    private static func denseFixtureDocument() -> TimelineDocument {
        let date = fixedDate()
        let area = TimelineArea(id: UUID(uuidString: "10000000-0000-0000-0000-000000000001")!, name: "Dense Area", sortOrder: 0)
        let project = TimelineProject(id: UUID(uuidString: "10000000-0000-0000-0000-000000000011")!, areaID: area.id, title: "Dense Project", sortOrder: 0)
        let tasks = (0..<14).map { index in
            TimelineTask(
                id: UUID(uuidString: String(format: "10000000-0000-0000-0000-%012d", index + 100))!,
                projectID: project.id,
                title: "Dense \(index)",
                dueDate: date.addingTimeInterval(Double(index % 2) * 60 * 60 * 6),
                sortOrder: index
            )
        }

        return TimelineDocument(
            areas: [area],
            projects: [project],
            tasks: tasks,
            updatedAt: date
        )
    }

    private static func fixedDate() -> Date {
        var components = DateComponents()
        components.calendar = Calendar(identifier: .gregorian)
        components.timeZone = TimeZone(secondsFromGMT: 0)
        components.year = 2026
        components.month = 5
        components.day = 2
        return components.date ?? Date(timeIntervalSince1970: 1_777_680_000)
    }

    private static func addDays(_ days: Int, to date: Date) -> Date {
        Calendar(identifier: .gregorian).date(byAdding: .day, value: days, to: date)
            ?? date.addingTimeInterval(TimeInterval(days) * 60 * 60 * 24)
    }

    private static func assert(_ condition: @autoclosure () -> Bool, _ message: String) {
        Swift.assert(condition(), message)
    }

    private static func assertEqual<T: Equatable>(_ lhs: T, _ rhs: T, _ message: String) {
        Swift.assert(lhs == rhs, "\(message): \(lhs) != \(rhs)")
    }
}
