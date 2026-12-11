import AppKit
import SwiftUI
import SwitchboardCore

/// The first-run tour: five steps in a fixed 560×460 frame.
struct OnboardingView: View {
    private enum Access { case notAsked, asking, allowed, denied }

    @Environment(AppModel.self) private var model
    @Environment(WindowManager.self) private var windows
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step: OnboardingStep
    @State private var outgoing: OnboardingStep?
    @State private var movingForward = true
    /// False from the moment a step changes until the new page has appeared and the slide starts.
    @State private var arrived = true
    @State private var isChanging = false
    @State private var access = Access.notAsked
    @State private var modeName = ""
    @State private var modeSymbol: String? = "briefcase.fill"
    @State private var createdModeID: UUID?
    @FocusState private var nameFocused: Bool

    /// `initialStep` exists for snapshots; the app always starts at step 1.
    init(initialStep: OnboardingStep = .welcome) {
        _step = State(initialValue: initialStep)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                ForEach([outgoing, step].compactMap { $0 }, id: \.self) { shown in
                    slot(shown)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            footer
        }
        .frame(width: 560, height: 460)
        .ignoresSafeArea(.container, edges: .top)
    }

    // MARK: Navigation

    private static let slideDistance: CGFloat = 160

    /// One page and its slide. Direction and step are written together, and both pages read the same
    /// `arrived` flag, so the exit and the entrance can never disagree. Reduce Motion crossfades only.
    @ViewBuilder private func slot(_ shown: OnboardingStep) -> some View {
        let isNew = shown == step
        let distance = reduceMotion ? 0 : Self.slideDistance
        let direction: CGFloat = movingForward ? 1 : -1
        let offset = isNew ? (arrived ? 0 : direction * distance) : (arrived ? -direction * distance : 0)
        let visible = isNew ? arrived : !arrived
        // The fades are timed apart from the slide: the old page clears quickly and the new one fades in a beat
        // later, so the two titles never sit on top of each other mid-slide.
        let fade = isNew
            ? Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion).delay(0.06)
            : Theme.Motion.resolve(Theme.Motion.quick, reduceMotion: reduceMotion)
        page(shown)
            .offset(x: offset)
            .animation(fade) { $0.opacity(visible ? 1 : 0) }
            .allowsHitTesting(isNew)
            .accessibilityHidden(!isNew)
            // The new page's own first appearance starts the slide, so it always begins off to the side.
            .onAppear { if isNew && !arrived { startSlide() } }
    }

    private func startSlide() {
        withAnimation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)) { arrived = true }
        Task {
            try? await Task.sleep(for: .milliseconds(320))
            outgoing = nil
            isChanging = false
        }
    }

    private func go(to target: OnboardingStep) {
        // Ignored while a slide is in flight, so a held Return can't skip steps.
        guard !isChanging, target != step else { return }
        isChanging = true
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            movingForward = target.rawValue > step.rawValue
            outgoing = step
            arrived = false
            step = target
        }
    }

    private func advance() {
        if let next = step.next { go(to: next) }
    }

    private func finish(openEditor: Bool) {
        windows.closeOnboarding() // closing marks the tour complete
        if openEditor { windows.showEditor(selecting: createdModeID) }
    }

    // MARK: Pages

    @ViewBuilder private func page(_ shown: OnboardingStep) -> some View {
        switch shown {
        case .welcome: WelcomePage()
        case .home: HomePage(home: model.library.home, iconURL: model.resolvedAppURL)
        case .appearance: AppearancePage(access: accessState, onAllow: requestAccess)
        case .firstMode: firstModePage
        case .done: DonePage()
        }
    }

    private var firstModePage: some View {
        OnboardingPage(step: .firstMode) {
            Image(systemName: modeSymbol ?? "circle.grid.2x2.fill")
                .font(.system(size: 40))
                .foregroundStyle(modeSymbol == nil ? .secondary : .primary)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 96, height: 96)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: Theme.Radius.panel))
                .animation(Theme.Motion.resolve(Theme.Motion.quick, reduceMotion: reduceMotion), value: modeSymbol)
        } extra: {
            VStack(spacing: Theme.Spacing.md) {
                TextField("Work", text: $modeName)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.large)
                    .multilineTextAlignment(.center)
                    .frame(width: 240)
                    .focused($nameFocused)
                    .onSubmit(primaryAction)
                    .accessibilityLabel("Mode name")
                SymbolPicker(selection: $modeSymbol)
            }
            .disabled(createdModeID != nil)
            .opacity(createdModeID == nil ? 1 : 0.5)
            .animation(Theme.Motion.resolve(Theme.Motion.quick, reduceMotion: reduceMotion), value: createdModeID)
            .task { nameFocused = true }
        }
    }

    private var accessState: AppearancePage.State {
        switch access {
        case .notAsked: .notAsked
        case .asking: .asking
        case .allowed: .allowed
        case .denied: .denied
        }
    }

    /// Runs only when the user clicks "Allow Access". macOS shows its Automation prompt the first time.
    private func requestAccess() {
        guard access != .asking else { return }
        withAnimation(Theme.Motion.resolve(Theme.Motion.quick, reduceMotion: reduceMotion)) { access = .asking }
        Task {
            let allowed = await Self.probeAutomation()
            // If the window closed meanwhile, this writes to state nobody is showing; harmless.
            withAnimation(Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)) {
                access = allowed ? .allowed : .denied
            }
        }
    }

    private static func probeAutomation() async -> Bool {
        let source = "tell application \"System Events\" to tell appearance preferences to get dark mode"
        return await AppleScriptRunner.run(source) == nil
    }

    // MARK: Footer

    private var trimmedName: String { modeName.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var primaryDisabled: Bool { step == .firstMode && createdModeID == nil && trimmedName.isEmpty }

    private var primaryTitle: String {
        step == .firstMode && createdModeID != nil ? "Continue" : step.primaryTitle
    }

    private func primaryAction() {
        guard !primaryDisabled else { return }
        switch step {
        case .firstMode:
            if createdModeID == nil { createdModeID = model.addMode(name: trimmedName, symbol: modeSymbol) }
            advance()
        case .done:
            finish(openEditor: false)
        default:
            advance()
        }
    }

    private var footer: some View {
        let quick = Theme.Motion.resolve(Theme.Motion.quick, reduceMotion: reduceMotion)
        return ZStack {
            PageDots(current: step)
            HStack(spacing: Theme.Spacing.md) {
                if let previous = step.previous {
                    Button("Back") { go(to: previous) }
                        .controlSize(.large)
                        .transition(.opacity)
                }
                Spacer()
                if step == .firstMode && createdModeID == nil {
                    Button("Skip for now") { advance() }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                        .controlSize(.large)
                        .transition(.opacity)
                }
                if step == .done {
                    Button("Open Editor") { finish(openEditor: true) }
                        .controlSize(.large)
                        .transition(.opacity)
                }
                Button(primaryTitle, action: primaryAction)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                    .disabled(primaryDisabled)
                    .contentTransition(.opacity)
            }
        }
        .animation(quick, value: step)
        .animation(quick, value: createdModeID)
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.bottom, Theme.Spacing.xl)
        .frame(height: 64 + Theme.Spacing.xs, alignment: .bottom)
    }
}

// MARK: - Page chrome

private struct PageDots: View {
    let current: OnboardingStep
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 6) {
            ForEach(OnboardingStep.allCases, id: \.self) { step in
                Capsule()
                    .fill(step == current ? Color.accentColor : Color.primary.opacity(0.2))
                    .frame(width: step == current ? 18 : 6, height: 6)
            }
        }
        .animation(Theme.Motion.resolve(Theme.Motion.quick, reduceMotion: reduceMotion), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current.rawValue + 1) of \(OnboardingStep.allCases.count)")
    }
}

/// Shared layout so titles line up from step to step: hero, title, body, extra.
private struct OnboardingPage<Hero: View, Extra: View>: View {
    let step: OnboardingStep
    @ViewBuilder let hero: Hero
    @ViewBuilder let extra: Extra

    var body: some View {
        VStack(spacing: 0) {
            hero
                .frame(height: 96)
                .padding(.bottom, Theme.Spacing.xl)
            Text(step.title)
                .font(.title.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Text(step.body)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 400)
                .padding(.top, Theme.Spacing.sm)
            extra
                .padding(.top, Theme.Spacing.xl)
            Spacer(minLength: 0)
        }
        .padding(.top, 56)
        .padding(.horizontal, Theme.Spacing.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

// MARK: - Steps

private struct WelcomePage: View {
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        OnboardingPage(step: .welcome) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
                .scaleEffect(appeared || reduceMotion ? 1 : 0.9)
                .opacity(appeared ? 1 : 0)
                .accessibilityHidden(true)
        } extra: {
            EmptyView()
        }
        .onAppear {
            withAnimation(Theme.Motion.resolve(Theme.Motion.emphasized, reduceMotion: reduceMotion)) { appeared = true }
        }
    }
}

private struct HomePage: View {
    let home: Mode
    let iconURL: (String) -> URL?
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var apps: [ModeApp] { Array(home.apps.prefix(12)) }

    var body: some View {
        OnboardingPage(step: .home) {
            HStack(spacing: Theme.Spacing.xs) {
                ForEach(Array(apps.enumerated()), id: \.element.id) { index, app in
                    Image(nsImage: icon(for: app))
                        .resizable()
                        .frame(width: 36, height: 36)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared || reduceMotion ? 0 : 8)
                        .animation(
                            Theme.Motion.resolve(Theme.Motion.standard, reduceMotion: reduceMotion)
                                .delay(reduceMotion ? 0 : Double(index) * 0.04),
                            value: appeared)
                        .accessibilityLabel(app.name)
                }
                if apps.isEmpty {
                    Image(systemName: "house.fill").font(.system(size: 36)).foregroundStyle(.secondary)
                }
            }
        } extra: {
            HStack(spacing: Theme.Spacing.lg) {
                Label(home.appearance == .dark ? "Dark" : "Light",
                      systemImage: home.appearance == .dark ? "moon.fill" : "sun.max.fill")
                    .font(.callout)
                    .padding(.horizontal, Theme.Spacing.md)
                    .padding(.vertical, Theme.Spacing.xs + 2)
                    .background(.quaternary.opacity(0.6), in: Capsule())
                if let url = home.wallpaperURL, let image = NSImage(contentsOf: url) {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 96, height: 60)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.row))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.row)
                            .strokeBorder(Color(nsColor: .separatorColor)))
                        .accessibilityLabel("Home wallpaper")
                } else {
                    Text("No wallpaper saved — choose one in the editor.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .onAppear { appeared = true }
    }

    private func icon(for app: ModeApp) -> NSImage {
        if let url = iconURL(app.bundleID) { return NSWorkspace.shared.icon(forFile: url.path) }
        return NSImage(systemSymbolName: "app.dashed", accessibilityDescription: app.name) ?? NSImage()
    }
}

private struct AppearancePage: View {
    enum State { case notAsked, asking, allowed, denied }
    let access: State
    let onAllow: () -> Void

    var body: some View {
        OnboardingPage(step: .appearance) {
            Image(systemName: "circle.lefthalf.filled")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        } extra: {
            ZStack {
                switch access {
                case .notAsked:
                    Button("Allow Access", action: onAllow).controlSize(.large).transition(.opacity)
                case .asking:
                    ProgressView().controlSize(.small).transition(.opacity)
                case .allowed:
                    Label("Allowed", systemImage: "checkmark.circle.fill")
                        .symbolRenderingMode(.multicolor)
                        .foregroundStyle(Color.accentColor)
                        .labelStyle(AccentCheckStyle())
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                case .denied:
                    Text("Not allowed. You can change this later in System Settings › Privacy & Security › Automation.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 360)
                        .transition(.opacity)
                }
            }
            .frame(minHeight: 40)
        }
    }
}

/// Accent check beside primary text.
private struct AccentCheckStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Theme.Spacing.sm) {
            configuration.icon.foregroundStyle(Color.accentColor).font(.title2)
            configuration.title.foregroundStyle(.primary).font(.body)
        }
    }
}

private struct DonePage: View {
    var body: some View {
        OnboardingPage(step: .done) {
            MenuBarHint().frame(maxHeight: .infinity, alignment: .top).padding(.top, Theme.Spacing.lg)
        } extra: {
            EmptyView()
        }
    }
}
