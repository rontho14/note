import NoteCore

/// View's page for the note on write: built off the main actor, then kept until write's text or title changes.
/// `WriteModel` owns it and tells it of each change.
struct PageCache {
    /// Which text and title on write the cache is for. It moves on with each change, so telling whether a page is still
    /// write's never reads the text.
    private var edition = PageEdition()
    private var build = Build.notStarted

    /// Write's text or title changed, so no page built or building before now is write's.
    mutating func sourceChanged() {
        edition = edition.next
    }

    /// What view draws while write holds `text`: the built page while it is for the current edition, and the text
    /// plain otherwise, so no page is ever drawn for other text or another title.
    func page(showing text: String) -> ViewPage {
        if case .built(let page, edition) = build { .built(page, edition) } else { .plain(text: text) }
    }

    /// Starts a build for the current edition unless one is done or running for it, and says which edition it started,
    /// for `finish(_:for:)` to keep the page under.
    mutating func startBuildingIfNeeded() -> BuildStart {
        switch build {
        case .building(edition), .built(_, edition):
            return .alreadyCurrent
        case .notStarted, .building, .built:
            build = .building(edition)
            return .started(edition)
        }
    }

    /// Keeps `page`, built for `edition`, while that build is still the one running. One built for an edition that
    /// has moved on since is dropped.
    mutating func finish(_ page: Page, for edition: PageEdition) {
        if case .building(edition) = build {
            build = .built(page, edition)
        }
    }

    enum BuildStart {
        /// A build for `PageEdition` started, and its page goes to `finish(_:for:)`.
        case started(PageEdition)
        /// A build for the current edition is already done or running.
        case alreadyCurrent
    }

    private enum Build {
        case notStarted
        case building(PageEdition)
        case built(Page, PageEdition)
    }
}

/// One version of write's text and title, as `PageCache` counts them.
struct PageEdition: Equatable {
    private var number = 0

    fileprivate var next: PageEdition {
        PageEdition(number: number + 1)
    }
}
