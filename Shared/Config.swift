nonisolated enum Config {
    static let githubClientID = "Iv23liYBRhepLJ5ThPff"

    #if DEBUG
        static let storageDirectoryName = "GithubContributionWidget-Dev"
    #else
        static let storageDirectoryName = "GithubContributionWidget"
    #endif
}
