import NoteCore

struct PageCache {
    private var edition = PageEdition()
    private var build = Build.notStarted

    mutating func sourceChanged() {
        edition = edition.next
    }

    func page(showing text: String) -> ViewPage {
        if case .built(let page, edition) = build { .built(page, edition) } else { .plain(text: text) }
    }

    mutating func startBuildingIfNeeded() -> BuildStart {
        switch build {
        case .building(edition), .built(_, edition):
            return .alreadyCurrent
        case .notStarted, .building, .built:
            build = .building(edition)
            return .started(edition)
        }
    }

    mutating func finish(_ page: Page, for edition: PageEdition) {
        if case .building(edition) = build {
            build = .built(page, edition)
        }
    }

    enum BuildStart {
        case started(PageEdition)
        case alreadyCurrent
    }

    private enum Build {
        case notStarted
        case building(PageEdition)
        case built(Page, PageEdition)
    }
}

struct PageEdition: Equatable {
    private var number = 0

    fileprivate var next: PageEdition {
        PageEdition(number: number + 1)
    }
}
