import SwiftUI

struct AddAccountView: View {
    let accounts: AccountsModel
    let onAdded: (GitHubAccount) -> Void

    private enum Phase {
        case requestingCode
        case waiting(DeviceCode)
        case failed(String)
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var phase = Phase.requestingCode
    @State private var attempt = 0

    var body: some View {
        VStack(spacing: 20) {
            Text("Add GitHub Account")
                .font(.title2)
                .fontWeight(.bold)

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
                Button("Try Again") { attempt += 1 }
                    .buttonStyle(.borderedProminent)
            }

            Button("Cancel", role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
        }
        .multilineTextAlignment(.center)
        .padding(24)
        .frame(width: 400, height: 340)
        .task(id: attempt) { await signIn() }
    }

    @ViewBuilder
    private func waitingView(_ code: DeviceCode) -> some View {
        Text("Enter this code on GitHub to connect your account:")

        Text(code.userCode)
            .font(.system(size: 32, weight: .bold, design: .monospaced))
            .textSelection(.enabled)

        Button("Copy Code and Open GitHub") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(code.userCode, forType: .string)
            openURL(code.verificationUri)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)

        Text(
            "GitHub connects the account you're signed in to in your browser. To add a different one, switch accounts there first."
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
            let code = try await GitHubAuth.requestDeviceCode()
            phase = .waiting(code)
            onAdded(try await accounts.signIn(with: code))
            dismiss()
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed(error.localizedDescription)
        }
    }
}
