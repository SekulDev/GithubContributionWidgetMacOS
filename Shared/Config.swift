nonisolated enum Config {
    static let githubClientID = "Iv23liYBRhepLJ5ThPff"
    static let gitlabClientID =
        "36eec79e5c126737da90839215a7e18e6534bf7c35d24887681007f3f16f9014"

    #if DEBUG
        static let storageDirectoryName = "GithubContributionWidget-Dev"
    #else
        static let storageDirectoryName = "GithubContributionWidget"
    #endif
}
