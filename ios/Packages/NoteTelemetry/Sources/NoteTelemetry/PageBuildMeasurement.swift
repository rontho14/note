/// Measures building a note's page for view as `page.build`, and logs `page.built` with its duration. It times the
/// build alone, which starts on every drag off write, not the flick until the page is on screen.
public enum PageBuildMeasurement {
    public static func measure<Page>(_ build: () -> Page) -> Page {
        let interval = Telemetry.begin(.pageBuild)
        let page = build()
        _ = interval.end()
        return page
    }
}
