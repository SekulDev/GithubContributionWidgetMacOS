import SwiftUI

struct ContentView: View {
    @Bindable var accounts: AccountsModel

    private enum SidebarItem: Hashable {
        case account(Account.ID)
        case setupGuide
    }

    private struct SignInRequest: Identifiable {
        let id = UUID()
        var provider: AccountProvider?
    }

    @Environment(\.scenePhase) private var scenePhase
    @State private var selection: SidebarItem? = .setupGuide
    @State private var signInRequest: SignInRequest?
    @State private var accountToRemove: Account?

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Accounts") {
                    ForEach(accounts.accounts) { account in
                        AccountRow(account: account)
                            .tag(SidebarItem.account(account.id))
                            .contextMenu {
                                Button("Remove…", role: .destructive) {
                                    accountToRemove = account
                                }
                            }
                    }
                    if accounts.accounts.isEmpty {
                        Text("No accounts yet")
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Help") {
                    Label("Setup Guide", systemImage: "book")
                        .tag(SidebarItem.setupGuide)
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 230)
            .safeAreaInset(edge: .bottom) {
                Button {
                    signInRequest = SignInRequest()
                } label: {
                    Label("Add Account", systemImage: "plus")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.large)
                .padding(12)
            }
        } detail: {
            if case .account(let id) = selection,
                let account = accounts.accounts.first(where: { $0.id == id })
            {
                AccountDetailView(
                    account: account,
                    reconnect: {
                        signInRequest = SignInRequest(
                            provider: account.provider
                        )
                    },
                    remove: { accountToRemove = account }
                )
            } else {
                SetupGuideView()
            }
        }
        .frame(minWidth: 760, minHeight: 520)
        .sheet(item: $signInRequest) { request in
            AddAccountView(
                accounts: accounts,
                provider: request.provider
            ) { account in
                selection = .account(account.id)
            }
        }
        .confirmationDialog(
            "Remove \(accountToRemove?.login ?? "account")?",
            isPresented: Binding(
                get: { accountToRemove != nil },
                set: { if !$0 { accountToRemove = nil } }
            ),
            presenting: accountToRemove
        ) { account in
            Button("Remove", role: .destructive) {
                Task { await accounts.remove(account) }
            }
        } message: { account in
            Text(
                "Widgets showing this account will stop updating. To also revoke access, remove the app in your \(account.serviceName) settings under Applications."
            )
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { accounts.errorMessage != nil },
                set: { if !$0 { accounts.errorMessage = nil } }
            )
        ) {
        } message: {
            Text(accounts.errorMessage ?? "")
        }
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active { accounts.reload() }
        }
        .task { await accounts.renewIdleTokens() }
    }
}

private struct AccountRow: View {
    let account: Account

    var body: some View {
        HStack(spacing: 10) {
            AvatarView(url: account.avatarURL, size: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(account.login)
                Text(
                    account.name.map { "\($0) · \(account.serviceName)" }
                        ?? account.serviceName
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if account.needsReauthorization {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help("This account has to be connected again")
            }
        }
        .padding(.vertical, 3)
    }
}

struct AvatarView: View {
    let url: URL?
    let size: CGFloat

    var body: some View {
        AsyncImage(url: url) { image in
            image.resizable()
        } placeholder: {
            Image(systemName: "person.crop.circle.fill")
                .resizable()
                .foregroundStyle(.secondary)
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
    }
}

#Preview {
    ContentView(accounts: AccountsModel())
        .frame(width: 1000, height: 800)
}
