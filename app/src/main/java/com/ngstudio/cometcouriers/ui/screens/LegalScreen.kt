package com.ngstudio.cometcouriers.ui.screens

import android.annotation.SuppressLint
import android.graphics.Color as AColor
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.webkit.WebViewAssetLoader
import com.ngstudio.cometcouriers.ui.AppState
import com.ngstudio.cometcouriers.ui.kit.GameIcon
import com.ngstudio.cometcouriers.ui.kit.GameIconKind
import com.ngstudio.cometcouriers.ui.kit.OutlinedText
import com.ngstudio.cometcouriers.ui.kit.PatternBackground
import com.ngstudio.cometcouriers.ui.kit.lighter
import com.ngstudio.cometcouriers.ui.kit.uiFeedback
import com.ngstudio.cometcouriers.ui.theme.LocalPalette
import com.ngstudio.cometcouriers.ui.theme.display

/**
 * Terms of Service / Privacy Policy / Credits (docs/MASTER_GAME_PLAN.md §8.10): a new full screen with a game-styled
 * top bar and a WebView showing the game-themed HTML from assets/legal/. Pages load through WebViewAssetLoader,
 * JavaScript is off and every link that would leave the app is blocked (Families-safe).
 */
@SuppressLint("SetJavaScriptEnabled")
@Composable
fun LegalScreen(state: AppState) {
    val doc = state.legalDoc
    val title = when (doc) { "privacy" -> "Privacy Policy"; "credits" -> "Credits"; else -> "Terms of Service" }
    val p = LocalPalette.current
    PatternBackground {
        Column(Modifier.fillMaxSize()) {
            Row(Modifier.fillMaxWidth().background(Brush.verticalGradient(listOf(p.primary.lighter(0.15f), p.primary))).statusBarsPadding()
                .padding(horizontal = 12.dp, vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(44.dp).background(Color(0x33000000), CircleShape).border(2.dp, Color(0x66FFFFFF), CircleShape)
                    .clickable { uiFeedback("ui_back"); state.back() }, contentAlignment = Alignment.Center) { GameIcon(GameIconKind.Back, Modifier.size(20.dp)) }
                Spacer(Modifier.width(12.dp))
                OutlinedText(title, display(24.sp), width = 7f)
            }
            Box(Modifier.weight(1f).fillMaxWidth().padding(10.dp).navigationBarsPadding().clip(RoundedCornerShape(18.dp))
                .border(2.dp, Color(0x55FFFFFF), RoundedCornerShape(18.dp))) {
                AndroidView(factory = { ctx ->
                    val loader = WebViewAssetLoader.Builder().addPathHandler("/assets/", WebViewAssetLoader.AssetsPathHandler(ctx)).build()
                    WebView(ctx).apply {
                        setBackgroundColor(AColor.TRANSPARENT)
                        settings.javaScriptEnabled = false
                        settings.allowFileAccess = false
                        settings.allowContentAccess = false
                        webViewClient = object : WebViewClient() {
                            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? = loader.shouldInterceptRequest(request.url)
                            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
                                request.url.host != "appassets.androidplatform.net"
                        }
                        loadUrl("https://appassets.androidplatform.net/assets/legal/$doc.html")
                    }
                }, modifier = Modifier.fillMaxSize())
            }
        }
    }
}
