import AppIntents

enum ThemeOption: String, AppEnum {
    case auto
    case github
    case gitlab
    case halloween
    case winter

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Theme"

    static let caseDisplayRepresentations:
        [ThemeOption: DisplayRepresentation] =
            [
                .auto: "Auto",
                .github: "GitHub",
                .gitlab: "GitLab",
                .halloween: "Halloween",
                .winter: "Winter",
            ]

    var theme: any Theme {
        switch self {
        case .auto: AutoTheme()
        case .github: ColorTheme.github
        case .gitlab: ColorTheme.gitlab
        case .halloween: ColorTheme.halloween
        case .winter: ColorTheme.winter
        }
    }
}
