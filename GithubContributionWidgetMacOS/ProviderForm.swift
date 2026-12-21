import SwiftUI

struct ProviderForm: View {
    let accounts: AccountsModel
    let onContinue: (AccountProvider) -> Void

    private enum Service: String, CaseIterable, Identifiable {
        case github = "GitHub"
        case gitlab = "GitLab"

        var id: Self { self }
    }

    @State private var service = Service.github
    @State private var address = GitLabService.defaultInstance.absoluteString
    @State private var applicationID = ""

    init(
        accounts: AccountsModel,
        provider: AccountProvider?,
        onContinue: @escaping (AccountProvider) -> Void
    ) {
        self.accounts = accounts
        self.onContinue = onContinue
        if case .gitlab(let instance, let clientID) = provider {
            _service = State(initialValue: .gitlab)
            _address = State(initialValue: instance.absoluteString)
            _applicationID = State(initialValue: clientID)
        }
    }

    var body: some View {
        VStack(spacing: 16) {
            Picker("Service", selection: $service) {
                ForEach(Service.allCases) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            switch service {
            case .github:
                Text("Track the contributions of an account on github.com.")
                    .foregroundStyle(.secondary)
            case .gitlab:
                gitlabFields
            }

            Spacer(minLength: 0)

            Button("Continue") {
                if let provider { onContinue(provider) }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(provider == nil)
        }
    }

    @ViewBuilder
    private var gitlabFields: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Instance URL")
            TextField(
                "Instance URL",
                text: $address,
                prompt: Text(verbatim: "https://gitlab.example.com")
            )
            Text("Change it to use a self-hosted GitLab. It has to use HTTPS.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .textFieldStyle(.roundedBorder)

        if let instance, !usesBuiltInApplication {
            VStack(alignment: .leading, spacing: 6) {
                Text("Application ID")
                TextField(
                    "Application ID",
                    text: $applicationID,
                    prompt: savedApplicationID.map { Text(verbatim: $0) }
                )
                Text(
                    verbatim:
                        "Create an application with the read_user scope and http://localhost as the redirect URI. Turn off Confidential and turn on Device authorization grant."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                Link(
                    "Open application settings",
                    destination: instance.appending(
                        path: "-/user_settings/applications"
                    )
                )
                .font(.caption)
            }
            .textFieldStyle(.roundedBorder)
        }
    }

    private var instance: URL? { GitLabService.instanceURL(from: address) }

    private var usesBuiltInApplication: Bool {
        instance == GitLabService.defaultInstance
            && !Config.gitlabClientID.isEmpty
    }

    private var savedApplicationID: String? {
        instance.flatMap(accounts.gitlabClientID)
    }

    private var provider: AccountProvider? {
        switch service {
        case .github:
            return .github
        case .gitlab:
            guard let instance else { return nil }
            if usesBuiltInApplication {
                return .gitlab(
                    instance: instance,
                    clientID: Config.gitlabClientID
                )
            }
            let entered = applicationID.trimmingCharacters(
                in: .whitespacesAndNewlines
            )
            let clientID = entered.isEmpty ? savedApplicationID : entered
            return clientID.map { .gitlab(instance: instance, clientID: $0) }
        }
    }
}

#Preview {
    ProviderForm(accounts: AccountsModel(), provider: nil) { _ in }
        .padding()
        .frame(width: 420, height: 320)
}
