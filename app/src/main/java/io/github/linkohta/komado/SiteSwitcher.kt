package io.github.linkohta.komado

import android.annotation.SuppressLint
import android.content.Context
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.view.Gravity
import android.view.MotionEvent
import android.view.ViewConfiguration
import android.widget.FrameLayout
import android.widget.ImageView
import androidx.core.content.edit
import androidx.core.view.isVisible
import kotlin.math.abs

/**
 * YouTube とニコニコを行き来するための浮かぶボタン。
 *
 * WebView は 1 枚のままにして（2 枚にするとバックグラウンド再生・通知・PiP を取り合うため）、
 * サイトごとに最後に見ていた URL を覚えておき、切り替えるとそのページを開き直す。
 * 覚えた URL はアプリを閉じても残す。ボタンはドラッグで動かせ、位置も覚える。
 */
class SiteSwitcher(
    private val context: Context,
    private val container: FrameLayout,
    private val load: (String) -> Unit,
) {
    private val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private var currentSite: Site? = null
    private var hiddenByPip = false

    private val button = ImageView(context).apply {
        val size = dp(BUTTON_SIZE_DP)
        background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(context.getColor(R.color.ic_launcher_background))
        }
        imageTintList = ColorStateList.valueOf(Color.WHITE)
        setPadding(dp(12), dp(12), dp(12), dp(12))
        alpha = BUTTON_ALPHA
        elevation = dp(6).toFloat()
        isVisible = false
        setOnClickListener { switchSite() }
        container.addView(
            this,
            FrameLayout.LayoutParams(size, size, Gravity.BOTTOM or Gravity.END).apply {
                // YouTube・ニコニコとも画面下にナビゲーションバーがあるので、その上に置く
                setMargins(0, 0, dp(16), dp(DEFAULT_BOTTOM_MARGIN_DP))
            },
        )
    }

    init {
        button.translationX = prefs.getFloat(KEY_X, 0f)
        button.translationY = prefs.getFloat(KEY_Y, 0f)
        enableDragging()
        // 回転などで画面が狭くなっても、ボタンが画面外に出ないようにする
        container.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ -> clampIntoContainer() }
    }

    /** ページを表示するたびに呼ぶ（SPA の画面遷移を含む）。サイトごとに最後の URL を覚える */
    fun onPageVisited(url: String?) {
        val host = url?.let(Uri::parse)?.host?.lowercase()
        val site = Site.of(host)
        currentSite = site
        // ログイン画面に戻ってきても困るので覚えない
        if (site != null && url != null && host !in NOT_REMEMBERED_HOSTS) prefs.edit { putString(keyUrl(site), url) }
        updateButton()
    }

    fun setPip(inPip: Boolean) {
        hiddenByPip = inPip
        updateButton()
    }

    /** 今と違うサイトの、最後に見ていたページ（初めてならトップ）を開く */
    fun switchSite() {
        val target = otherSite() ?: return
        load(prefs.getString(keyUrl(target), null) ?: target.homeUrl)
    }

    private fun otherSite(): Site? = when (currentSite) {
        Site.YOUTUBE -> Site.NICONICO
        Site.NICONICO -> Site.YOUTUBE
        null -> null // ログイン画面などでは出さない
    }

    private fun updateButton() {
        val target = otherSite()
        button.isVisible = target != null && !hiddenByPip
        when (target) {
            Site.YOUTUBE -> button.setImageResource(R.drawable.ic_shortcut_youtube)
            Site.NICONICO -> button.setImageResource(R.drawable.ic_shortcut_niconico)
            null -> Unit
        }
        button.contentDescription = when (target) {
            Site.YOUTUBE -> context.getString(R.string.switch_to_youtube)
            Site.NICONICO -> context.getString(R.string.switch_to_niconico)
            null -> null
        }
    }

    /** タップで切り替え、一定以上動かしたらドラッグとして扱う */
    @SuppressLint("ClickableViewAccessibility")
    private fun enableDragging() {
        val slop = ViewConfiguration.get(context).scaledTouchSlop
        var downX = 0f
        var downY = 0f
        var startX = 0f
        var startY = 0f
        var dragging = false
        button.setOnTouchListener { view, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downX = event.rawX
                    downY = event.rawY
                    startX = view.translationX
                    startY = view.translationY
                    dragging = false
                    view.alpha = 1f
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downX
                    val dy = event.rawY - downY
                    if (!dragging && (abs(dx) > slop || abs(dy) > slop)) dragging = true
                    if (dragging) {
                        view.translationX = startX + dx
                        view.translationY = startY + dy
                        clampIntoContainer()
                    }
                }
                MotionEvent.ACTION_UP -> {
                    view.alpha = BUTTON_ALPHA
                    if (dragging) {
                        prefs.edit {
                            putFloat(KEY_X, view.translationX)
                            putFloat(KEY_Y, view.translationY)
                        }
                    } else {
                        view.performClick()
                    }
                }
                MotionEvent.ACTION_CANCEL -> view.alpha = BUTTON_ALPHA
            }
            true
        }
    }

    /** translation はボタンの既定位置（右下）からのずれ。親の padding の内側に収める */
    private fun clampIntoContainer() {
        if (container.width == 0 || button.width == 0) return
        val params = button.layoutParams as FrameLayout.LayoutParams
        val baseLeft = (container.width - container.paddingRight - params.rightMargin - button.width).toFloat()
        val baseTop = (container.height - container.paddingBottom - params.bottomMargin - button.height).toFloat()
        val minX = container.paddingLeft - baseLeft
        val minY = container.paddingTop - baseTop
        val maxX = (container.width - container.paddingRight - button.width) - baseLeft
        val maxY = (container.height - container.paddingBottom - button.height) - baseTop
        button.translationX = button.translationX.coerceIn(minX, maxX)
        button.translationY = button.translationY.coerceIn(minY, maxY)
    }

    private fun dp(value: Int) = (value * context.resources.displayMetrics.density).toInt()

    companion object {
        private const val PREFS = "site_switcher"
        private const val KEY_X = "button_x"
        private const val KEY_Y = "button_y"
        private const val BUTTON_SIZE_DP = 48
        private const val DEFAULT_BOTTOM_MARGIN_DP = 72
        private const val BUTTON_ALPHA = 0.75f
        private val NOT_REMEMBERED_HOSTS = setOf("account.nicovideo.jp", "accounts.youtube.com")

        private fun keyUrl(site: Site) = "last_url_${site.id}"
    }
}
