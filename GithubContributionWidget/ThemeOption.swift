enum ThemeOption: String, CaseIterable {
    case auto = "Auto"
    case github = "GitHub"
    case gitlab = "GitLab"
    case halloween = "Halloween"
    case winter = "Winter"
    case monochrome = "Monochrome"

    var theme: any Theme {
        switch self {
        case .auto: AutoTheme()
        case .github: ColorTheme.github
        case .gitlab: ColorTheme.gitlab
        case .halloween: ColorTheme.halloween
        case .winter: ColorTheme.winter
        case .monochrome: ColorTheme.monochrome
        }
    }
}
