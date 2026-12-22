import SwiftUI
import SwiftData

@main
struct Kubajv3App: App {
    @State private var preferences = AppPreferences.shared

    private static let modelSchema = Schema([
        Folder.self,
        LogRecord.self,
    ])

    @State private var containerResult: Result<ModelContainer, Error> = Self.createModelContainer()

    var body: some Scene {
        WindowGroup {
            switch containerResult {
            case .success(let container):
                RootView()
                    .environment(preferences)
                    .environment(\.locale, Locale(identifier: preferences.appLanguage.localeIdentifier))
                    .modelContainer(container)
            case .failure(let error):
                DatabaseRecoveryView(errorMessage: error.localizedDescription) {
                    containerResult = Self.createModelContainer()
                }
                .environment(\.locale, Locale(identifier: preferences.appLanguage.localeIdentifier))
            }
        }
    }

    private static func createModelContainer() -> Result<ModelContainer, Error> {
        let configuration = ModelConfiguration(
            schema: modelSchema,
            isStoredInMemoryOnly: false
        )

        do {
            let container = try ModelContainer(
                for: modelSchema,
                configurations: [configuration]
            )
            return .success(container)
        } catch {
            return .failure(error)
        }
    }
}

private struct DatabaseRecoveryView: View {
    let errorMessage: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.system(size: 48, weight: .semibold))
                .foregroundStyle(.red)

            Text(L10n.App.name)
                .font(.title2.bold())

            Text(errorMessage)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            Button(action: onRetry) {
                Label("Retry", systemImage: "arrow.clockwise")
                    .font(.headline)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
    }
}

private struct RootView: View {
    @Environment(AppPreferences.self) private var preferences
    @State private var isActive = false

    var body: some View {
        ZStack {
            if isActive {
                Group {
                    if preferences.hasCompletedOnboarding {
                        ContentView()
                    } else {
                        OnboardingView()
                    }
                }
                .id(preferences.appLanguage)
                .transition(.opacity)
            } else {
                SplashView()
                    .transition(.opacity)
            }
        }
        .task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            withAnimation(.easeInOut(duration: 0.45)) {
                isActive = true
            }
        }
    }
}
