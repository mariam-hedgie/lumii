import SwiftUI

@main
struct LumiiApp: App {
    var body: some Scene {
        WindowGroup {
            TodayHomeView()
        }
    }
}

private struct TodayHomeView: View {
    @State private var request = ""
    @State private var outcome: DailyOutfitSessionOutcome?
    @State private var isShowingCapture = false
    @State private var closet = TodayHomeView.defaultCloset
    @State private var hasLoadedCloset = false
    @State private var persistenceMessage: String?
    @State private var isCurrentOutfitSaved = false
    @FocusState private var isComposerFocused: Bool

    private let closetRepository: LocalClosetRepository
    private let outfitRepository: LocalOutfitRepository

    init() {
        let repository = LocalClosetRepository.applicationDefault()
        closetRepository = repository
        outfitRepository = LocalOutfitRepository.applicationDefault()

        let isRunningUITests = ProcessInfo.processInfo.environment["LUMII_UI_TESTING"] == "1"
        if isRunningUITests && ProcessInfo.processInfo.arguments.contains("-resetLumiiLocalClosetForTesting") {
            try? FileManager.default.removeItem(at: repository.fileURL)
            try? FileManager.default.removeItem(at: outfitRepository.fileURL)
        }
    }

    private static let defaultCloset = [
        ClosetItem(id: UUID(), name: "White scoop", category: .top, availability: .clean, warmth: 1),
        ClosetItem(id: UUID(), name: "Dark jeans", category: .bottom, availability: .clean, warmth: 2),
        ClosetItem(id: UUID(), name: "Cream cardigan", category: .layer, availability: .clean, warmth: 3),
        ClosetItem(id: UUID(), name: "Black boots", category: .shoes, availability: .clean, warmth: 2)
    ]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.99, green: 0.96, blue: 0.94), Color(red: 0.95, green: 0.95, blue: 0.99)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                header
                ScrollView {
                    content
                        .padding(.vertical, 28)
                }
                .frame(maxHeight: .infinity)
                composer
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .preferredColorScheme(nil)
        .sheet(isPresented: $isShowingCapture) {
            ClosetCaptureView { item in
                closet.append(item)
                saveCloset()
            }
        }
        .onAppear(perform: loadCloset)
        .alert("Your closet is still here", isPresented: Binding(
            get: { persistenceMessage != nil },
            set: { if !$0 { persistenceMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(persistenceMessage ?? "")
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text("lumii")
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .tracking(-1.2)
                if personalPieceCount > 0 {
                    Text("\(personalPieceCount) personal \(personalPieceCount == 1 ? "piece" : "pieces")")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("Personal piece count")
                }
            }
            Spacer()
            Button(action: { isShowingCapture = true }) {
                Image(systemName: "line.3.horizontal")
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .frame(width: 42, height: 42)
                    .background(.thinMaterial, in: Circle())
            }
            .accessibilityLabel("Open menu")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch outcome {
        case .outfit(let request, let recommendation):
            OutfitRevealView(
                originalRequest: request.originalText,
                recommendation: recommendation,
                isSaved: isCurrentOutfitSaved,
                onKeep: { saveOutfit(originalRequest: request.originalText, recommendation: recommendation) }
            )
        case .needsCapture(let role):
            CaptureRecoveryView(role: role)
        case .invalidRequest:
            EmptyRequestView()
        case nil:
            WelcomeView()
        }
    }

    private var composer: some View {
        HStack(spacing: 12) {
            TextField("What are we getting dressed for?", text: $request, axis: .vertical)
                .lineLimit(1...3)
                .textInputAutocapitalization(.sentences)
                .submitLabel(.go)
                .onSubmit(submit)
                .focused($isComposerFocused)
                .accessibilityLabel("Outfit request")

            Button(action: submit) {
                Image(systemName: "arrow.up")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Color.black, in: Circle())
            }
            .accessibilityLabel("Find an outfit")
        }
        .padding(8)
        .padding(.leading, 10)
        .background(.regularMaterial, in: Capsule())
        .overlay {
            Capsule().strokeBorder(.white.opacity(0.55), lineWidth: 1)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    isComposerFocused = false
                }
            }
        }
    }

    private func submit() {
        isCurrentOutfitSaved = false
        outcome = DailyOutfitSession(closet: closet).submit(
            request: request,
            requirements: OutfitRequirements(needsWarmLayer: true, requiresShoes: true)
        )
    }

    private func saveOutfit(originalRequest: String, recommendation: OutfitRecommendation) {
        do {
            try outfitRepository.save(SavedOutfit(
                id: UUID(),
                originalRequest: originalRequest,
                itemIDs: recommendation.items.map(\.id),
                savedAt: Date()
            ))
            isCurrentOutfitSaved = true
        } catch {
            persistenceMessage = "Lumii could not save that look yet. Please try again."
        }
    }

    private func loadCloset() {
        guard !hasLoadedCloset else { return }
        hasLoadedCloset = true

        do {
            let savedCloset = try closetRepository.load()
            if !savedCloset.isEmpty {
                closet = savedCloset
            }
        } catch {
            persistenceMessage = "Lumii could not read the saved closet. Your current session is still safe."
        }
    }

    private func saveCloset() {
        do {
            try closetRepository.save(closet)
        } catch {
            persistenceMessage = "Lumii could not save that piece yet. Please try again."
        }
    }

    private var personalPieceCount: Int {
        max(closet.count - Self.defaultCloset.count, 0)
    }
}

private struct WelcomeView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Good style is\nusually practical.")
                .font(.system(size: 42, weight: .semibold, design: .rounded))
                .tracking(-1.6)
            Text("Tell Lumii what your day looks like. It will start with one complete idea, then help you make it yours.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Label("Trying a fictional sample closet", systemImage: "sparkles")
                .font(.subheadline.weight(.medium))
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct EmptyRequestView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Give me one tiny clue.")
                .font(.largeTitle.weight(.semibold))
            Text("For example: \"dinner after class, cute but I need to walk.\"")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CaptureRecoveryView: View {
    let role: ClosetCategory

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("One piece, then we can build.")
                .font(.largeTitle.weight(.semibold))
            Text("Add a clean \(role.displayName.lowercased()) so Lumii can make this outfit credible.")
                .font(.title3)
                .foregroundStyle(.secondary)
            HStack {
                Button("Try the sample closet", action: {})
                    .buttonStyle(.borderedProminent)
                Button("Save for later", action: {})
                    .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct OutfitRevealView: View {
    let originalRequest: String
    let recommendation: OutfitRecommendation
    let isSaved: Bool
    let onKeep: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Your first idea")
                .font(.title2.weight(.semibold))
            OutfitCanvas(items: recommendation.items)
            Text("Made for: \(originalRequest)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Text("A fitted base keeps the shape intentional; the cardigan gives you an easy layer if it gets cooler later.")
                .font(.title3)
                .fixedSize(horizontal: false, vertical: true)
            if isSaved {
                Text("Saved to Today")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            HStack {
                Button("Keep this", action: onKeep)
                    .buttonStyle(.borderedProminent)
                Button("Change a piece") {}
                    .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct OutfitCanvas: View {
    let items: [ClosetItem]

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 34)
                .fill(Color(red: 0.16, green: 0.15, blue: 0.20))
            VStack(spacing: 6) {
                Image(systemName: "tshirt.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.white)
                Image(systemName: "figure.stand")
                    .font(.system(size: 100))
                    .foregroundStyle(Color(red: 0.73, green: 0.65, blue: 0.57))
            }
            .accessibilityHidden(true)
            VStack {
                HStack {
                    Text("SAMPLE LOOK")
                        .font(.caption2.weight(.bold))
                        .tracking(1.3)
                        .foregroundStyle(.white.opacity(0.72))
                    Spacer()
                }
                Spacer()
                HStack(spacing: 6) {
                    ForEach(items) { item in
                        Text(item.name)
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(.white.opacity(0.14), in: Capsule())
                    }
                }
                .foregroundStyle(.white)
            }
            .padding(18)
        }
        .frame(height: 290)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Sample outfit: \(items.map(\.name).joined(separator: ", "))")
    }
}
