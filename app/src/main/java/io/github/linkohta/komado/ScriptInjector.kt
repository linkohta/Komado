package io.github.linkohta.komado

import android.net.Uri
import android.webkit.WebView
import androidx.webkit.ScriptHandler
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import org.json.JSONArray

/**
 * komado.js を対応サイト（[Site]）のページに document-start で注入し、ページ内の `window.__komado` API を呼び出す窓口。
 *
 * komado.js は web/（TypeScript）からビルド時に生成されるアセット（app/build.gradle.kts の bundle*WebScripts）。
 * 注入するスクリプトの先頭には `window.__KOMADO_CSS`（そのサイト向けの要素非表示セレクタの配列）を付ける。
 * スクリプト本体は全サイト共通で、どのサイトかはページ側（web/src/site.ts）が判定する。
 */
class ScriptInjector(private val webView: WebView, private val adBlocker: AdBlocker) {

    private val bundledJs by lazy {
        webView.context.assets.open(SCRIPT_ASSET).bufferedReader().use { it.readText() }
    }

    private val scriptHandlers = mutableListOf<ScriptHandler>()

    /** document-start スクリプトに対応していない古い WebView では onPageStarted で代わりに流し込む */
    val needsPageStartFallback: Boolean
        get() = !WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)

    /** スクリプトを登録する。フィルター更新時に呼び直すと差し替わり、表示中のページにも反映される */
    fun install() {
        if (!needsPageStartFallback) {
            release()
            // サイトごとに要素非表示セレクタが違うので、オリジンごとに別のスクリプトとして登録する
            for (site in Site.entries) {
                scriptHandlers += WebViewCompat.addDocumentStartJavaScript(
                    webView, documentStartScript(site), site.originRules,
                )
            }
        }
        currentSite()?.let { call("addSelectors(${selectorsJson(it)})") }
    }

    /** フォールバック用: 読み込み開始したページ（対応サイトのみ）にスクリプトを流し込む */
    fun injectIntoCurrentPage(url: String?) {
        val site = Site.of(url?.let(Uri::parse)?.host) ?: return
        webView.evaluateJavascript(documentStartScript(site), null)
    }

    /** `window.__komado.<call>` を実行する（スクリプト未注入のページでは何もしない） */
    fun call(call: String) {
        webView.evaluateJavascript("window.__komado&&window.__komado.$call", null)
    }

    fun release() {
        scriptHandlers.forEach(ScriptHandler::remove)
        scriptHandlers.clear()
    }

    private fun currentSite(): Site? = Site.of(webView.url?.let(Uri::parse)?.host)

    private fun documentStartScript(site: Site) = "window.__KOMADO_CSS=${selectorsJson(site)};\n$bundledJs"

    private fun selectorsJson(site: Site) = JSONArray(adBlocker.cosmeticSelectors(site)).toString()

    companion object {
        private const val SCRIPT_ASSET = "komado.js"
    }
}
