import Foundation

/// A token in the hero facts row. `.text` joins with middle dots; `.chip` is a quality pill, and `.community` shows the community rating.
enum DetailHeroFactToken: Hashable {
    case text(String)
    case chip(String)
    case community(String)
}

extension DetailHeroFactToken: ExpressibleByStringLiteral {
    init(stringLiteral value: String) { self = .text(value) }
}

/// Builds the eyebrow, source, facts and credit strings the detail heroes
/// show (`PhoneDetailHero` on iPhone, iPad and Mac, `TVDetailHero` on Apple
/// TV) from an `ItemDetail`, so the platforms share one set of editorial
/// rules.
enum DetailHeroMetadata {

    // MARK: - Source row

    /// An episode's season and episode, then (unless `includesEpisodeGenre`
    /// is off, as on Apple TV, whose hero has less room) its lead genre; a
    /// movie's first two genres.
    static func movieSourceTokens(
        from detail: ItemDetail,
        includesEpisodeGenre: Bool = true,
        locale: Locale = AppLanguage.displayedLocale
    ) -> [String] {
        if detail.type == "episode" {
            var tokens: [String] = []
            if let label = episodeNumberLabel(from: detail, locale: locale) { tokens.append(label) }
            if includesEpisodeGenre, let genre = detail.genres?.first {
                tokens.append(genre)
            }
            return tokens
        }
        if let genres = detail.genres, !genres.isEmpty {
            return [genres.prefix(2).joined(separator: ", ")]
        }
        return []
    }

    static func seriesSourceTokens(from detail: ItemDetail) -> [String] {
        if let genres = detail.genres, !genres.isEmpty {
            return [genres.prefix(2).joined(separator: ", ")]
        }
        return []
    }

    static func contentRatingChip(from detail: ItemDetail) -> String? {
        guard let rating = detail.contentRating?
            .trimmingCharacters(in: .whitespaces), !rating.isEmpty
        else { return nil }
        return rating
    }

    // MARK: - Facts row

    static func movieFactsLine(from detail: ItemDetail, version selectedVersion: FileVersion? = nil) -> [DetailHeroFactToken] {
        var tokens: [DetailHeroFactToken] = []
        if detail.type == "episode",
           let airDate = DetailDateFormatting.abbreviatedDate(detail.airDate) {
            tokens.append(.text(airDate))
        } else if let year = detail.year, year > 0 {
            tokens.append(.text(LocaleFormat.integer(year)))
        }
        let runtime = SelectedMediaRuntime.minutes(detail: detail, selectedVersion: selectedVersion)
        if let runtimeText = MediaTextFormatting.runtime(minutes: runtime) {
            tokens.append(.text(runtimeText))
        }
        if let community = detail.communityRating {
            tokens.append(.community(community.label))
        }
        tokens.append(contentsOf: qualityTokens(from: detail, version: selectedVersion))
        return tokens
    }

    /// `seasons` is the season list the page loaded from the library; the
    /// count stays off the line until it arrives.
    static func seriesFactsLine(
        from detail: ItemDetail,
        seasons: [Season],
        locale: Locale = AppLanguage.displayedLocale
    ) -> [DetailHeroFactToken] {
        var tokens: [DetailHeroFactToken] = []
        if let year = detail.year, year > 0 { tokens.append(.text(LocaleFormat.integer(year, locale: locale))) }
        let count = seasons.librarySeasonCount
        if count > 0 {
            tokens.append(.text(AppLanguage.string(.catalogSeasons(count), locale: locale)))
        }
        if let community = detail.communityRating {
            tokens.append(.community(community.label))
        }
        tokens.append(contentsOf: qualityTokens(from: detail))
        return tokens
    }

    /// A series page's focused episode: its air date and the runtime of the
    /// selected version, once the episode's playback detail has loaded.
    static func seriesEpisodeFactsLine(
        episode: EpisodeListItem,
        playbackDetail: ItemDetail?,
        selectedVersion: FileVersion?
    ) -> [DetailHeroFactToken] {
        var tokens: [DetailHeroFactToken] = []
        if let airDate = DetailDateFormatting.abbreviatedDate(episode.airDate) {
            tokens.append(.text(airDate))
        }
        let runtime = playbackDetail.flatMap {
            SelectedMediaRuntime.minutes(detail: $0, selectedVersion: selectedVersion)
        } ?? episode.runtime
        if let runtimeText = MediaTextFormatting.runtime(minutes: runtime) {
            tokens.append(.text(runtimeText))
        }
        return tokens
    }

    // MARK: - Eyebrow

    static func eyebrow(
        from detail: ItemDetail,
        locale: Locale = AppLanguage.displayedLocale
    ) -> String? {
        if detail.type == "episode" {
            if let seriesTitle = detail.seriesTitle?
                .trimmingCharacters(in: .whitespaces), !seriesTitle.isEmpty {
                return seriesTitle
            }
        }
        // A series' airing state is `show_status`; `status` is the catalog
        // item's own state and is usually empty for series.
        if detail.type == "series",
           let status = [detail.showStatus, detail.status]
            .compactMap({ $0?.trimmingCharacters(in: .whitespaces) })
            .first(where: { !$0.isEmpty }) {
            switch status.lowercased() {
            case "continuing", "returning series", "returning":
                return AppLanguage.string(.detailSeriesStatusContinuing, locale: locale)
            case "ended":
                return AppLanguage.string(.detailSeriesStatusEnded, locale: locale)
            case "in production":
                return AppLanguage.string(.detailSeriesStatusInProduction, locale: locale)
            default: break
            }
        }
        return nil
    }

    // MARK: - Credits

    /// "Directed by" for a movie, "Starring" for the rest. An episode's
    /// cast shows only with `includesEpisodeCast` (Apple TV); the iPhone
    /// page leaves it to the Cast rail.
    static func creditText(
        from detail: ItemDetail,
        includesEpisodeCast: Bool = false,
        locale: Locale = AppLanguage.displayedLocale
    ) -> String? {
        if detail.type == "movie" {
            let directors = detail.crew?
                .filter { $0.job?.caseInsensitiveCompare("Director") == .orderedSame }
                .map(\.name) ?? []
            guard !directors.isEmpty else { return nil }
            return AppLanguage.string(.detailDirectedBy(directors.prefix(2).joined(separator: ", ")), locale: locale)
        }
        if PrairieMediaType.isEpisode(detail.type), !includesEpisodeCast { return nil }
        guard let cast = detail.cast, !cast.isEmpty else { return nil }
        return AppLanguage.string(.detailStarring(cast.prefix(3).map(\.name).joined(separator: ", ")), locale: locale)
    }

    // MARK: - Title parts

    /// Splits "Monarch: Legacy of Monsters" into ("Monarch", "Legacy of
    /// Monsters") so the hero can stack a heavier primary line over a
    /// lighter subtitle.
    static func splitTitle(_ raw: String) -> (primary: String, subtitle: String?) {
        let separators: [String] = [": ", " — ", " – ", " - "]
        for sep in separators {
            if let range = raw.range(of: sep) {
                let head = String(raw[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
                let tail = String(raw[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                if !head.isEmpty, !tail.isEmpty {
                    return (head, tail)
                }
            }
        }
        return (raw, nil)
    }

    // MARK: - Helpers

    private static func episodeNumberLabel(from detail: ItemDetail, locale: Locale) -> String? {
        // A date-labeled series (sports): the facts line shows the air date,
        // which replaces the synthetic season and episode numbers.
        if EpisodeLabel.isNamedByDate(labels: detail.episodeLabels, airDate: detail.airDate) {
            return nil
        }
        let seasonPart: String?
        if let season = detail.seasonNumber {
            seasonPart = AppLanguage.string(
                season == 0 ? .detailSpecials : .detailSeason(LocaleFormat.integer(season)),
                locale: locale
            )
        } else {
            seasonPart = nil
        }
        let episode = detail.episodeNumber.flatMap { n in n > 0 ? n : nil }

        switch (seasonPart, episode) {
        case let (.some(s), .some(e)): return AppLanguage.string(.detailEpisodeEyebrow(s, LocaleFormat.integer(e, locale: locale)), locale: locale)
        case let (.some(s), .none):    return s
        case let (.none, .some(e)):    return AppLanguage.string(.detailEpisode(LocaleFormat.integer(e, locale: locale)), locale: locale)
        case (.none, .none):           return nil
        }
    }

    // Prairie playback quality labels shared by phone and TV detail heroes.
        private static func qualityTokens(from detail: ItemDetail, version selectedVersion: FileVersion? = nil) -> [DetailHeroFactToken] {
            guard let version = selectedVersion ?? preferredVersion(from: detail) else { return [] }
            var tokens: [DetailHeroFactToken] = []
            if let res = resolutionLabel(version.resolution) { tokens.append(.chip(res)) }
            if version.hdr == true {
                tokens.append(.chip(dolbyVisionLabel(version: version) ?? "HDR")) // i18n-ignore: technical token
            }
            if let audio = primaryAudioLabel(version: version) { tokens.append(.chip(audio)) }
            if hasSubtitles(version: version) { tokens.append(.chip("CC")) } // i18n-ignore: closed-captions badge
            return tokens
        }

        private static func preferredVersion(from detail: ItemDetail) -> FileVersion? {
            guard let versions = detail.versions, !versions.isEmpty else { return nil }
            if let lastId = detail.userData?.lastFileId,
               let lastVersion = versions.first(where: { $0.fileId == lastId }) {
                return lastVersion
            }
            return versions.first
        }

        private static func resolutionLabel(_ raw: String?) -> String? {
            guard let raw = raw?.lowercased() else { return nil }
            if raw.contains("2160") || raw.contains("4k") { return "4K" } // i18n-ignore: technical token
            if raw.contains("1080") { return "HD" } // i18n-ignore: technical token
            if raw.contains("720") { return "HD" } // i18n-ignore: technical token
            if raw.contains("480") { return "SD" } // i18n-ignore: technical token
            return nil
        }

        private static func dolbyVisionLabel(version: FileVersion) -> String? {
            let videoTracks = version.videoTracks ?? []
            if videoTracks.contains(where: { ($0.dolbyVision ?? "").isEmpty == false }) {
                return "DOLBY VISION" // i18n-ignore: format brand name
            }
            return nil
        }

        private static func primaryAudioLabel(version: FileVersion) -> String? {
            let tracks = version.audioTracks ?? []
            let defaultTrack = tracks.first(where: { $0.isDefault == true }) ?? tracks.first
            guard let track = defaultTrack else { return nil }

            if let layout = track.channelLayout?.lowercased() {
                if layout.contains("atmos") { return "ATMOS" } // i18n-ignore: format brand name
                if layout.contains("7.1") { return "7.1" }
                if layout.contains("5.1") { return "5.1" }
                if layout.contains("stereo") || layout == "2.0" { return nil }
            }
            if let channels = track.channels {
                switch channels {
                case 8: return "7.1"
                case 6: return "5.1"
                default: return nil
                }
            }
            return nil
        }

        private static func hasSubtitles(version: FileVersion) -> Bool {
            !(version.subtitleTracks ?? []).isEmpty
        }
}
