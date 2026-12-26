import AppKit
import SwiftUI
import TimelineCore

struct ContentView: View {
    @StateObject private var model: TimelineViewModel
    @StateObject private var assistant: TimelineAssistantViewModel
    @State private var isSidebarVisible = true
    @AppStorage("TimelineAssistantPanelVisible") private var isAssistantVisible = false

    @MainActor
    init() {
        let model = TimelineViewModel()
        _model = StateObject(wrappedValue: model)
        _assistant = StateObject(wrappedValue: TimelineAssistantViewModel(timelineModel: model))
    }

    @MainActor
    init(model: TimelineViewModel) {
        _model = StateObject(wrappedValue: model)
        _assistant = StateObject(wrappedValue: TimelineAssistantViewModel(timelineModel: model))
    }

    var body: some View {
        HStack(spacing: 0) {
            if isSidebarVisible {
                TimelineSidebar(model: model, onHide: { isSidebarVisible = false })
                    .frame(width: 260)
                    .transition(.move(edge: .leading).combined(with: .opacity))

                Rectangle()
                    .fill(TimelineTheme.hairline.opacity(0.32))
                    .frame(width: 1)
                    .transition(.opacity)
            }

            TimelineMainView(
                model: model,
                isSidebarVisible: $isSidebarVisible,
                isAssistantVisible: $isAssistantVisible
            )

            if isAssistantVisible {
                Rectangle()
                    .fill(TimelineTheme.hairline.opacity(0.32))
                    .frame(width: 1)
                    .transition(.opacity)

                TimelineAssistantPanel(
                    assistant: assistant,
                    onClose: { isAssistantVisible = false }
                )
                    .frame(width: 340)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.22), value: isSidebarVisible)
        .animation(.snappy(duration: 0.22), value: isAssistantVisible)
        .frame(minWidth: 980, minHeight: 720)
        .background(TimelineTheme.window)
        .preferredColorScheme(.light)
        .sheet(item: $model.activeSheet) { sheet in
            sheetView(sheet)
        }
    }

    @ViewBuilder
    private func sheetView(_ sheet: TimelineSheet) -> some View {
        switch sheet {
        case .newArea:
            AreaFormSheet(model: model)
                .frame(width: 430)
                .padding(22)
        case .newProject:
            ProjectFormSheet(model: model)
                .frame(width: 500)
                .padding(22)
        case .newTask(let parentID):
            TaskFormSheet(model: model, task: nil, parentTaskID: parentID)
                .frame(width: 560)
                .padding(22)
        case .editTask(let taskID):
            if let existing = model.task(taskID) {
                TaskFormSheet(model: model, task: existing, parentTaskID: existing.parentTaskID)
                    .frame(width: 560)
                    .padding(22)
            } else {
                Color.clear
                    .frame(width: 1, height: 1)
                    .onAppear { model.activeSheet = nil }
            }
        }
    }
}

private struct TimelineSidebar: View {
    @ObservedObject var model: TimelineViewModel
    let onHide: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 8) {
                    Button(action: onHide) {
                        Image(systemName: "sidebar.left")
                            .font(.system(size: 13, weight: .regular))
                            .foregroundStyle(TimelineTheme.textTertiary)
                            .frame(width: 20, height: 22)
                    }
                    .buttonStyle(.plain)
                    .help("Hide navigation")

                    VStack(alignment: .leading, spacing: 1) {
                        Text("Timeline")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(TimelineTheme.textPrimary)
                        Text("Life axis")
                            .font(.system(size: 10, weight: .regular))
                            .foregroundStyle(TimelineTheme.textTertiary)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.top, 17)

                VStack(alignment: .leading, spacing: 4) {
                    SidebarButton(
                        title: "All Timeline",
                        icon: "axis",
                        count: count(for: .all),
                        isSelected: model.selectedScope == .all,
                        tint: TimelineTheme.accent
                    ) {
                        model.selectedScope = .all
                    }
                }

                ScrollView {
                    let noDateNodes = model.noDateNodes
                    VStack(alignment: .leading, spacing: 15) {
                        SidebarSectionTitle("Areas")

                        ForEach(model.sortedAreas) { area in
                            VStack(alignment: .leading, spacing: 4) {
                                SidebarButton(
                                    title: area.name,
                                    icon: "area",
                                    count: model.projects(for: area.id).count,
                                    isSelected: model.selectedScope == .area(area.id),
                                    tint: Color(hex: area.colorHex)
                                ) {
                                    model.selectedScope = .area(area.id)
                                }

                                ForEach(model.projects(for: area.id)) { project in
                                    Button {
                                        model.selectedScope = .project(project.id)
                                    } label: {
                                        HStack(spacing: 8) {
                                            ProjectProgressMark(
                                                color: Color(hex: project.colorHex),
                                                progress: model.projectCompletionRatio(project.id),
                                                size: 14
                                            )
                                            Text(project.title)
                                                .lineLimit(1)
                                            Spacer()
                                            Text("\(model.datedOpenTasks(for: project.id).count)")
                                                .font(.system(size: 11, weight: .medium).monospacedDigit())
                                                .foregroundStyle(TimelineTheme.textTertiary)
                                        }
                                        .padding(.leading, 22)
                                    }
                                    .buttonStyle(SidebarRowStyle(isSelected: model.selectedScope == .project(project.id)))
                                }
                            }
                        }

                        if !noDateNodes.isEmpty {
                            SidebarSectionTitle("NoDate", preservesCase: true)
                                .padding(.top, 4)

                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(noDateNodes) { node in
                                    NoDateSidebarRow(
                                        model: model,
                                        node: node,
                                        isSelected: model.isSelectedNoDateNode(node)
                                    )
                                }
                            }
                        }
                    }
                    .padding(.bottom, 20)
                }
                .scrollIndicators(.hidden)
            }
            .padding(.horizontal, 16)

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                Button {
                    model.activeSheet = .newArea
                } label: {
                    Text("Area")
                }
                .buttonStyle(SidebarActionButtonStyle())

                Button {
                    model.activeSheet = .newProject
                } label: {
                    Text("Project")
                }
                .buttonStyle(SidebarActionButtonStyle())
                .disabled(model.sortedAreas.isEmpty)

                Button {
                    model.activeSheet = .newTask(parentID: nil)
                } label: {
                    Text("Task")
                }
                .buttonStyle(SidebarActionButtonStyle(isProminent: true))
                .disabled(model.sortedProjects.isEmpty)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                Rectangle()
                    .fill(TimelineTheme.sidebar.opacity(0.86))
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(TimelineTheme.hairline.opacity(0.24))
                            .frame(height: 1)
                    }
            }
        }
        .background {
            LinearGradient(
                colors: [TimelineTheme.sidebar, TimelineTheme.sidebar.opacity(0.82)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private func count(for scope: AppScope) -> Int {
        model.tasks(for: scope).count
    }
}

private struct SidebarButton: View {
    let title: String
    let icon: String
    let count: Int
    let isSelected: Bool
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                SidebarGlyph(icon: icon, tint: tint)
                    .frame(width: 18, height: 18)
                Text(title)
                    .lineLimit(1)
                Spacer()
                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(TimelineTheme.textTertiary)
                }
            }
        }
        .buttonStyle(SidebarRowStyle(isSelected: isSelected))
    }
}

private struct SidebarGlyph: View {
    let icon: String
    let tint: Color

    var body: some View {
        if icon == "axis" {
            TimelineAxisGlyph(color: tint, size: 15)
        } else {
            AreaOutlineMark(color: tint, size: 14)
        }
    }
}

private struct NoDateSidebarRow: View {
    @ObservedObject var model: TimelineViewModel
    let node: TimelineNode
    let isSelected: Bool

    var body: some View {
        Button {
            model.openNoDateNode(node)
        } label: {
            HStack(spacing: 8) {
                noDateGlyph
                    .frame(width: 18, height: 18)

                VStack(alignment: .leading, spacing: 1) {
                    Text(node.title)
                        .lineLimit(1)
                    Text(node.kindLabel)
                        .font(.system(size: 10, weight: .regular))
                        .foregroundStyle(TimelineTheme.textTertiary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                if node.weight > 1 {
                    Text("\(node.weight)")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(TimelineTheme.textTertiary)
                }
            }
            .padding(.leading, node.kind == .area ? 0 : 22)
        }
        .buttonStyle(SidebarRowStyle(isSelected: isSelected))
    }

    @ViewBuilder
    private var noDateGlyph: some View {
        let color = Color(hex: node.colorHex)
        switch node.kind {
        case .area:
            AreaOutlineMark(color: color, size: 13)
        case .project:
            ProjectProgressMark(
                color: color,
                progress: model.projectCompletionRatio(node.sourceID),
                size: 13
            )
        case .task:
            Image(systemName: node.isCompleted ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 11, weight: .regular))
                .foregroundStyle(node.isCompleted ? TimelineTheme.green : color.opacity(0.68))
        case .subtask:
            Image(systemName: "circle.fill")
                .font(.system(size: 5, weight: .bold))
                .foregroundStyle(color.opacity(0.45))
        }
    }
}

private extension TimelineNode {
    var kindLabel: String {
        switch kind {
        case .area:
            return "Area"
        case .project:
            return "Project"
        case .task:
            return subtitle.isEmpty ? "Task" : subtitle
        case .subtask:
            return "Subtask"
        }
    }
}

private struct TimelineAxisGlyph: View {
    let color: Color
    let size: CGFloat

    var body: some View {
        ZStack {
            Rectangle()
                .fill(color.opacity(0.70))
                .frame(width: size, height: 1.5)
            ForEach([0.0, 0.5, 1.0], id: \.self) { position in
                Circle()
                    .fill(position == 0.5 ? color.opacity(0.86) : color.opacity(0.42))
                    .frame(width: position == 0.5 ? 4.2 : 3.2, height: position == 0.5 ? 4.2 : 3.2)
                    .offset(x: CGFloat(position - 0.5) * size)
            }
        }
        .frame(width: size + 2, height: size)
    }
}

private struct AreaOutlineMark: View {
    let color: Color
    let size: CGFloat

    var body: some View {
        HexagonShape()
            .stroke(color.opacity(0.62), style: StrokeStyle(lineWidth: max(1.15, size * 0.085), lineJoin: .round))
            .background {
                HexagonShape()
                    .fill(color.opacity(0.035))
            }
            .frame(width: size, height: size)
    }
}

private struct ProjectProgressMark: View {
    let color: Color
    let progress: Double
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.22), lineWidth: max(1.7, size * 0.13))

            Circle()
                .trim(from: 0, to: CGFloat(min(1, max(0, progress))))
                .stroke(
                    color.opacity(progress >= 0.999 ? 0.86 : 0.72),
                    style: StrokeStyle(lineWidth: max(1.7, size * 0.13), lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .opacity(progress > 0 ? 1 : 0)
        }
        .frame(width: size, height: size)
        .animation(.smooth(duration: 0.22), value: progress)
    }
}

private struct HexagonShape: Shape {
    func path(in rect: CGRect) -> Path {
        let height = rect.height
        let points = [
            CGPoint(x: rect.midX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY + height * 0.25),
            CGPoint(x: rect.maxX, y: rect.minY + height * 0.75),
            CGPoint(x: rect.midX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.minY + height * 0.75),
            CGPoint(x: rect.minX, y: rect.minY + height * 0.25)
        ]

        var path = Path()
        path.move(to: points[0])
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}

private struct PieSlice: Shape {
    let progress: Double

    func path(in rect: CGRect) -> Path {
        let normalized = min(1, max(0, progress))
        guard normalized > 0 else { return Path() }

        if normalized >= 0.999 {
            return Path(ellipseIn: rect)
        }

        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let start = Angle.degrees(-90)
        let end = Angle.degrees(-90 + normalized * 360)

        var path = Path()
        path.move(to: center)
        path.addArc(center: center, radius: radius, startAngle: start, endAngle: end, clockwise: false)
        path.closeSubpath()
        return path
    }
}

private struct SidebarSectionTitle: View {
    let title: String
    let preservesCase: Bool

    init(_ title: String, preservesCase: Bool = false) {
        self.title = title
        self.preservesCase = preservesCase
    }

    var body: some View {
        Text(preservesCase ? title : title.uppercased())
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(TimelineTheme.muted)
            .padding(.horizontal, 10)
    }
}

private struct TimelineMainView: View {
    @ObservedObject var model: TimelineViewModel
    @Binding var isSidebarVisible: Bool
    @Binding var isAssistantVisible: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            TimelineHeader(
                model: model,
                isSidebarVisible: $isSidebarVisible,
                isAssistantVisible: $isAssistantVisible
            )

            if let message = model.storeMessage {
                HStack(spacing: 9) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(TimelineTheme.amber)
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(TimelineTheme.textPrimary)
                    Spacer()
                }
                .padding(11)
                .background(TimelineTheme.amber.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }

            TimelineCanvas(model: model)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 24)
        .padding(.top, 18)
        .padding(.bottom, 18)
        .background {
            LinearGradient(
                colors: [
                    TimelineTheme.canvas,
                    TimelineTheme.window
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

private struct TimelineHeader: View {
    @ObservedObject var model: TimelineViewModel
    @Binding var isSidebarVisible: Bool
    @Binding var isAssistantVisible: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                if !isSidebarVisible {
                    Button {
                        isSidebarVisible = true
                    } label: {
                        Image(systemName: "sidebar.left")
                    }
                    .buttonStyle(TimelineToolbarButtonStyle())
                    .help("Show navigation")
                    .padding(4)
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.32), lineWidth: 1)
                    }
                    .shadow(color: Color.black.opacity(0.040), radius: 9, x: 0, y: 4)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(scopeKindLabel)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(TimelineTheme.textTertiary)
                        .tracking(0.8)
                        .textCase(.uppercase)

                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(model.scopeTitle)
                            .font(.system(size: 29, weight: .semibold))
                            .foregroundStyle(TimelineTheme.textPrimary)
                            .lineLimit(1)

                        Text("\(model.displayTasks.count)")
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(TimelineTheme.textTertiary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(TimelineTheme.surfaceMuted.opacity(0.58))
                            .clipShape(Capsule())
                    }
                }

                Spacer(minLength: 18)

                HStack(spacing: 4) {
                    Button {
                        isAssistantVisible.toggle()
                    } label: {
                        Image(systemName: "sparkles")
                    }
                    .buttonStyle(TimelinePaneToggleStyle(isActive: isAssistantVisible, tint: TimelineTheme.accent))
                    .help(isAssistantVisible ? "Hide Codex panel" : "Show Codex panel")
                }
                .padding(4)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.32), lineWidth: 1)
                }
                .shadow(color: Color.black.opacity(0.035), radius: 10, x: 0, y: 4)
            }

            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ScopeChip(title: "All", isSelected: model.selectedScope == .all, tint: TimelineTheme.accent) {
                        model.selectedScope = .all
                    }

                    ForEach(model.sortedAreas) { area in
                        ScopeChip(title: area.name, isSelected: model.selectedScope == .area(area.id), tint: Color(hex: area.colorHex)) {
                            model.selectedScope = .area(area.id)
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private var scopeKindLabel: String {
        switch model.selectedScope {
        case .all:
            return "Life axis"
        case .area:
            return "Area"
        case .project:
            return "Project"
        }
    }
}

private struct ScopeChip: View {
    let title: String
    let isSelected: Bool
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? TimelineTheme.textPrimary : TimelineTheme.textSecondary)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background {
                    Capsule()
                        .fill(isSelected ? tint.opacity(0.11) : Color.white.opacity(0.36))
                        .overlay {
                            Capsule()
                                .strokeBorder(isSelected ? tint.opacity(0.24) : TimelineTheme.hairline.opacity(0.24), lineWidth: 1)
                        }
                }
        }
        .buttonStyle(.plain)
        .shadow(color: Color.black.opacity(isSelected ? 0.025 : 0.0), radius: 4, x: 0, y: 1)
    }
}

private struct TimelineCanvas: View {
    @ObservedObject var model: TimelineViewModel

    var body: some View {
        let projection = model.projection

        VStack(alignment: .leading, spacing: 12) {
            if projection.nodes.isEmpty && projection.undatedNodes.isEmpty {
                EmptyTimelineState()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                InfiniteAxisTimelineView(model: model, projection: projection)
            }
        }
    }
}

private struct InfiniteAxisTimelineView: View {
    @ObservedObject var model: TimelineViewModel
    let projection: TimelineProjection
    @State private var dragStartCamera: TimelineCamera?
    @GestureState private var isDraggingCanvas = false

    var body: some View {
        GeometryReader { proxy in
            let viewport = TimelineViewport(width: Double(proxy.size.width), height: Double(proxy.size.height))
            let layout = model.layout(for: projection, viewport: viewport)
            let axisY = proxy.size.height * TimelineLayoutEngine.axisYRatio

            ZStack(alignment: .topLeading) {
                InfiniteAxisPaper(depth: model.camera.depth)

                TimelineInteractionSurface(
                    onPan: { delta in
                        model.panTimeline(xDelta: delta, in: viewport)
                    },
                    onZoom: { factor, anchorX in
                        model.zoomTimeline(factor: factor, anchorX: anchorX, in: viewport)
                    }
                )

                TimelineTickLayer(
                    ticks: layout.ticks,
                    viewportSize: proxy.size,
                    axisY: axisY,
                    visibleInterval: layout.visibleInterval,
                    detailLevel: layout.detailLevel,
                    pixelsPerDay: model.camera.pixelsPerDay
                )

                TimelineSpanLayer(
                    nodes: projection.nodes,
                    camera: model.camera,
                    viewport: viewport,
                    axisY: Double(axisY),
                    visibleInterval: layout.visibleInterval,
                    displayLevel: model.displayLevel
                )

                Rectangle()
                    .fill(TimelineTheme.axis.opacity(0.72))
                    .frame(width: proxy.size.width + 2, height: 1.15)
                    .offset(x: -1)
                    .offset(y: axisY)

                TimelineTodayMarker(
                    x: CGFloat(model.camera.x(for: Date(), in: viewport)),
                    axisY: axisY,
                    height: proxy.size.height,
                    viewportWidth: proxy.size.width
                )

                ForEach(layout.placedNodes) { placed in
                    TimelineGuideLine(placed: placed, axisY: Double(axisY))
                }

                ForEach(layout.clusters) { cluster in
                    TimelineGuideLine(cluster: cluster, axisY: Double(axisY))
                }

                ForEach(layout.placedNodes) { placed in
                    ProjectionNodeCard(model: model, node: placed.node, compact: placed.isCompact)
                        .frame(width: CGFloat(placed.width), height: CGFloat(placed.height))
                        .scaleEffect(CGFloat(placed.scale), anchor: .center)
                        .position(x: CGFloat(placed.x), y: CGFloat(placed.y))
                        .opacity(placed.node.isCompleted ? 0.56 : 1)
                }

                ForEach(layout.clusters) { cluster in
                    TimelineClusterPill(cluster: cluster) {
                        model.zoomIntoCluster(cluster, viewport: viewport)
                    }
                    .scaleEffect(CGFloat(cluster.scale), anchor: .center)
                    .position(x: CGFloat(cluster.x), y: CGFloat(cluster.y))
                }

                TimelineCanvasControls(
                    detailLevel: layout.detailLevel,
                    pixelsPerDay: model.camera.pixelsPerDay,
                    onZoomOut: { model.zoomOut(in: viewport) },
                    onZoomIn: { model.zoomIn(in: viewport) },
                    onToday: { model.centerToday() },
                    onFit: { model.fitActiveTasks(in: viewport) }
                )
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .trailing)

                TimelineLevelSwitcher(
                    selectedLevel: model.displayLevel,
                    onSelect: { model.displayLevel = $0 }
                )
                .padding(.leading, 14)
                .padding(.top, 14)
                .frame(maxHeight: .infinity, alignment: .topLeading)
            }
            .clipped()
            .contentShape(Rectangle())
            .onAppear {
                model.updateAssistantViewport(viewport)
            }
            .onChange(of: proxy.size) { newSize in
                model.updateAssistantViewport(TimelineViewport(width: Double(newSize.width), height: Double(newSize.height)))
            }
            .onChange(of: isDraggingCanvas) { active in
                if !active {
                    dragStartCamera = nil
                }
            }
            .gesture(
                DragGesture(minimumDistance: 3)
                    .updating($isDraggingCanvas) { _, state, _ in
                        state = true
                    }
                    .onChanged { value in
                        let origin = dragStartCamera ?? model.camera
                        if dragStartCamera == nil {
                            dragStartCamera = origin
                        }
                        model.camera = origin.pannedBy(xDelta: Double(value.translation.width), in: viewport)
                    }
                    .onEnded { _ in
                        dragStartCamera = nil
                    }
            )
        }
        .frame(minHeight: 500)
    }
}

private struct InfiniteAxisPaper: View {
    let depth: Double

    var body: some View {
        ZStack {
            TimelineTheme.canvas

            LinearGradient(
                colors: [
                    Color.white.opacity(0.38),
                    TimelineTheme.canvas.opacity(0.96),
                    TimelineTheme.window.opacity(0.78)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            Canvas { context, size in
                let dotColor = TimelineTheme.hairline.opacity(0.045 + depth * 0.10)
                let step = CGFloat(48 - depth * 20)
                let dotSize = CGFloat(0.55 + depth * 0.55)
                var x: CGFloat = 0
                while x <= size.width {
                    var y: CGFloat = 0
                    while y <= size.height {
                        context.fill(
                            Path(ellipseIn: CGRect(x: x, y: y, width: dotSize, height: dotSize)),
                            with: .color(dotColor)
                        )
                        y += step
                    }
                    x += step
                }
            }
        }
    }
}

private struct TimelineTickLayer: View {
    let ticks: [TimelineTick]
    let viewportSize: CGSize
    let axisY: CGFloat
    let visibleInterval: DateInterval
    let detailLevel: TimelineDetailLevel
    let pixelsPerDay: Double

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(ticks) { tick in
                let isVisible = tick.x > -80 && tick.x < Double(viewportSize.width + 80)
                if isVisible {
                    Rectangle()
                        .fill(TimelineTheme.hairline.opacity(tick.isMajor ? 0.18 : 0.09))
                        .frame(width: tick.isMajor ? 0.8 : 0.6, height: viewportSize.height)
                        .offset(x: CGFloat(tick.x))

                    Rectangle()
                        .fill(TimelineTheme.axis.opacity(tick.isMajor ? 0.52 : 0.32))
                        .frame(width: 0.8, height: tick.isMajor ? 17 : 10)
                        .offset(x: CGFloat(tick.x), y: axisY - (tick.isMajor ? 9 : 6))

                    Text(tick.label)
                        .font(.system(size: tick.isMajor ? 11 : 10, weight: tick.isMajor ? .semibold : .regular, design: .default).monospacedDigit())
                        .foregroundStyle(tick.isMajor ? TimelineTheme.textSecondary : TimelineTheme.textTertiary)
                        .offset(x: CGFloat(tick.x) + 8, y: axisY + 12)
                }
            }

            HStack(spacing: 8) {
                Text(rangeLabel)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(TimelineTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())

                Text(detailLevel.rawValue)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(TimelineTheme.textTertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
    }

    private var rangeLabel: String {
        "\(visibleInterval.start.shortTimelineText) - \(visibleInterval.end.shortTimelineText) · \(scaleLabel)"
    }

    private var scaleLabel: String {
        if pixelsPerDay < 1 {
            return "years"
        }
        if pixelsPerDay < 5 {
            return "months"
        }
        if pixelsPerDay < 18 {
            return "weeks"
        }
        return "days"
    }
}

private struct TimelineSpanLayer: View {
    let nodes: [TimelineNode]
    let camera: TimelineCamera
    let viewport: TimelineViewport
    let axisY: Double
    let visibleInterval: DateInterval
    let displayLevel: TimelineDisplayLevel

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(spanNodes.enumerated()), id: \.element.id) { index, node in
                if let interval = node.interval {
                    let startX = camera.x(for: interval.start, in: viewport)
                    let endX = camera.x(for: interval.end, in: viewport)
                    let rawStart = min(startX, endX)
                    let rawEnd = max(startX, endX)
                    let clampedStart = max(-160.0, rawStart)
                    let clampedEnd = min(viewport.width + 160.0, rawEnd)
                    if clampedEnd > -160.0 && clampedStart < viewport.width + 160.0 {
                        let width = max(18.0, clampedEnd - clampedStart)
                        let y = spanY(for: node, index: index)
                        let showLabel = shouldShowLabel(for: node, width: width)

                        TimelineSpanCapsule(node: node, showLabel: showLabel)
                            .frame(width: CGFloat(width), height: node.kind == .area ? 26 : 18)
                            .offset(x: CGFloat(clampedStart), y: CGFloat(y))
                    }
                }
            }
        }
    }

    private var spanNodes: [TimelineNode] {
        nodes
            .filter { ($0.kind == .area || $0.kind == .project) && $0.interval != nil }
            .filter(shouldIncludeSpan)
            .filter { node in
                guard let interval = node.interval else { return false }
                return interval.end >= visibleInterval.start && interval.start <= visibleInterval.end
            }
    }

    private func shouldIncludeSpan(_ node: TimelineNode) -> Bool {
        switch displayLevel {
        case .areas:
            return false
        case .projects:
            return node.kind == .area
        case .tasks, .subtasks:
            return node.kind == .area || node.kind == .project
        }
    }

    private func spanY(for node: TimelineNode, index: Int) -> Double {
        let lane = Double(index % 3)
        if node.kind == .area {
            return axisY - 32 - lane * 16
        }
        return axisY + 32 + lane * 14
    }

    private func shouldShowLabel(for node: TimelineNode, width: Double) -> Bool {
        if camera.pixelsPerDay < 0.85 {
            return false
        }
        if node.kind == .project && camera.pixelsPerDay < 2.0 {
            return false
        }
        return width > (node.kind == .area ? 92 : 124)
    }
}

private struct TimelineSpanCapsule: View {
    let node: TimelineNode
    let showLabel: Bool

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Color(hex: node.colorHex).opacity(node.kind == .area ? 0.42 : 0.28))
                .frame(width: node.kind == .area ? 5 : 4, height: node.kind == .area ? 5 : 4)

            if showLabel {
                Text(node.title)
                    .font(.system(size: node.kind == .area ? 10 : 9.5, weight: node.kind == .area ? .semibold : .medium))
                    .foregroundStyle(Color(hex: node.colorHex).opacity(0.74))
                    .lineLimit(1)
                    .truncationMode(.tail)

                if node.weight > 1 {
                    Text("\(node.weight)")
                        .font(.system(size: 9, weight: .bold).monospacedDigit())
                        .foregroundStyle(Color(hex: node.colorHex).opacity(0.58))
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .background {
            Capsule()
                .fill(Color(hex: node.colorHex).opacity(node.kind == .area ? 0.060 : 0.040))
                .overlay {
                    Capsule()
                        .strokeBorder(Color(hex: node.colorHex).opacity(node.kind == .area ? 0.105 : 0.070), lineWidth: 0.8)
                }
        }
    }
}

private struct TimelineTodayMarker: View {
    let x: CGFloat
    let axisY: CGFloat
    let height: CGFloat
    let viewportWidth: CGFloat

    var body: some View {
        if x > -40 && x < viewportWidth + 40 {
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(TimelineTheme.red.opacity(0.58))
                    .frame(width: 1.5, height: height)
                    .offset(x: x)

                Circle()
                    .fill(TimelineTheme.red)
                    .frame(width: 7, height: 7)
                    .position(x: x + 0.75, y: axisY + 0.5)

                Text("TODAY")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(TimelineTheme.red)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(TimelineTheme.canvas.opacity(0.92))
                    .overlay {
                        Capsule()
                            .fill(TimelineTheme.red.opacity(0.10))
                    }
                    .clipShape(Capsule())
                    .position(x: x + 0.75, y: max(62, axisY - 58))
            }
        }
    }
}

private struct TimelineGuideLine: View {
    let x: Double
    let y: Double
    let axisY: Double
    let colorHex: String

    init(placed: TimelinePlacedNode, axisY: Double) {
        self.x = placed.x
        self.y = placed.y
        self.axisY = axisY
        self.colorHex = placed.node.colorHex
    }

    init(cluster: TimelineCluster, axisY: Double) {
        self.x = cluster.x
        self.y = cluster.y
        self.axisY = axisY
        self.colorHex = cluster.colorHex
    }

    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: CGFloat(x), y: CGFloat(axisY)))
            path.addLine(to: CGPoint(x: CGFloat(x), y: CGFloat(y)))
        }
        .stroke(Color(hex: colorHex).opacity(0.20), style: StrokeStyle(lineWidth: 1, dash: [3, 5]))

        Circle()
            .fill(Color(hex: colorHex))
            .frame(width: 6, height: 6)
            .position(x: CGFloat(x), y: CGFloat(axisY))
    }
}

private struct TimelineClusterPill: View {
    let cluster: TimelineCluster
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text("\(cluster.nodeCount)")
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(Color.white)
                    .frame(width: 24, height: 24)
                    .background(Color(hex: cluster.colorHex))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 1) {
                    Text(cluster.title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(TimelineTheme.text)
                        .lineLimit(1)
                    Text(cluster.interval.start.shortTimelineText)
                        .font(.system(size: 9, weight: .medium).monospacedDigit())
                        .foregroundStyle(TimelineTheme.faint)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .frame(width: 128, alignment: .leading)
            .background {
                Capsule()
                    .fill(Color.white.opacity(0.94))
                    .overlay {
                        Capsule()
                            .strokeBorder(Color(hex: cluster.colorHex).opacity(0.20), lineWidth: 1)
                    }
            }
            .shadow(color: Color.black.opacity(0.055), radius: 9, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }
}

private struct TimelineCanvasControls: View {
    let detailLevel: TimelineDetailLevel
    let pixelsPerDay: Double
    let onZoomOut: () -> Void
    let onZoomIn: () -> Void
    let onToday: () -> Void
    let onFit: () -> Void

    var body: some View {
        HStack(spacing: 5) {
            Text(scaleLabel)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(TimelineTheme.textSecondary)
                .padding(.trailing, 4)

            TimelineIconButton(systemName: "minus.magnifyingglass", helpText: "Zoom out", action: onZoomOut)
            TimelineIconButton(systemName: "plus.magnifyingglass", helpText: "Zoom in", action: onZoomIn)
            TimelineIconButton(systemName: "scope", helpText: "Jump to today", action: onToday)
            TimelineIconButton(systemName: "arrow.up.left.and.down.right.magnifyingglass", helpText: "Fit active tasks", action: onFit)
        }
        .padding(4)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.34), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.040), radius: 10, x: 0, y: 4)
    }

    private var scaleLabel: String {
        if pixelsPerDay < 0.8 {
            return "Multi-year"
        }
        if pixelsPerDay < 6 {
            return "Year view"
        }
        if pixelsPerDay < 24 {
            return "Month view"
        }
        return pixelsPerDay > 70 ? "Day view" : "Week view"
    }
}

private struct TimelineLevelSwitcher: View {
    let selectedLevel: TimelineDisplayLevel
    let onSelect: (TimelineDisplayLevel) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(TimelineDisplayLevel.allCases) { level in
                Button {
                    onSelect(level)
                } label: {
                    Text(level.displayName)
                        .font(.system(size: 11, weight: selectedLevel == level ? .semibold : .regular))
                    .foregroundStyle(selectedLevel == level ? TimelineTheme.textPrimary : TimelineTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(selectedLevel == level ? Color.white.opacity(0.58) : Color.clear)
                            .overlay {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(selectedLevel == level ? TimelineTheme.hairline.opacity(0.16) : Color.clear, lineWidth: 1)
                            }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.34), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.040), radius: 10, x: 0, y: 4)
    }
}

private extension TimelineDisplayLevel {
    var displayName: String {
        switch self {
        case .areas:
            return "Areas"
        case .projects:
            return "Projects"
        case .tasks:
            return "Tasks"
        case .subtasks:
            return "Subtasks"
        }
    }

    var symbolName: String {
        switch self {
        case .areas:
            return "rectangle.3.group"
        case .projects:
            return "square.on.square"
        case .tasks:
            return "checklist"
        case .subtasks:
            return "list.bullet.indent"
        }
    }
}

private struct TimelineIconButton: View {
    let systemName: String
    let helpText: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(TimelineTheme.textPrimary.opacity(0.80))
                .frame(width: 27, height: 27)
                .background(Color.white.opacity(0.46))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(TimelineTheme.hairline.opacity(0.14), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .help(helpText)
    }
}

private struct TimelineInteractionSurface: NSViewRepresentable {
    var onPan: (Double) -> Void
    var onZoom: (Double, Double) -> Void

    func makeNSView(context: Context) -> TimelineEventView {
        let view = TimelineEventView()
        view.onPan = onPan
        view.onZoom = onZoom
        return view
    }

    func updateNSView(_ nsView: TimelineEventView, context: Context) {
        nsView.onPan = onPan
        nsView.onZoom = onZoom
    }
}

final class TimelineEventView: NSView {
    var onPan: ((Double) -> Void)?
    var onZoom: ((Double, Double) -> Void)?
    private var eventMonitor: Any?

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            removeEventMonitor()
        } else {
            installEventMonitor()
        }
    }

    override func scrollWheel(with event: NSEvent) {
        if eventMonitor == nil {
            handleScroll(event)
        }
    }

    override func magnify(with event: NSEvent) {
        if eventMonitor == nil {
            handleMagnify(event)
        }
    }

    deinit {
        removeEventMonitor()
    }

    private func installEventMonitor() {
        guard eventMonitor == nil else { return }
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .magnify]) { [weak self] event in
            guard let self,
                  let window = self.window,
                  window === event.window,
                  window.attachedSheet == nil else {
                return event
            }

            let location = self.convert(event.locationInWindow, from: nil)
            guard self.bounds.contains(location) else {
                return event
            }

            switch event.type {
            case .scrollWheel:
                self.handleScroll(event)
                return nil
            case .magnify:
                self.handleMagnify(event)
                return nil
            default:
                return event
            }
        }
    }

    private func removeEventMonitor() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
    }

    private func handleScroll(_ event: NSEvent) {
        let dominant = abs(event.scrollingDeltaX) >= abs(event.scrollingDeltaY)
            ? event.scrollingDeltaX
            : event.scrollingDeltaY
        guard dominant != 0 else { return }
        let scaled = event.hasPreciseScrollingDeltas ? dominant : dominant * 24.0
        onPan?(scaled)
    }

    private func handleMagnify(_ event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        let factor = min(max(exp(event.magnification * 2.2), 0.55), 1.82)
        onZoom?(factor, Double(location.x))
    }
}

private struct ProjectionNodeCard: View {
    @ObservedObject var model: TimelineViewModel
    let node: TimelineNode
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 3 : 7) {
            HStack(spacing: 7) {
                nodeIcon

                Text(node.title)
                    .font(.system(size: titleSize, weight: titleWeight))
                    .foregroundStyle(node.isCompleted ? TimelineTheme.muted : TimelineTheme.text)
                    .strikethrough(node.isCompleted)
                    .lineLimit(compact ? 1 : 2)
                    .truncationMode(.tail)

                Spacer(minLength: 4)

                if node.weight > 1 && !compact {
                    Text("\(node.weight)")
                        .font(.caption2.monospacedDigit().weight(.bold))
                        .foregroundStyle(Color(hex: node.colorHex))
                }
            }

            if !compact {
                Text(node.subtitle)
                    .font(.system(size: 10, weight: .regular))
                    .foregroundStyle(TimelineTheme.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            if compact {
                HStack(spacing: 5) {
                    if let interval = node.interval {
                        Text(interval.start.shortTimelineText)
                            .font(.system(size: 9, weight: .medium).monospacedDigit())
                            .foregroundStyle(TimelineTheme.faint)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)

                    if node.weight > 1 {
                        Text("\(node.weight)")
                            .font(.system(size: 9, weight: .bold).monospacedDigit())
                            .foregroundStyle(Color(hex: node.colorHex).opacity(0.82))
                    }
                }
            } else {
                HStack(spacing: 6) {
                    KindPill(kind: node.kind, color: Color(hex: node.colorHex))

                    if let interval = node.interval {
                        Text(interval.start.shortTimelineText)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(TimelineTheme.faint)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)

                    if node.kind == .task || node.kind == .subtask, let taskID = node.taskID {
                        Button {
                            model.toggleCompletion(taskID)
                        } label: {
                            Image(systemName: node.isCompleted ? "checkmark.circle.fill" : "circle")
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(node.isCompleted ? TimelineTheme.green : TimelineTheme.faint)

                        Button {
                            model.activeSheet = .editTask(taskID)
                        } label: {
                            Image(systemName: "pencil")
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(TimelineTheme.faint)
                    }
                }
            }
        }
        .padding(compact ? 7 : 10)
        .background {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(cardFill)
                .overlay {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(cardStroke, lineWidth: node.kind == .area ? 0.9 : 0.8)
                }
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(Color(hex: node.colorHex).opacity(railOpacity))
                        .frame(width: railWidth)
                }
        }
        .shadow(color: Color.black.opacity(node.kind == .area ? 0.040 : 0.028), radius: node.kind == .area ? 9 : 6, x: 0, y: 3)
        .clipped()
        .onTapGesture {
            model.openNode(node)
        }
    }

    private var titleSize: CGFloat {
        switch node.kind {
        case .area:
            return compact ? 11.5 : 13
        case .project:
            return compact ? 11 : 12.5
        case .task:
            return compact ? 11 : 12
        case .subtask:
            return 10.5
        }
    }

    private var titleWeight: Font.Weight {
        switch node.kind {
        case .area:
            return .bold
        case .project:
            return .semibold
        case .task:
            return .medium
        case .subtask:
            return .regular
        }
    }

    private var cardFill: Color {
        switch node.kind {
        case .area:
            return Color(hex: node.colorHex).opacity(0.070)
        case .project:
            return Color.white.opacity(0.78)
        case .task:
            return Color.white.opacity(0.88)
        case .subtask:
            return TimelineTheme.surfaceMuted.opacity(0.70)
        }
    }

    private var cardStroke: Color {
        switch node.kind {
        case .area:
            return Color(hex: node.colorHex).opacity(0.18)
        case .project:
            return Color(hex: node.colorHex).opacity(0.16)
        case .task:
            return TimelineTheme.hairline.opacity(0.28)
        case .subtask:
            return TimelineTheme.hairline.opacity(0.20)
        }
    }

    private var railWidth: CGFloat {
        switch node.kind {
        case .area:
            return 3
        case .project:
            return 2
        case .task:
            return 0
        case .subtask:
            return 0
        }
    }

    private var railOpacity: Double {
        switch node.kind {
        case .area:
            return 0.50
        case .project:
            return 0.34
        case .task:
            return 0
        case .subtask:
            return 0
        }
    }

    @ViewBuilder
    private var nodeIcon: some View {
        switch node.kind {
        case .area:
            AreaOutlineMark(color: Color(hex: node.colorHex), size: 13)
        case .project:
            ProjectProgressMark(
                color: Color(hex: node.colorHex),
                progress: model.projectCompletionRatio(node.sourceID),
                size: 13
            )
        case .task:
            Image(systemName: node.isCompleted ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(node.isCompleted ? TimelineTheme.green : Color(hex: node.colorHex))
        case .subtask:
            Image(systemName: "circle.fill")
                .font(.system(size: 5, weight: .bold))
                .foregroundStyle(Color(hex: node.colorHex).opacity(0.52))
        }
    }
}

private struct KindPill: View {
    let kind: TimelineNodeKind
    let color: Color

    var body: some View {
        Text(label)
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(color.opacity(0.72))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(color.opacity(0.065))
            .clipShape(Capsule())
    }

    private var label: String {
        switch kind {
        case .area:
            return "AREA"
        case .project:
            return "PROJECT"
        case .task:
            return "TASK"
        case .subtask:
            return "SUBTASK"
        }
    }
}

private struct EmptyTimelineState: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "infinity")
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(TimelineTheme.hairline.opacity(0.65))
            Text("No tasks in this scope")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(TimelineTheme.textPrimary)
            Text("Add a task with dates to see the timeline stretch.")
                .font(.callout)
                .foregroundStyle(TimelineTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct AreaFormSheet: View {
    @ObservedObject var model: TimelineViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var symbolName = "rectangle.3.group"
    @State private var colorHex = "#4D8BFF"

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New Area")
                .font(.system(size: 22, weight: .bold))

            TextField("Name", text: $name)
            TextField("Color hex", text: $colorHex)

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Create") {
                    model.createArea(name: name, symbolName: symbolName, colorHex: colorHex)
                    dismiss()
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .textFieldStyle(.roundedBorder)
    }
}

private struct ProjectFormSheet: View {
    @ObservedObject var model: TimelineViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var notes = ""
    @State private var areaID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New Project")
                .font(.system(size: 22, weight: .bold))

            TextField("Title", text: $title)

            Picker("Area", selection: $areaID) {
                ForEach(model.sortedAreas) { area in
                    Text(area.name).tag(Optional(area.id))
                }
            }

            TextField("Notes", text: $notes, axis: .vertical)
                .lineLimit(3...5)

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Create") {
                    if let areaID = areaID ?? model.sortedAreas.first?.id {
                        model.createProject(title: title, areaID: areaID, notes: notes)
                    }
                    dismiss()
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.sortedAreas.isEmpty)
            }
        }
        .textFieldStyle(.roundedBorder)
        .onAppear {
            areaID = areaID ?? model.defaultAreaIDForNewProject()
        }
    }
}

private struct TaskFormSheet: View {
    @ObservedObject var model: TimelineViewModel
    @Environment(\.dismiss) private var dismiss

    let task: TimelineTask?
    let parentTaskID: UUID?

    @State private var title: String
    @State private var notes: String
    @State private var projectID: UUID?
    @State private var hasStartDate: Bool
    @State private var startDate: Date
    @State private var hasDueDate: Bool
    @State private var dueDate: Date
    @State private var tagsText: String
    @State private var checklistMode: ChecklistInputMode = .checks
    @State private var checklistItems: [ChecklistDraftItem]
    @FocusState private var focusedChecklistItemID: UUID?
    private let draftKey: String?

    init(model: TimelineViewModel, task: TimelineTask?, parentTaskID: UUID?) {
        self.model = model
        self.task = task
        self.parentTaskID = parentTaskID
        let draftKey = Self.draftKey(task: task, parentTaskID: parentTaskID)
        self.draftKey = draftKey
        let draft = draftKey.flatMap(TaskFormDraftStore.load)
        let fallbackProjectID = model.defaultProjectID(parentTaskID: parentTaskID)
        let preferredProjectID = draft?.projectID ?? task?.projectID ?? fallbackProjectID
        let validProjectID = preferredProjectID.flatMap { projectID in
            model.project(projectID) == nil ? nil : projectID
        } ?? fallbackProjectID

        let defaultDay = Calendar.current.startOfDay(for: Date())
        _title = State(initialValue: draft?.title ?? task?.title ?? "")
        _notes = State(initialValue: draft?.notes ?? task?.notes ?? "")
        _projectID = State(initialValue: validProjectID)
        _hasStartDate = State(initialValue: draft?.hasStartDate ?? (task?.startDate != nil))
        _startDate = State(initialValue: draft?.startDate ?? task?.startDate ?? defaultDay)
        _hasDueDate = State(initialValue: draft?.hasDueDate ?? (task?.dueDate != nil))
        _dueDate = State(initialValue: draft?.dueDate ?? task?.dueDate ?? defaultDay)
        _tagsText = State(initialValue: draft?.tagsText ?? task?.tags.joined(separator: ", ") ?? "")
        _checklistMode = State(initialValue: draft?.checklistMode ?? .checks)
        _checklistItems = State(initialValue: draft?.checklistItems.nonEmptyOrDefault() ?? [ChecklistDraftItem()])
    }

    private var hasInvalidDateRange: Bool {
        hasStartDate && hasDueDate && startDate > dueDate
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(task == nil ? (parentTaskID == nil ? "New Task" : "New Subtask") : "Edit Task")
                    .font(.system(size: 22, weight: .bold))
                Spacer()
                if let task {
                    Button(role: .destructive) {
                        clearDraft()
                        model.deleteTask(task.id)
                        dismiss()
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }

            TextField("Title", text: $title)

            Picker("Project", selection: $projectID) {
                Text("Select project")
                    .tag(Optional<UUID>.none)
                ForEach(model.sortedProjects) { project in
                    Text("\(model.areaTitle(for: project.id)) / \(project.title)")
                        .tag(Optional(project.id))
                }
            }
            .disabled(parentTaskID != nil)

            TextField("Notes", text: $notes, axis: .vertical)
                .lineLimit(3...6)

            VStack(alignment: .leading, spacing: 10) {
                Toggle("Start date", isOn: $hasStartDate)
                if hasStartDate {
                    DatePicker("Starts", selection: $startDate, displayedComponents: .date)
                }

                Toggle("Due date", isOn: $hasDueDate)
                if hasDueDate {
                    DatePicker("Due", selection: $dueDate, displayedComponents: .date)
                }

                if hasInvalidDateRange {
                    Text("Start date must be on or before due date.")
                        .font(.caption)
                        .foregroundStyle(TimelineTheme.red)
                }
            }

            TextField("Tags, comma separated", text: $tagsText)

            if parentTaskID == nil {
                ChecklistDraftEditor(
                    title: task == nil ? "Checklist" : "Add checklist items",
                    mode: $checklistMode,
                    items: $checklistItems,
                    focusedItemID: $focusedChecklistItemID,
                    onSubmit: addChecklistItem(after:),
                    onRemove: removeChecklistItem(_:)
                )
            }

            HStack {
                if let task {
                    Button(task.isCompleted ? "Reopen" : "Complete") {
                        clearDraft()
                        model.toggleCompletion(task.id)
                        dismiss()
                    }
                }

                Spacer()

                Button("Cancel") {
                    clearDraft()
                    dismiss()
                }
                Button("Save") {
                    if let projectID, !hasInvalidDateRange {
                        let savedTaskID = model.upsertTask(
                            id: task?.id,
                            projectID: projectID,
                            parentTaskID: parentTaskID,
                            title: title,
                            notes: notes,
                            startDate: hasStartDate ? startDate : nil,
                            dueDate: hasDueDate ? dueDate : nil,
                            tags: parsedTags
                        )
                        if parentTaskID == nil, let savedTaskID {
                            model.createSubtasks(
                                parentTaskID: savedTaskID,
                                projectID: projectID,
                                items: parsedChecklistItems
                            )
                        }
                    }
                    clearDraft()
                    dismiss()
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || projectID == nil || hasInvalidDateRange)
            }
        }
        .textFieldStyle(.roundedBorder)
        .onChange(of: title) { _ in saveDraft() }
        .onChange(of: notes) { _ in saveDraft() }
        .onChange(of: projectID) { _ in saveDraft() }
        .onChange(of: hasStartDate) { enabled in
            if enabled && hasDueDate && startDate > dueDate {
                dueDate = startDate
            }
            saveDraft()
        }
        .onChange(of: startDate) { newStart in
            if hasStartDate && hasDueDate && newStart > dueDate {
                dueDate = newStart
            }
            saveDraft()
        }
        .onChange(of: hasDueDate) { enabled in
            if enabled && hasStartDate && dueDate < startDate {
                dueDate = startDate
            }
            saveDraft()
        }
        .onChange(of: dueDate) { _ in saveDraft() }
        .onChange(of: tagsText) { _ in saveDraft() }
        .onChange(of: checklistMode) { _ in saveDraft() }
        .onChange(of: checklistItems) { _ in saveDraft() }
    }

    private var parsedTags: [String] {
        tagsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private var parsedChecklistItems: [(title: String, isCompleted: Bool)] {
        checklistItems
            .map { (title: $0.title.trimmingCharacters(in: .whitespacesAndNewlines), isCompleted: $0.isChecked) }
            .filter { !$0.title.isEmpty }
    }

    private func addChecklistItem(after id: UUID) {
        guard let index = checklistItems.firstIndex(where: { $0.id == id }) else { return }
        if checklistItems[index].title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return
        }
        let newItem = ChecklistDraftItem()
        checklistItems.insert(newItem, at: index + 1)
        DispatchQueue.main.async {
            focusedChecklistItemID = newItem.id
        }
    }

    private func removeChecklistItem(_ id: UUID) {
        guard let index = checklistItems.firstIndex(where: { $0.id == id }) else { return }
        focusedChecklistItemID = nil
        if checklistItems.count == 1 {
            checklistItems[0].title = ""
            checklistItems[0].isChecked = false
            let focusID = checklistItems[0].id
            DispatchQueue.main.async {
                focusedChecklistItemID = focusID
            }
            return
        }
        checklistItems.remove(at: index)
        let focusID = checklistItems[min(index, checklistItems.count - 1)].id
        DispatchQueue.main.async {
            focusedChecklistItemID = focusID
        }
    }

    private func saveDraft() {
        guard let draftKey else { return }
        if let task, !hasUnsavedEdits(relativeTo: task) {
            clearDraft()
            return
        }
        TaskFormDraftStore.save(
            TaskFormDraft(
                title: title,
                notes: notes,
                projectID: projectID,
                hasStartDate: hasStartDate,
                startDate: startDate,
                hasDueDate: hasDueDate,
                dueDate: dueDate,
                tagsText: tagsText,
                checklistMode: checklistMode,
                checklistItems: checklistItems
            ),
            key: draftKey
        )
    }

    private func hasUnsavedEdits(relativeTo task: TimelineTask) -> Bool {
        let originalTags = task.tags.joined(separator: ", ")
        let hasChecklistDraft = checklistItems.contains { !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let startChanged = hasStartDate != (task.startDate != nil)
            || (hasStartDate && task.startDate != startDate)
        let dueChanged = hasDueDate != (task.dueDate != nil)
            || (hasDueDate && task.dueDate != dueDate)
        return title != task.title
            || notes != task.notes
            || projectID != task.projectID
            || tagsText != originalTags
            || startChanged
            || dueChanged
            || hasChecklistDraft
    }

    private func clearDraft() {
        guard let draftKey else { return }
        TaskFormDraftStore.clear(key: draftKey)
    }

    private static func draftKey(task: TimelineTask?, parentTaskID: UUID?) -> String? {
        if let task {
            return "timeline.task-form-draft.edit.\(task.id.uuidString)"
        }
        return "timeline.task-form-draft.new.\(parentTaskID?.uuidString ?? "root")"
    }
}

private enum ChecklistInputMode: String, CaseIterable, Identifiable, Codable {
    case checks
    case numbered

    var id: String { rawValue }

    var title: String {
        switch self {
        case .checks:
            return "Checklist"
        case .numbered:
            return "Numbered"
        }
    }
}

private struct ChecklistDraftItem: Identifiable, Equatable, Codable {
    var id = UUID()
    var title = ""
    var isChecked = false

    init(id: UUID = UUID(), title: String = "", isChecked: Bool = false) {
        self.id = id
        self.title = title
        self.isChecked = isChecked
    }
}

private struct TaskFormDraft: Codable, Equatable {
    var title: String
    var notes: String
    var projectID: UUID?
    var hasStartDate: Bool
    var startDate: Date
    var hasDueDate: Bool
    var dueDate: Date
    var tagsText: String
    var checklistMode: ChecklistInputMode
    var checklistItems: [ChecklistDraftItem]
}

private enum TaskFormDraftStore {
    static func load(key: String) -> TaskFormDraft? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(TaskFormDraft.self, from: data)
    }

    static func save(_ draft: TaskFormDraft, key: String) {
        guard hasContent(draft), let data = try? JSONEncoder().encode(draft) else {
            clear(key: key)
            return
        }
        UserDefaults.standard.set(data, forKey: key)
    }

    static func clear(key: String) {
        UserDefaults.standard.removeObject(forKey: key)
    }

    private static func hasContent(_ draft: TaskFormDraft) -> Bool {
        !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !draft.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !draft.tagsText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || draft.hasStartDate
            || draft.hasDueDate
            || draft.checklistItems.contains { !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

private extension Array where Element == ChecklistDraftItem {
    func nonEmptyOrDefault() -> [ChecklistDraftItem] {
        isEmpty ? [ChecklistDraftItem()] : self
    }
}

private struct ChecklistDraftEditor: View {
    let title: String
    @Binding var mode: ChecklistInputMode
    @Binding var items: [ChecklistDraftItem]
    var focusedItemID: FocusState<UUID?>.Binding
    let onSubmit: (UUID) -> Void
    let onRemove: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TimelineTheme.textSecondary)

                Spacer()

                Picker("", selection: $mode) {
                    ForEach(ChecklistInputMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 180)
            }

            VStack(spacing: 6) {
                ForEach(items.map(\.id), id: \.self) { itemID in
                    if let item = item(for: itemID) {
                        ChecklistDraftRow(
                            itemID: itemID,
                            number: (items.firstIndex(where: { $0.id == itemID }) ?? 0) + 1,
                            mode: mode,
                            title: titleBinding(for: itemID),
                            isChecked: isCheckedBinding(for: itemID),
                            canRemove: items.count > 1 || !item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                            focusedItemID: focusedItemID,
                            onSubmit: { onSubmit(itemID) },
                            onRemove: { onRemove(itemID) }
                        )
                    }
                }
            }
            .padding(8)
            .background(Color.white.opacity(0.54))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(TimelineTheme.hairline.opacity(0.20), lineWidth: 1)
            }
        }
        .onAppear {
            if items.isEmpty {
                items = [ChecklistDraftItem()]
            }
        }
    }

    private func item(for id: UUID) -> ChecklistDraftItem? {
        items.first { $0.id == id }
    }

    private func titleBinding(for id: UUID) -> Binding<String> {
        Binding(
            get: {
                items.first(where: { $0.id == id })?.title ?? ""
            },
            set: { newValue in
                guard let index = items.firstIndex(where: { $0.id == id }) else { return }
                items[index].title = newValue
            }
        )
    }

    private func isCheckedBinding(for id: UUID) -> Binding<Bool> {
        Binding(
            get: {
                items.first(where: { $0.id == id })?.isChecked ?? false
            },
            set: { newValue in
                guard let index = items.firstIndex(where: { $0.id == id }) else { return }
                items[index].isChecked = newValue
            }
        )
    }
}

private struct ChecklistDraftRow: View {
    let itemID: UUID
    let number: Int
    let mode: ChecklistInputMode
    @Binding var title: String
    @Binding var isChecked: Bool
    let canRemove: Bool
    var focusedItemID: FocusState<UUID?>.Binding
    let onSubmit: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            if mode == .numbered {
                Text("\(number).")
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(TimelineTheme.textTertiary)
                    .frame(width: 24, alignment: .trailing)
            }

            Button {
                isChecked.toggle()
            } label: {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(isChecked ? TimelineTheme.accent : Color.white.opacity(0.72))
                    .frame(width: 19, height: 19)
                    .overlay {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .strokeBorder(
                                isChecked ? TimelineTheme.accent.opacity(0.28) : TimelineTheme.hairline.opacity(0.38),
                                lineWidth: 1
                            )
                    }
                    .overlay {
                        if isChecked {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
            }
            .buttonStyle(.plain)

            TextField("Subtask", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(isChecked ? TimelineTheme.textTertiary : TimelineTheme.textPrimary)
                .strikethrough(isChecked)
                .focused(focusedItemID, equals: itemID)
                .onSubmit(onSubmit)

            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(TimelineTheme.textTertiary)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .opacity(canRemove ? 1 : 0)
            .disabled(!canRemove)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isChecked ? TimelineTheme.accent.opacity(0.055) : TimelineTheme.canvas.opacity(0.70))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(
                            isChecked ? TimelineTheme.accent.opacity(0.14) : TimelineTheme.hairline.opacity(0.13),
                            lineWidth: 1
                        )
                }
        }
    }
}
