import SwiftUI

struct SignInView: View {
    let accounts: AccountsModel
    let provider: AccountProvider
    let back: () -> Void
    let onAdded: (Account) -> Void

    private enum Phase {
        case requestingCode
        case waiting(DeviceCode)
        case failed(String)
    }

    @Environment(\.openURL) private var openURL
    @State private var phase = Phase.requestingCode
    @State private var attempt = 0

    private var serviceName: String { provider.service.name }

    var body: some View {
        VStack(spacing: 20) {
            switch phase {
            case .requestingCode:
                ProgressView()
                    .frame(maxHeight: .infinity)
            case .waiting(let code):
                waitingView(code)
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.secondary)
                    .frame(maxHeight: .infinity)
                HStack {
                    Button("Back", action: back)
                    Button("Try Again") { attempt += 1 }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxHeight: .infinity)
        .task(id: attempt) { await signIn() }
    }

    @ViewBuilder
    private func waitingView(_ code: DeviceCode) -> some View {
        Text("Enter this code on \(serviceName) to connect your account:")

        Text(code.userCode)
            .font(.system(size: 32, weight: .bold, design: .monospaced))
            .textSelection(.enabled)

        Button("Copy Code and Open \(serviceName)") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(code.userCode, forType: .string)
            openURL(code.verificationUriComplete ?? code.verificationUri)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)

        Text(
            "\(serviceName) connects the account you're signed in to in your browser. To add a different one, switch accounts there first."
        )
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)

        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text("Waiting for authorization…")
                .foregroundStyle(.secondary)
        }
    }

    private func signIn() async {
        phase = .requestingCode
        do {
            let code = try await provider.service.oauth.requestDeviceCode()
            phase = .waiting(code)
            onAdded(try await accounts.signIn(to: provider, with: code))
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed(error.localizedDescription)
        }
    }
}
