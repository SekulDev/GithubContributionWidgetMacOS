import SwiftUI

struct AddAccountView: View {
    let accounts: AccountsModel
    let onAdded: (Account) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var provider: AccountProvider?
    @State private var isSigningIn: Bool

    init(
        accounts: AccountsModel,
        provider: AccountProvider?,
        onAdded: @escaping (Account) -> Void
    ) {
        self.accounts = accounts
        self.onAdded = onAdded
        _provider = State(initialValue: provider)
        _isSigningIn = State(initialValue: provider != nil)
    }

    var body: some View {
        VStack(spacing: 20) {
            Text(title)
                .font(.title2)
                .fontWeight(.bold)

            if isSigningIn, let provider {
                SignInView(
                    accounts: accounts,
                    provider: provider,
                    back: { isSigningIn = false },
                    onAdded: {
                        onAdded($0)
                        dismiss()
                    }
                )
            } else {
                ProviderForm(accounts: accounts, provider: provider) {
                    provider = $0
                    isSigningIn = true
                }
            }

            Button("Cancel", role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
        }
        .padding(24)
        .frame(width: 420, height: 400)
    }

    private var title: String {
        guard isSigningIn, let provider else { return "Add Account" }
        return "Add \(provider.service.name) Account"
    }
}
