package io.github.linkohta.komado

/**
 * アプリ内で表示する動画サイト。サイトごとのドメイン・注入先オリジン・要素非表示ルールの対象をまとめる。
 *
 * ページ側（web/src/site.ts）にも同じ区別があり、メッセージの `site` フィールドの値（[id]）を揃える。
 */
enum class Site(
    val id: String,
    val homeUrl: String,
    /** メインフレームで表示してよいドメイン（サブドメインを含む） */
    val domains: List<String>,
    /** document-start スクリプトと JS ブリッジを有効にするオリジン */
    val originRules: Set<String>,
    /** フィルターリストの要素非表示ルール（`domain##selector`）をこのサイトに効かせるドメイン */
    val cosmeticDomains: Set<String>,
) {
    YOUTUBE(
        id = "youtube",
        homeUrl = "https://m.youtube.com/",
        domains = listOf("youtube.com", "youtu.be", "youtube-nocookie.com"),
        originRules = setOf("https://youtube.com", "https://*.youtube.com"),
        cosmeticDomains = setOf("youtube.com", "m.youtube.com", "www.youtube.com"),
    ),

    /** ニコニコ動画とニコニコ生放送（live.nicovideo.jp）。nico.ms は短縮 URL */
    NICONICO(
        id = "niconico",
        homeUrl = "https://sp.nicovideo.jp/",
        domains = listOf("nicovideo.jp", "nico.ms"),
        originRules = setOf("https://nicovideo.jp", "https://*.nicovideo.jp"),
        cosmeticDomains = setOf(
            "nicovideo.jp", "www.nicovideo.jp", "sp.nicovideo.jp",
            "live.nicovideo.jp", "sp.live.nicovideo.jp",
        ),
    ),
    ;

    fun owns(host: String): Boolean = domains.any { host == it || host.endsWith(".$it") }

    companion object {
        /** スクリプトとブリッジを有効にする全サイトのオリジン */
        val ALL_ORIGIN_RULES: Set<String> = entries.flatMapTo(LinkedHashSet()) { it.originRules }

        fun of(host: String?): Site? {
            val h = host?.lowercase() ?: return null
            return entries.firstOrNull { it.owns(h) }
        }

        fun fromId(id: String?): Site? = entries.firstOrNull { it.id == id }
    }
}
