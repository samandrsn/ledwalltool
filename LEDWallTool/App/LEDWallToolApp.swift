import SwiftUI
import WallKit

@main
struct LEDWallToolApp: App {
    @StateObject private var store = ProjectStore()

    var body: some Scene {
        WindowGroup("LED Wall Tool") {
            ContentView()
                .environmentObject(store)
                .frame(minWidth: 1040, minHeight: 680)
                .preferredColorScheme(.dark)
                .onOpenURL { url in if url.isFileURL { store.openFile(url) } }
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])   // open files in this window, not a new one
        }
        .defaultSize(width: 1520, height: 940)
        .commands {
            AppInfoCommands()
            CommandGroup(replacing: .appSettings) {
                Button("Project Settings…") { NotificationCenter.default.post(name: .showProjectSettings, object: nil) }
                    .keyboardShortcut(",", modifiers: .command)
            }
            CommandGroup(replacing: .newItem) {
                Button("New Project") { store.newProject() }.keyboardShortcut("n")
                Button("Open…") { store.open() }.keyboardShortcut("o")
                Menu("Open Demo Project") {
                    ForEach(Demos.all) { d in Button(d.title) { store.openDemo(d) } }
                }
            }
            CommandGroup(replacing: .saveItem) {
                Button("Save") { store.save() }.keyboardShortcut("s")
                Button("Save As…") { store.saveAs() }.keyboardShortcut("s", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .printItem) {
                Button("Print Drawings…") { Exporters.printDrawings(store) }.keyboardShortcut("p")
            }
            CommandGroup(replacing: .undoRedo) {
                Button("Undo") { store.undoManager.undo() }.keyboardShortcut("z")
                Button("Redo") { store.undoManager.redo() }.keyboardShortcut("z", modifiers: [.command, .shift])
            }
            CommandMenu("Export") {
                Button("Drawing Set…") { store.showExport = true }.keyboardShortcut("e")
                Button("Cable Labels…") { store.showLabels = true }.keyboardShortcut("l", modifiers: [.command, .shift])
                Button("Drawings (PDF) with Last Settings…") { Exporters.exportDrawingsPDF(store) }.keyboardShortcut("e", modifiers: [.command, .shift])
                Button("Pixel Maps (PNG)…") { Exporters.exportPixelMaps(store) }
                Button("Cable Pull List (CSV)…") { Exporters.exportCablePullList(store) }
                Button("Resource Report (CSV)…") { Exporters.exportCSV(store) }
                Divider()
                Button("Export Project Panels…") { Exporters.exportPanelLibrary(store) }
                Button("Import Panels into Project…") { Exporters.importPanelLibrary(store) }
                Button("Export My Panels…") { Exporters.exportMyPanels() }
                Button("Import into My Panels…") { Exporters.importMyPanels(store) }
                Divider()
                Button("Export Processor Profiles…") { Exporters.exportProcessorProfiles(store) }
                Button("Import Processor Profiles…") { Exporters.importProcessorProfiles(store) }
            }
        }

        Window("About LED Wall Tool", id: "about") { AboutView() }
            .windowResizability(.contentSize)
            .windowStyle(.hiddenTitleBar)
        Window("What's New", id: "whatsnew") { WhatsNewView() }
            .windowResizability(.contentSize)
            .windowStyle(.hiddenTitleBar)
    }
}

enum Workspace: String, CaseIterable, Identifiable {
    case map = "2D Map", scene = "3D", pixel = "Processor Map", comp = "Comp & Mask", resources = "Resources"
    var id: String { rawValue }
    static let visible: [Workspace] = [.map, .scene, .pixel, .comp, .resources]
    var icon: String {
        switch self {
        case .map: return "square.grid.3x3"
        case .scene: return "cube.transparent"
        case .pixel: return "rectangle.dashed"
        case .comp: return "photo.on.rectangle"
        case .resources: return "gauge.with.dots.needle.33percent"
        }
    }
}

extension Notification.Name {
    static let showProjectSettings = Notification.Name("showProjectSettings")
}

struct ContentView: View {
    @EnvironmentObject private var store: ProjectStore
    @State private var selection: Selection? = .project
    @State private var workspace: Workspace = .map
    @State private var showInspector = true
    /// First launch (or new disclaimer wording): show the disclaimer. Skipped in the `-demo` screenshot mode.
    @State private var needsDisclaimer = !UserDefaults.standard.bool(forKey: "demo")
        && UserDefaults.standard.integer(forKey: "acceptedDisclaimer") < AppInfo.disclaimerVersion
    /// After an update (or first launch, once the disclaimer's accepted): what's new in this version.
    @State private var showWhatsNew = false

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $selection)
                .navigationSplitViewColumnWidth(min: 190, ideal: 220, max: 320)
        } detail: {
            Group {
                switch workspace {
                case .map: MapView(selection: $selection)
                case .scene: SceneWorkspace(selection: $selection)
                case .pixel: PixelMapView(selection: $selection)
                case .comp: CompView(selection: $selection)
                case .resources: ResourcesView(selection: $selection, workspace: $workspace)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { StatusBar() }
            .inspector(isPresented: $showInspector) {
                InspectorView(selection: $selection)
                    .inspectorColumnWidth(min: 270, ideal: 300, max: 440)
            }
        }
        .navigationTitle(store.project.name)
        .navigationSubtitle(store.fileURL?.lastPathComponent ?? "Not saved")
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("View", selection: $workspace) {
                    ForEach(Workspace.visible) { w in
                        if w == .resources, store.report.errorCount > 0 {
                            Text("\(w.rawValue) (\(store.report.errorCount))").tag(w)
                        } else {
                            Text(w.rawValue).tag(w)
                        }
                    }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            ToolbarItemGroup(placement: .primaryAction) {
                Menu {
                    Button("Wall") { selection = .wall(store.addWall()) }
                    Button("Processor") { selection = .processor(store.addProcessor()) }
                    Button("Power Distro") { selection = .equipment(store.addPowerDistro()) }
                    Menu("Input") {
                        ForEach(InputKind.allCases) { k in Button(k.title) { selection = .server(store.addServer(k)) } }
                    }
                    Menu("Panel Type") {
                        PanelLibraryMenu(includeBlank: true) { selection = .panelType(store.addPanelType($0)) }
                    }
                } label: { Label("Add", systemImage: "plus") }
                .help("Add a wall, processor, input or panel type")

                Button { Exporters.printDrawings(store) } label: { Label("Print Drawings", systemImage: "printer") }
                    .help("Print data & power drawings")
                Button { store.showExport = true } label: { Label("Export Drawings", systemImage: "square.and.arrow.up") }
                    .help("Export the drawing set: audience and rear views, schedules, BOM, pixel maps")
                Button { store.showLabels = true } label: { Label("Cable Labels", systemImage: "tag") }
                    .help("Design and print cable labels on Avery sheets or a label printer")
                Button { showInspector.toggle() } label: { Label("Inspector", systemImage: "sidebar.right") }
                    .help("Show or hide the inspector")
            }
        }
        .onChange(of: selection) { _, s in
            if case .wall(let id) = s { store.focusWallID = id }
        }
        .onReceive(NotificationCenter.default.publisher(for: .showProjectSettings)) { _ in selection = .project; showInspector = true }
        .onAppear(perform: applyLaunchArguments)
        .onAppear { UpdateChecker.shared.checkIfDue() }
        .onAppear { if !needsDisclaimer && WhatsNew.isDue { showWhatsNew = true } }
        .sheet(isPresented: $store.showExport) { ExportView().environmentObject(store) }
        .sheet(isPresented: $store.showLabels) { LabelsView().environmentObject(store) }
        .sheet(isPresented: $needsDisclaimer, onDismiss: { if WhatsNew.isDue { showWhatsNew = true } }) {
            DisclaimerSheet {
                UserDefaults.standard.set(AppInfo.disclaimerVersion, forKey: "acceptedDisclaimer")
                needsDisclaimer = false
            }
        }
        .sheet(isPresented: $showWhatsNew) { WhatsNewView { showWhatsNew = false } }
    }
}

struct IssueList: View {
    let issues: [Issue]
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(issues.isEmpty ? "No issues" : "\(issues.count) issue\(issues.count == 1 ? "" : "s")").font(.headline).padding(12)
            Divider()
            if issues.isEmpty {
                Label("Everything checks out.", systemImage: "checkmark.circle.fill").foregroundStyle(.green).padding(12)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(issues) { i in
                            Label { Text(i.message).fixedSize(horizontal: false, vertical: true) } icon: {
                                Image(systemName: i.level.symbol).foregroundStyle(i.level.color)
                            }
                            .textSelection(.enabled)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 360)
            }
        }
        .frame(width: 440)
    }
}

struct StatusBar: View {
    @EnvironmentObject private var store: ProjectStore

    var body: some View {
        let t = store.report.totals, s = store.project.settings
        // Widest layout that fits wins; narrow windows keep the essentials.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) {
                stat("Panels", t.panels.formatted())
                stat("Pixels", F.mp(t.pixels))
                stat("Weight", F.weight(t.kg, s.units))
                stat("Max", F.kw(t.wMax))
                stat("Typ", F.kw(t.wAvg))
                stat("@ \(Int(s.voltage.volts)) V", F.amps(t.wMax / s.voltage.volts))
                stat("208 3Φ", F.amps(Analysis.amps(t.wMax, .threePhase208)) + "/leg")
                stat("Circuits", "\(t.circuits)")
                stat("Data runs", "\(t.dataRuns)")
                Spacer(minLength: 12)
                checks
            }
            HStack(spacing: 14) {
                stat("Panels", t.panels.formatted())
                stat("Weight", F.weight(t.kg, s.units))
                stat("Max", F.kw(t.wMax))
                stat("@ \(Int(s.voltage.volts)) V", F.amps(t.wMax / s.voltage.volts))
                stat("Circuits", "\(t.circuits)")
                stat("Runs", "\(t.dataRuns)")
                Spacer(minLength: 12)
                checks
            }
            HStack(spacing: 12) {
                stat("Panels", t.panels.formatted())
                stat("Max", F.kw(t.wMax))
                stat("", F.amps(t.wMax / s.voltage.volts))
                Spacer(minLength: 8)
                checks
            }
        }
        .font(.caption)
        .monospacedDigit()
        .lineLimit(1)
        .padding(.horizontal, 12)
        .frame(height: 24)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    @State private var showIssues = false

    /// Error/warning counts. Hover for a tooltip listing them; click for the full list.
    private var checks: some View {
        let rep = store.report
        let shown = rep.issues.filter { $0.level > .info }
        return Button { showIssues.toggle() } label: {
            HStack(spacing: 10) {
                if rep.errorCount > 0 {
                    Label("\(rep.errorCount) error\(rep.errorCount == 1 ? "" : "s")", systemImage: "xmark.octagon.fill").foregroundStyle(.red)
                } else {
                    Label("No errors", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                }
                if rep.warningCount > 0 {
                    Label("\(rep.warningCount)", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .help(shown.isEmpty ? "No errors or warnings" : shown.prefix(12).map { "\($0.level == .error ? "✕" : "⚠︎") \($0.message)" }.joined(separator: "\n")
              + (shown.count > 12 ? "\n…and \(shown.count - 12) more (click to see all)" : ""))
        .popover(isPresented: $showIssues, arrowEdge: .top) { IssueList(issues: rep.issues) }
    }

    private func stat(_ k: String, _ v: String) -> some View {
        HStack(spacing: 4) { Text(k).foregroundStyle(.secondary); Text(v) }
    }
}

extension ContentView {
    /// Command-line conveniences for testing layouts: `-windowSize 1100x720 -workspace 3D -showExport YES -exportPDF out.pdf`.
    func applyLaunchArguments() {
        let d = UserDefaults.standard
        if let ws = d.string(forKey: "workspace").flatMap(Workspace.init(rawValue:)) { workspace = ws }
        if d.bool(forKey: "showExport") { store.showExport = true }
        // `-writeDemos dir` saves every sample project as a .ledwall file.
        if let dir = d.string(forKey: "writeDemos") {
            let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]
            for demo in Demos.all {
                let p = demo.make()
                try? e.encode(p).write(to: URL(fileURLWithPath: dir).appendingPathComponent(p.name + ".ledwall"))
            }
        }
        if let path = d.string(forKey: "exportLabels") {
            // Built-in template (name from -labelTemplate, default Cable Flag) on its own sheet, with outlines.
            let name = d.string(forKey: "labelTemplate") ?? "Cable Flag"
            let t = LabelTemplate.builtIns.first { $0.name == name } ?? .cableFlag
            var f = Labels.Filter(); f.media = Set(t.media); f.copies = t.copies
            if let logo = d.string(forKey: "labelLogo") { store.project.labelLogo = LabelImage.png(URL(fileURLWithPath: logo)) }
            let recs = Labels.records(store.project, store.report, f)
            let sheet = LabelSheet.preset(d.string(forKey: "labelSheet") ?? t.sheetID) ?? .single(w: t.width, h: t.height)
            try? LabelRenderer.pdf(t, recs, sheet: sheet, start: d.integer(forKey: "labelStart"), outlines: true,
                                      ink: LabelInk(rawValue: d.string(forKey: "labelInk") ?? "") ?? .color).write(to: URL(fileURLWithPath: path))
        }
        if d.bool(forKey: "showLabels") { store.showLabels = true }
        // `-exportPDF path.pdf` writes the drawing set without a save panel (for docs and checking layouts).
        if let path = d.string(forKey: "exportPDF") { try? Drawings.pdf(store.project, store.report).write(to: URL(fileURLWithPath: path)) }
        if let name = d.string(forKey: "wall"), let w = store.project.walls.first(where: { $0.name == name }) { store.focusWallID = w.id; selection = .wall(w.id) }
        if let name = d.string(forKey: "processor"), let pr = store.project.processors.first(where: { $0.name == name }) { selection = .processor(pr.id) }
        if let name = d.string(forKey: "profile"), let pr = store.project.processorProfiles.first(where: { $0.spec.name == name }) { selection = .processorProfile(pr.id) }
        // Don't start with the cursor sitting in the first text field.
        DispatchQueue.main.async { NSApp.keyWindow?.makeFirstResponder(nil) }
        if let s = d.string(forKey: "windowSize")?.split(separator: "x").compactMap({ Double($0) }), s.count == 2 {
            DispatchQueue.main.async { NSApp.windows.first { $0.isVisible && $0.frame.width > 400 }?.setContentSize(NSSize(width: s[0], height: s[1])) }
        }
    }
}
