import SwiftUI

struct AccountDetailView: View {
    let account: GitHubAccount
    let reconnect: () -> Void
    let remove: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            AvatarView(url: account.avatarURL, size: 96)

            VStack(spacing: 4) {
                Text(account.name ?? account.login)
                    .font(.title)
                    .fontWeight(.bold)
                if let profile = URL(
                    string: "https://github.com/\(account.login)"
                ) {
                    Link("@\(account.login)", destination: profile)
                }
            }

            if account.needsReauthorization {
                Label(
                    "GitHub no longer accepts this sign-in. Reconnect the account to keep its widgets updating.",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .foregroundStyle(.orange)
                Button("Reconnect", action: reconnect)
                    .buttonStyle(.borderedProminent)
            } else {
                Label("Connected", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text(
                    "To show this account, right-click a widget, select 'Edit Widget' and choose \(account.login)."
                )
                .foregroundStyle(.secondary)
            }

            Button("Remove Account…", role: .destructive, action: remove)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 420)
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
