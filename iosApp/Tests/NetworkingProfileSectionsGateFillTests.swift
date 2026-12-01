//
//  NetworkingProfileSectionsGateFillTests.swift
//  PrairieNetworkingTests
//
//  Closes coverage gaps the 2026-11-30 upstream merge introduced in the thin
//  Networking host: profile section layout models and recipe gallery models
//  whose upstream suite ProfileHomeLayoutTests drives app view models, and
//  item-collections models.
//

import XCTest
import Foundation
@testable import Prairie

@MainActor
final class NetworkingProfileSectionsGateFillTests: XCTestCase {

    // MARK: - ProfileSectionsScope

    func testProfileSectionsScopeQueryItemsForHome() {
        XCTAssertEqual(ProfileSectionsScope.home.queryItems, ["scope": "home"])
    }

    func testProfileSectionsScopeQueryItemsForLibrary() {
        XCTAssertEqual(
            ProfileSectionsScope.library(42).queryItems,
            ["scope": "library", "library_id": "42"]
        )
    }

    // MARK: - APIv2ProfileSectionSetting

    func testAPIv2ProfileSectionSettingMemberwiseInitDefaults() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-1",
            sectionType: "continue_watching",
            title: "Keep Watching"
        )

        XCTAssertEqual(setting.id, "section-1")
        XCTAssertEqual(setting.sectionType, "continue_watching")
        XCTAssertEqual(setting.title, "Keep Watching")
        XCTAssertEqual(setting.defaultTitle, "")
        XCTAssertEqual(setting.featured, false)
        XCTAssertEqual(setting.itemLimit, 20)
        XCTAssertEqual(setting.hidden, false)
        XCTAssertEqual(setting.isCustom, false)
        XCTAssertEqual(setting.customized, false)
        XCTAssertEqual(setting.position, 0)
        XCTAssertNil(setting.config)
    }

    func testAPIv2ProfileSectionSettingMemberwiseInitExplicit() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-2",
            sectionType: "watchlist",
            title: "My Watchlist",
            defaultTitle: "Watchlist",
            featured: true,
            itemLimit: 12,
            hidden: true,
            isCustom: true,
            customized: true,
            position: 7,
            config: [
                "user_collection_id": SettingJSONValue.string("user-collection"),
                "library_collection_id": SettingJSONValue.string("library-collection")
            ]
        )

        XCTAssertEqual(setting.id, "section-2")
        XCTAssertEqual(setting.sectionType, "watchlist")
        XCTAssertEqual(setting.title, "My Watchlist")
        XCTAssertEqual(setting.defaultTitle, "Watchlist")
        XCTAssertEqual(setting.featured, true)
        XCTAssertEqual(setting.itemLimit, 12)
        XCTAssertEqual(setting.hidden, true)
        XCTAssertEqual(setting.isCustom, true)
        XCTAssertEqual(setting.customized, true)
        XCTAssertEqual(setting.position, 7)
        XCTAssertEqual(setting.userCollectionId, "user-collection")
        XCTAssertEqual(setting.libraryCollectionId, "library-collection")
    }

    func testAPIv2ProfileSectionSettingDisplayTitleUsesTitleWhenPresent() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-1",
            sectionType: "continue_watching",
            title: "  Keep Watching  "
        )

        XCTAssertEqual(setting.displayTitle, "Keep Watching")
    }

    func testAPIv2ProfileSectionSettingDisplayTitleUsesDefaultTitleWhenTitleEmpty() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-1",
            sectionType: "continue_watching",
            title: "   \n\t ",
            defaultTitle: "  Default Title  "
        )

        XCTAssertEqual(setting.displayTitle, "Default Title")
    }

    func testAPIv2ProfileSectionSettingDisplayTitleFallsBackToSectionType() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-1",
            sectionType: "continue_watching",
            title: "",
            defaultTitle: ""
        )

        XCTAssertEqual(setting.displayTitle, "Continue Watching")
    }

    func testAPIv2ProfileSectionSettingUserCollectionIdPresent() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-1",
            sectionType: "collection",
            title: "Collection",
            config: ["user_collection_id": SettingJSONValue.string("user-collection")]
        )

        XCTAssertEqual(setting.userCollectionId, "user-collection")
    }

    func testAPIv2ProfileSectionSettingUserCollectionIdEmptyString() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-1",
            sectionType: "collection",
            title: "Collection",
            config: ["user_collection_id": SettingJSONValue.string("")]
        )

        XCTAssertNil(setting.userCollectionId)
    }

    func testAPIv2ProfileSectionSettingUserCollectionIdMissing() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-1",
            sectionType: "collection",
            title: "Collection",
            config: ["other": SettingJSONValue.int(1)]
        )

        XCTAssertNil(setting.userCollectionId)
    }

    func testAPIv2ProfileSectionSettingUserCollectionIdNonString() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-1",
            sectionType: "collection",
            title: "Collection",
            config: ["user_collection_id": SettingJSONValue.int(42)]
        )

        XCTAssertNil(setting.userCollectionId)
    }

    func testAPIv2ProfileSectionSettingLibraryCollectionIdPresent() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-1",
            sectionType: "collection",
            title: "Collection",
            config: ["library_collection_id": SettingJSONValue.string("library-collection")]
        )

        XCTAssertEqual(setting.libraryCollectionId, "library-collection")
    }

    func testAPIv2ProfileSectionSettingLibraryCollectionIdEmptyString() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-1",
            sectionType: "collection",
            title: "Collection",
            config: ["library_collection_id": SettingJSONValue.string("")]
        )

        XCTAssertNil(setting.libraryCollectionId)
    }

    func testAPIv2ProfileSectionSettingLibraryCollectionIdMissing() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-1",
            sectionType: "collection",
            title: "Collection",
            config: ["other": SettingJSONValue.int(1)]
        )

        XCTAssertNil(setting.libraryCollectionId)
    }

    func testAPIv2ProfileSectionSettingLibraryCollectionIdNonString() {
        let setting = APIv2ProfileSectionSetting(
            id: "section-1",
            sectionType: "collection",
            title: "Collection",
            config: ["library_collection_id": SettingJSONValue.bool(true)]
        )

        XCTAssertNil(setting.libraryCollectionId)
    }

    func testAPIv2ProfileSectionSettingDecodeWithPlainJSONDecoder() throws {
        let json = #"""
        {
          "id": "section-1",
          "section_type": "continue_watching",
          "title": "  Keep Watching  ",
          "default_title": "Default",
          "featured": true,
          "item_limit": 12,
          "hidden": false,
          "is_custom": false,
          "customized": true,
          "position": 3,
          "config": {
            "user_collection_id": "user-collection",
            "library_collection_id": "library-collection",
            "other": 42
          }
        }
        """#

        let decoded = try JSONDecoder().decode(APIv2ProfileSectionSetting.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.id, "section-1")
        XCTAssertEqual(decoded.sectionType, "continue_watching")
        XCTAssertEqual(decoded.title, "  Keep Watching  ")
        XCTAssertEqual(decoded.defaultTitle, "Default")
        XCTAssertEqual(decoded.featured, true)
        XCTAssertEqual(decoded.itemLimit, 12)
        XCTAssertEqual(decoded.hidden, false)
        XCTAssertEqual(decoded.isCustom, false)
        XCTAssertEqual(decoded.customized, true)
        XCTAssertEqual(decoded.position, 3)
        XCTAssertEqual(decoded.displayTitle, "Keep Watching")
        XCTAssertEqual(decoded.userCollectionId, "user-collection")
        XCTAssertEqual(decoded.libraryCollectionId, "library-collection")
    }

    func testAPIv2ProfileSectionSettingDecodeWithoutConfig() throws {
        let json = #"""
        {
          "id": "section-2",
          "section_type": "favorites",
          "title": "",
          "default_title": "",
          "featured": false,
          "item_limit": 20,
          "hidden": true,
          "is_custom": true,
          "customized": false,
          "position": 0
        }
        """#

        let decoded = try JSONDecoder().decode(APIv2ProfileSectionSetting.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.id, "section-2")
        XCTAssertEqual(decoded.sectionType, "favorites")
        XCTAssertEqual(decoded.title, "")
        XCTAssertEqual(decoded.defaultTitle, "")
        XCTAssertEqual(decoded.featured, false)
        XCTAssertEqual(decoded.itemLimit, 20)
        XCTAssertEqual(decoded.hidden, true)
        XCTAssertEqual(decoded.isCustom, true)
        XCTAssertEqual(decoded.customized, false)
        XCTAssertEqual(decoded.position, 0)
        XCTAssertNil(decoded.config)
        XCTAssertNil(decoded.userCollectionId)
        XCTAssertNil(decoded.libraryCollectionId)
        XCTAssertEqual(decoded.displayTitle, "Favorites")
    }

    // MARK: - APIv2SectionOverride

    func testAPIv2SectionOverrideMemberwiseInit() {
        let override = APIv2SectionOverride(
            id: "override-1",
            sectionId: "section-1",
            position: 2,
            hidden: true,
            removed: false,
            sectionType: "continue_watching",
            title: "Keep Watching",
            featured: true,
            itemLimit: 12,
            isUserAdded: true,
            userSectionType: "user_collection",
            userTitle: "My Collection",
            config: ["user_collection_id": SettingJSONValue.string("user-collection")],
            userConfig: ["library_collection_id": SettingJSONValue.string("library-collection")]
        )

        XCTAssertEqual(override.id, "override-1")
        XCTAssertEqual(override.sectionId, "section-1")
        XCTAssertEqual(override.position, 2)
        XCTAssertEqual(override.hidden, true)
        XCTAssertEqual(override.removed, false)
        XCTAssertEqual(override.sectionType, "continue_watching")
        XCTAssertEqual(override.title, "Keep Watching")
        XCTAssertEqual(override.featured, true)
        XCTAssertEqual(override.itemLimit, 12)
        XCTAssertEqual(override.isUserAdded, true)
        XCTAssertEqual(override.userSectionType, "user_collection")
        XCTAssertEqual(override.userTitle, "My Collection")
        XCTAssertEqual(override.config, ["user_collection_id": SettingJSONValue.string("user-collection")])
        XCTAssertEqual(override.userConfig, ["library_collection_id": SettingJSONValue.string("library-collection")])
    }

    func testAPIv2SectionOverrideDecodeWithAllOptionalKeys() throws {
        let json = #"""
        {
          "id": "override-1",
          "section_id": "section-1",
          "position": 2,
          "hidden": true,
          "removed": false,
          "section_type": "continue_watching",
          "title": "Keep Watching",
          "featured": true,
          "item_limit": 12,
          "is_user_added": true,
          "user_section_type": "user_collection",
          "user_title": "My Collection",
          "config": {
            "user_collection_id": "user-collection"
          },
          "user_config": {
            "library_collection_id": "library-collection"
          }
        }
        """#

        let decoded = try JSONDecoder().decode(APIv2SectionOverride.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.id, "override-1")
        XCTAssertEqual(decoded.sectionId, "section-1")
        XCTAssertEqual(decoded.position, 2)
        XCTAssertEqual(decoded.hidden, true)
        XCTAssertEqual(decoded.removed, false)
        XCTAssertEqual(decoded.sectionType, "continue_watching")
        XCTAssertEqual(decoded.title, "Keep Watching")
        XCTAssertEqual(decoded.featured, true)
        XCTAssertEqual(decoded.itemLimit, 12)
        XCTAssertEqual(decoded.isUserAdded, true)
        XCTAssertEqual(decoded.userSectionType, "user_collection")
        XCTAssertEqual(decoded.userTitle, "My Collection")
        XCTAssertEqual(decoded.config, ["user_collection_id": SettingJSONValue.string("user-collection")])
        XCTAssertEqual(decoded.userConfig, ["library_collection_id": SettingJSONValue.string("library-collection")])
    }

    func testAPIv2SectionOverrideDecodeWithoutOptionalKeys() throws {
        let json = #"""
        {
          "id": "override-2",
          "section_id": "section-2",
          "hidden": false,
          "removed": true,
          "section_type": "favorites",
          "title": "Favorites",
          "is_user_added": false,
          "user_section_type": "",
          "user_title": ""
        }
        """#

        let decoded = try JSONDecoder().decode(APIv2SectionOverride.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.id, "override-2")
        XCTAssertEqual(decoded.sectionId, "section-2")
        XCTAssertNil(decoded.position)
        XCTAssertEqual(decoded.hidden, false)
        XCTAssertEqual(decoded.removed, true)
        XCTAssertEqual(decoded.sectionType, "favorites")
        XCTAssertEqual(decoded.title, "Favorites")
        XCTAssertNil(decoded.featured)
        XCTAssertNil(decoded.itemLimit)
        XCTAssertEqual(decoded.isUserAdded, false)
        XCTAssertEqual(decoded.userSectionType, "")
        XCTAssertEqual(decoded.userTitle, "")
        XCTAssertNil(decoded.config)
        XCTAssertNil(decoded.userConfig)
    }

    func testAPIv2SectionOverrideEncodeDecodeRoundTrip() throws {
        let original = APIv2SectionOverride(
            id: "override-3",
            sectionId: "section-3",
            position: 5,
            hidden: true,
            removed: false,
            sectionType: "watchlist",
            title: "My Watchlist",
            featured: false,
            itemLimit: 8,
            isUserAdded: true,
            userSectionType: "user_collection",
            userTitle: "Favorites",
            config: ["user_collection_id": SettingJSONValue.string("user-collection")],
            userConfig: ["library_collection_id": SettingJSONValue.string("library-collection")]
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(APIv2SectionOverride.self, from: encoded)

        XCTAssertEqual(decoded, original)
    }

    func testAPIv2SectionOverrideEncodeDecodeRoundTripWithNilOptionalKeys() throws {
        let original = APIv2SectionOverride(
            id: "override-4",
            sectionId: "section-4",
            position: nil,
            hidden: false,
            removed: false,
            sectionType: "random",
            title: "Random",
            featured: nil,
            itemLimit: nil,
            isUserAdded: false,
            userSectionType: "",
            userTitle: "",
            config: nil,
            userConfig: nil
        )

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(APIv2SectionOverride.self, from: encoded)

        XCTAssertEqual(decoded, original)
    }

    // MARK: - APIv2RecipePreset

    func testAPIv2RecipePresetMemberwiseInit() {
        let preset = APIv2RecipePreset(
            key: "continue_watching",
            displayName: "Continue Watching",
            icon: "play.circle.fill",
            descriptionShort: "Pick up movies and episodes where you left off.",
            descriptionLong: "Long description",
            defaultParams: ["limit": SettingJSONValue.int(20)]
        )

        XCTAssertEqual(preset.key, "continue_watching")
        XCTAssertEqual(preset.displayName, "Continue Watching")
        XCTAssertEqual(preset.icon, "play.circle.fill")
        XCTAssertEqual(preset.descriptionShort, "Pick up movies and episodes where you left off.")
        XCTAssertEqual(preset.descriptionLong, "Long description")
        XCTAssertEqual(preset.defaultParams, ["limit": SettingJSONValue.int(20)])
        XCTAssertEqual(preset.id, "continue_watching")
    }

    func testAPIv2RecipePresetDecodeWithAllKeys() throws {
        let json = #"""
        {
          "key": "continue_watching",
          "display_name": "Continue Watching",
          "icon": "play.circle.fill",
          "description_short": "Pick up movies and episodes where you left off.",
          "description_long": "Long description",
          "default_params": {
            "limit": 20,
            "enabled": true
          }
        }
        """#

        let decoded = try JSONDecoder().decode(APIv2RecipePreset.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.key, "continue_watching")
        XCTAssertEqual(decoded.displayName, "Continue Watching")
        XCTAssertEqual(decoded.icon, "play.circle.fill")
        XCTAssertEqual(decoded.descriptionShort, "Pick up movies and episodes where you left off.")
        XCTAssertEqual(decoded.descriptionLong, "Long description")
        XCTAssertEqual(decoded.defaultParams, [
            "limit": SettingJSONValue.int(20),
            "enabled": SettingJSONValue.bool(true)
        ])
        XCTAssertEqual(decoded.id, "continue_watching")
    }

    func testAPIv2RecipePresetDecodeWithOptionalKeysMissing() throws {
        let json = #"""
        {
          "key": "watchlist",
          "display_name": "My Watchlist"
        }
        """#

        let decoded = try JSONDecoder().decode(APIv2RecipePreset.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.key, "watchlist")
        XCTAssertEqual(decoded.displayName, "My Watchlist")
        XCTAssertEqual(decoded.icon, "")
        XCTAssertEqual(decoded.descriptionShort, "")
        XCTAssertEqual(decoded.descriptionLong, "")
        XCTAssertEqual(decoded.defaultParams, [:])
        XCTAssertEqual(decoded.id, "watchlist")
    }

    // MARK: - APIv2RecipeDefinition

    func testAPIv2RecipeDefinitionMemberwiseInit() {
        let definition = APIv2RecipeDefinition(
            type: "continue_watching",
            category: "keep_watching",
            presets: [
                APIv2RecipePreset(
                    key: "continue_watching",
                    displayName: "Continue Watching",
                    icon: "play.circle.fill",
                    descriptionShort: "Pick up movies and episodes where you left off."
                )
            ],
            avoidDuplicates: true,
            supportsRotation: true,
            adminOnly: true
        )

        XCTAssertEqual(definition.type, "continue_watching")
        XCTAssertEqual(definition.category, "keep_watching")
        XCTAssertEqual(definition.presets.count, 1)
        XCTAssertEqual(definition.avoidDuplicates, true)
        XCTAssertEqual(definition.supportsRotation, true)
        XCTAssertEqual(definition.adminOnly, true)
        XCTAssertEqual(definition.id, "continue_watching")
    }

    func testAPIv2RecipeDefinitionDecodeWithAllKeys() throws {
        let json = #"""
        {
          "type": "continue_watching",
          "category": "keep_watching",
          "presets": [
            {
              "key": "continue_watching",
              "display_name": "Continue Watching",
              "icon": "play.circle.fill",
              "description_short": "Pick up movies and episodes where you left off.",
              "description_long": "Long description",
              "default_params": {
                "limit": 20
              }
            }
          ],
          "avoid_duplicates": true,
          "supports_rotation": true,
          "admin_only": true
        }
        """#

        let decoded = try JSONDecoder().decode(APIv2RecipeDefinition.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.type, "continue_watching")
        XCTAssertEqual(decoded.category, "keep_watching")
        XCTAssertEqual(decoded.presets.count, 1)
        XCTAssertEqual(decoded.presets.first?.key, "continue_watching")
        XCTAssertEqual(decoded.avoidDuplicates, true)
        XCTAssertEqual(decoded.supportsRotation, true)
        XCTAssertEqual(decoded.adminOnly, true)
        XCTAssertEqual(decoded.id, "continue_watching")
    }

    func testAPIv2RecipeDefinitionDecodeWithOptionalKeysMissing() throws {
        let json = #"""
        {
          "type": "watchlist",
          "category": "keep_watching"
        }
        """#

        let decoded = try JSONDecoder().decode(APIv2RecipeDefinition.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.type, "watchlist")
        XCTAssertEqual(decoded.category, "keep_watching")
        XCTAssertEqual(decoded.presets, [])
        XCTAssertEqual(decoded.avoidDuplicates, false)
        XCTAssertEqual(decoded.supportsRotation, false)
        XCTAssertEqual(decoded.adminOnly, false)
        XCTAssertEqual(decoded.id, "watchlist")
    }

    // MARK: - APIv2RecipeCategory

    func testAPIv2RecipeCategoryId() throws {
        let json = #"""
        {
          "category": "keep_watching",
          "recipes": [
            {
              "type": "continue_watching",
              "category": "keep_watching"
            }
          ]
        }
        """#

        let decoded = try JSONDecoder().decode(APIv2RecipeCategory.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.category, "keep_watching")
        XCTAssertEqual(decoded.recipes.count, 1)
        XCTAssertEqual(decoded.id, "keep_watching")
    }

    // MARK: - APIv2RecipeCatalog

    func testAPIv2RecipeCatalogDecode() throws {
        let json = #"""
        {
          "categories": [
            {
              "category": "keep_watching",
              "recipes": [
                {
                  "type": "continue_watching",
                  "category": "keep_watching",
                  "presets": [
                    {
                      "key": "continue_watching",
                      "display_name": "Continue Watching",
                      "icon": "play.circle.fill",
                      "description_short": "Pick up movies and episodes where you left off."
                    }
                  ]
                }
              ]
            }
          ]
        }
        """#

        let decoded = try JSONDecoder().decode(APIv2RecipeCatalog.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.categories.count, 1)
        XCTAssertEqual(decoded.categories.first?.category, "keep_watching")
        XCTAssertEqual(decoded.categories.first?.recipes.first?.type, "continue_watching")
    }

    func testAPIv2RecipeCatalogCuratedFallback() {
        let fallback = APIv2RecipeCatalog.curatedFallback

        XCTAssertEqual(fallback.categories.count, 4)
        XCTAssertEqual(fallback.categories.first?.category, "keep_watching")
        XCTAssertEqual(fallback.categories.first?.recipes.first?.type, "continue_watching")
        XCTAssertEqual(fallback.categories.first?.recipes.first?.presets.first?.icon, "play.circle.fill")
    }

    // MARK: - SectionRecipePresentation.symbol

    func testSectionRecipePresentationSymbolForEveryKnownCase() {
        let known: [(String, String)] = [
            ("continue_watching", "play.circle.fill"),
            ("in_progress", "play.circle.fill"),
            ("next_up", "forward.end.fill"),
            ("next_in_series", "books.vertical.fill"),
            ("watchlist", "bookmark.fill"),
            ("favorites", "heart.fill"),
            ("recently_added", "sparkles"),
            ("recently_released", "calendar"),
            ("new_to_library", "calendar.badge.plus"),
            ("returning_shows", "arrow.clockwise.circle.fill"),
            ("trending_on_server", "chart.line.uptrend.xyaxis"),
            ("trending", "chart.line.uptrend.xyaxis"),
            ("most_watched", "chart.bar.fill"),
            ("popular", "chart.bar.fill"),
            ("trending_discover", "flame.fill"),
            ("tmdb_trending", "flame.fill"),
            ("profile_activity_feed", "person.2.fill"),
            ("recommended_for_you", "wand.and.stars"),
            ("for_you", "wand.and.stars"),
            ("because_you_watched", "sparkles.tv"),
            ("similar_users_liked", "person.2.wave.2.fill"),
            ("taste_match", "star.circle.fill"),
            ("mood_collection", "theatermasks.fill"),
            ("mood", "theatermasks.fill"),
            ("seasonal_themed", "leaf.fill"),
            ("seasonal", "leaf.fill"),
            ("seasonal_picks", "leaf.fill"),
            ("editorial_spotlight", "film.stack.fill"),
            ("format_showcase", "4k.tv.fill"),
            ("hidden_gems", "diamond.fill"),
            ("critically_acclaimed", "trophy.fill"),
            ("forgotten_favorites", "clock.arrow.circlepath"),
            ("genre_roulette", "dice.fill"),
            ("random", "shuffle"),
            ("short_watches", "timer"),
            ("anniversaries", "gift.fill"),
            ("collection", "square.stack.fill"),
            ("user_collection", "square.stack.fill"),
            ("library_collection", "square.stack.fill"),
            ("collection_posters", "square.grid.2x2.fill"),
            ("genre", "tag.fill")
        ]

        for (sectionType, expectedSymbol) in known {
            XCTAssertEqual(
                SectionRecipePresentation.symbol(for: sectionType),
                expectedSymbol,
                "symbol(for: \(sectionType))"
            )
        }
    }

    func testSectionRecipePresentationSymbolForUnknownValue() {
        let symbol = SectionRecipePresentation.symbol(for: "not_a_known_section_type")

        XCTAssertFalse(symbol.isEmpty)
        XCTAssertEqual(symbol, "rectangle.stack.fill")
    }

    // MARK: - SectionRecipePresentation.categoryTitle

    func testSectionRecipePresentationCategoryTitleForEveryKnownCase() {
        let knownCategories = [
            "keep_watching",
            "personal",
            "watch_activity",
            "whats_new",
            "library_staples",
            "new",
            "fresh",
            "popular",
            "trending",
            "community",
            "social",
            "for_you",
            "personalized",
            "recommendations",
            "moods",
            "mood",
            "discovery",
            "curated",
            "seasonal",
            "editorial",
            "hand_picked"
        ]

        for category in knownCategories {
            let title = SectionRecipePresentation.categoryTitle(for: category, locale: Locale.current)
            XCTAssertFalse(title.isEmpty, "categoryTitle(for: \(category))")
        }
    }

    func testSectionRecipePresentationCategoryTitleForUnknownValue() {
        let title = SectionRecipePresentation.categoryTitle(for: "not_a_known_category", locale: Locale.current)

        XCTAssertFalse(title.isEmpty)
        XCTAssertEqual(title, "Not A Known Category")
    }

    // MARK: - CatalogItemCollections

    func testCatalogItemCollectionsDecodeWithPreviewItemsAndJunkElement() throws {
        let json = #"""
        {
          "items": [
            {
              "id": "01J9Z8C3W4R5T6Y7U8I9O0P1Q2",
              "source": "library",
              "title": "Crime classics",
              "poster_url": "/p",
              "poster_is_collage": false,
              "item_count": 24,
              "library_id": "1"
            },
            42,
            {
              "id": "c1",
              "source": "user",
              "title": "Favorites",
              "poster_url": "/c",
              "poster_is_collage": true,
              "item_count": 7,
              "creator_profile_id": "p-owner"
            }
          ],
          "preview_items": [
            {
              "content_id": "movie:harbor-lights-2019",
              "type": "movie",
              "title": "Harbor Lights",
              "year": 2019,
              "genres": [],
              "keywords": [],
              "status": "",
              "poster_url": "/x"
            }
          ]
        }
        """#

        let decoded = try HTTPClient.makeJSONDecoder().decode(CatalogItemCollections.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.cards.count, 2)
        XCTAssertEqual(decoded.preview.count, 1)
    }

    func testCatalogItemCollectionsDecodeWithoutPreviewItems() throws {
        let json = #"""
        {
          "items": [
            {
              "id": "01J9Z8C3W4R5T6Y7U8I9O0P1Q2",
              "source": "library",
              "title": "Crime classics",
              "poster_url": "/p",
              "poster_is_collage": false,
              "item_count": 24,
              "library_id": "1"
            },
            42
          ]
        }
        """#

        let decoded = try HTTPClient.makeJSONDecoder().decode(CatalogItemCollections.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.cards.count, 1)
        XCTAssertEqual(decoded.preview.count, 0)
    }

    func testCatalogItemCollectionsMemberwiseInit() throws {
        let cardJSON = #"""
        {
          "id": "01J9Z8C3W4R5T6Y7U8I9O0P1Q2",
          "source": "library",
          "title": "Crime classics",
          "poster_url": "/p",
          "poster_is_collage": false,
          "item_count": 24,
          "library_id": "1"
        }
        """#

        let previewJSON = #"""
        {
          "content_id": "movie:harbor-lights-2019",
          "type": "movie",
          "title": "Harbor Lights",
          "year": 2019,
          "genres": [],
          "keywords": [],
          "status": "",
          "poster_url": "/x"
        }
        """#

        let decoder = HTTPClient.makeJSONDecoder()
        let card = try decoder.decode(SectionCollectionCard.self, from: Data(cardJSON.utf8))
        let preview = try decoder.decode(BrowseItem.self, from: Data(previewJSON.utf8))

        let collections = CatalogItemCollections(cards: [card], preview: [preview])

        XCTAssertEqual(collections.cards.count, 1)
        XCTAssertEqual(collections.preview.count, 1)
    }

    // MARK: - ItemCollectionsRowContent

    func testItemCollectionsRowContentNilInput() {
        XCTAssertNil(ItemCollectionsRowContent(nil))
    }

    func testItemCollectionsRowContentEmptyCards() throws {
        let read = CatalogItemCollections(cards: [], preview: [])
        XCTAssertNil(ItemCollectionsRowContent(read))
    }

    func testItemCollectionsRowContentOneCardWithPreviewCapsTitles() throws {
        let cardJSON = #"""
        {
          "id": "01J9Z8C3W4R5T6Y7U8I9O0P1Q2",
          "source": "library",
          "title": "Crime classics",
          "poster_url": "/p",
          "poster_is_collage": false,
          "item_count": 24,
          "library_id": "1"
        }
        """#

        let previewJSON = #"""
        {
          "content_id": "movie:harbor-lights-2019",
          "type": "movie",
          "title": "Harbor Lights",
          "year": 2019,
          "genres": [],
          "keywords": [],
          "status": "",
          "poster_url": "/x"
        }
        """#

        let decoder = HTTPClient.makeJSONDecoder()
        let card = try decoder.decode(SectionCollectionCard.self, from: Data(cardJSON.utf8))
        let preview = try decoder.decode(BrowseItem.self, from: Data(previewJSON.utf8))

        let read = CatalogItemCollections(
            cards: [card],
            preview: Array(repeating: preview, count: 8)
        )

        let content = ItemCollectionsRowContent(read)

        switch try XCTUnwrap(content) {
        case .titles(let collection, let items):
            XCTAssertEqual(collection, card)
            XCTAssertEqual(items.count, ItemCollectionsRowContent.maxTitles)
        case .collections:
            XCTFail("Expected .titles for one card with preview")
        }
    }

    func testItemCollectionsRowContentOneCardWithoutPreviewUsesCollections() throws {
        let cardJSON = #"""
        {
          "id": "01J9Z8C3W4R5T6Y7U8I9O0P1Q2",
          "source": "library",
          "title": "Crime classics",
          "poster_url": "/p",
          "poster_is_collage": false,
          "item_count": 24,
          "library_id": "1"
        }
        """#

        let decoder = HTTPClient.makeJSONDecoder()
        let card = try decoder.decode(SectionCollectionCard.self, from: Data(cardJSON.utf8))

        let read = CatalogItemCollections(cards: [card], preview: [])
        let content = ItemCollectionsRowContent(read)

        switch try XCTUnwrap(content) {
        case .titles:
            XCTFail("Expected .collections when preview is empty")
        case .collections(let cards):
            XCTAssertEqual(cards.count, 1)
            XCTAssertEqual(cards.first, card)
        }
    }

    func testItemCollectionsRowContentTwoCardsUsesCollections() throws {
        let decoder = HTTPClient.makeJSONDecoder()
        let first = try decoder.decode(SectionCollectionCard.self, from: Data(#"""
        {"id": "a", "source": "library", "title": "Crime classics", "poster_url": "/p", "poster_is_collage": false, "item_count": 24, "library_id": "1"}
        """#.utf8))
        let second = try decoder.decode(SectionCollectionCard.self, from: Data(#"""
        {"id": "b", "source": "library", "title": "Westerns", "poster_url": "/w", "poster_is_collage": false, "item_count": 9, "library_id": "1"}
        """#.utf8))
        let preview = try decoder.decode(BrowseItem.self, from: Data(#"""
        {"content_id": "movie:harbor-lights-2019", "type": "movie", "title": "Harbor Lights", "year": 2019, "genres": [], "keywords": [], "status": "", "poster_url": "/x"}
        """#.utf8))

        let read = CatalogItemCollections(cards: [first, second], preview: [preview])

        switch try XCTUnwrap(ItemCollectionsRowContent(read)) {
        case .titles:
            XCTFail("Expected .collections for two cards")
        case .collections(let cards):
            XCTAssertEqual(cards, [first, second])
        }
    }
}
