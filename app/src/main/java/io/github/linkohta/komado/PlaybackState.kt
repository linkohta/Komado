package io.github.linkohta.komado

import org.json.JSONObject

/** WebView 内の <video> の状態。ページ側の web/src/playback.ts から送られてくる。 */
data class PlaybackState(
    /** 再生中のサイト。不明（未対応のページ）なら null */
    val site: Site? = null,
    /** サイト内の動画 ID（YouTube は 11 文字、ニコニコは sm9 / lv123 など） */
    val videoId: String? = null,
    val title: String = "",
    val artist: String = "",
    val artworkUrl: String? = null,
    val playing: Boolean = false,
    val positionMs: Long = 0,
    val durationMs: Long = 0,
    val videoWidth: Int = 0,
    val videoHeight: Int = 0,
    val hasNext: Boolean = false,
    val hasPrevious: Boolean = false,
) {
    companion object {
        fun fromJson(json: JSONObject) = PlaybackState(
            site = Site.fromId(json.optStringOrNull("site")),
            videoId = json.optStringOrNull("videoId"),
            title = json.optStringOrNull("title").orEmpty(),
            artist = json.optStringOrNull("artist").orEmpty(),
            artworkUrl = json.optStringOrNull("artwork")?.takeIf { it.startsWith("https://") },
            playing = json.optBoolean("playing"),
            positionMs = json.optLong("position"),
            durationMs = json.optLong("duration"),
            videoWidth = json.optInt("width"),
            videoHeight = json.optInt("height"),
            hasNext = json.optBoolean("hasNext"),
            hasPrevious = json.optBoolean("hasPrev"),
        )
    }
}

fun JSONObject.optStringOrNull(key: String): String? =
    if (isNull(key)) null else optString(key).ifEmpty { null }

sealed interface PlayerCommand {
    data object Play : PlayerCommand
    data object Pause : PlayerCommand
    data object Toggle : PlayerCommand
    data object Next : PlayerCommand
    data object Previous : PlayerCommand
    data class SeekBy(val seconds: Double) : PlayerCommand
    data class SeekTo(val seconds: Double) : PlayerCommand

    /** 再生を止めて通知（フォアグラウンドサービス）も閉じる */
    data object Stop : PlayerCommand
}
