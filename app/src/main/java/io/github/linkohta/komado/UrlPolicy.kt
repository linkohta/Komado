package io.github.linkohta.komado

import android.net.Uri

/** アプリ内（メインフレーム）で表示してよい URL を決める */
object UrlPolicy {

    /** ランチャーから起動したときに開くページ */
    val HOME_URL = Site.YOUTUBE.homeUrl

    // YouTube へのログインで経由するページ（ニコニコのログイン画面 account.nicovideo.jp はサイトのドメインに含まれる）
    private val loginHosts = setOf(
        "accounts.google.com",
        "accounts.youtube.com",
        "consent.google.com",
        "consent.youtube.com",
    )
    private val googleHost = Regex("""^(www\.)?google\.[a-z.]+$""")
    private val googleAccountsHost = Regex("""^accounts\.google\.[a-z.]+$""")
    private val googleLoginPaths = listOf("/accounts", "/signin", "/sorry", "/ServiceLogin")

    private val videoId = Regex("""^[\w-]{11}$""")
    private val urlInText = Regex("""https?://\S+""")

    fun isAllowed(uri: Uri): Boolean {
        if (uri.scheme != "https" && uri.scheme != "http") return false
        val host = uri.host?.lowercase() ?: return false
        if (Site.of(host) != null) return true
        if (host in loginHosts || googleAccountsHost.matches(host)) return true
        val path = uri.path.orEmpty()
        return googleHost.matches(host) && googleLoginPaths.any { path.startsWith(it) }
    }

    /** YouTube の動画 ID（11 文字）。SponsorBlock に問い合わせる前の検証に使う */
    fun isValidVideoId(id: String) = videoId.matches(id)

    /** VIEW / SEND インテントで受け取った文字列から、アプリで開く URL を取り出す（YouTube・ニコニコ） */
    fun extractPlayableUrl(text: String): String? =
        urlInText.findAll(text).map { it.value }.firstNotNullOfOrNull(::toPlayableUrl)

    private fun toPlayableUrl(raw: String): String? {
        val uri = Uri.parse(raw)
        val host = uri.host?.lowercase() ?: return null
        if (Site.of(host) == null) return null
        if (host == "youtu.be") {
            val id = uri.pathSegments.firstOrNull()?.takeIf(::isValidVideoId) ?: return null
            val builder = Uri.parse("https://m.youtube.com/watch").buildUpon().appendQueryParameter("v", id)
            uri.getQueryParameter("t")?.let { builder.appendQueryParameter("t", it) }
            return builder.build().toString()
        }
        return uri.buildUpon().scheme("https").build().toString()
    }
}
