package dev.proxylink.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import dev.proxylink.R
import dev.proxylink.ui.theme.ProxyTokens
import dev.proxylink.ui.theme.Spoj
import dev.proxylink.ui.theme.SpojShapes

enum class ProxyActionVariant { NORMAL, WIDE, DISABLED, LOADING }

// the action button of v3: one button (56 dp high, the outline of the other buttons), on the left a rounded square one shade lighter with the
// icon (40 dp, icon 24 dp), on the right the text. NORMAL is as wide as its content, WIDE fills the width, DISABLED is dim and does nothing,
// LOADING shows a progress ring in the square and does nothing. the touch area is the whole button (56 dp), the role is Button
@Composable
fun ProxyActionButton(
    icon: ImageVector,
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    variant: ProxyActionVariant = ProxyActionVariant.NORMAL,
) {
    val s = Spoj.colors
    val enabled = variant == ProxyActionVariant.NORMAL || variant == ProxyActionVariant.WIDE
    val loading = variant == ProxyActionVariant.LOADING
    val dim = variant == ProxyActionVariant.DISABLED
    val src = remember { MutableInteractionSource() }
    val pressed by src.collectIsPressedAsState()
    val focused by src.collectIsFocusedAsState()
    val shape = SpojShapes.md
    val fill = if (dim) s.disabledFill else if (pressed && enabled) s.raisedHigh else s.raised
    val iconFill = if (dim) s.raised else s.raisedHigh
    val textColor = if (dim) s.disabledText else s.text
    val iconTint = if (dim) s.disabledText else s.accentText
    val loadingText = stringResource(R.string.action_loading)

    Row(
        modifier
            .then(if (variant == ProxyActionVariant.WIDE) Modifier.fillMaxWidth() else Modifier)
            .height(ProxyTokens.actionHeight)
            .focusRing(focused && enabled, shape, s.focusRing)
            .clip(shape)
            .background(fill, shape)
            .border(1.dp, if (dim) s.outline else s.outlineStrong, shape)
            .clickable(interactionSource = src, indication = null, enabled = enabled, role = Role.Button, onClick = onClick)
            .semantics { if (loading) stateDescription = loadingText }
            .padding(start = 8.dp, end = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier.size(ProxyTokens.actionIconBox).clip(SpojShapes.plate).background(iconFill, SpojShapes.plate),
            contentAlignment = Alignment.Center,
        ) {
            if (loading) CircularProgressIndicator(Modifier.size(ProxyTokens.iconSize), color = s.accentText, strokeWidth = 2.dp)
            else Icon(icon, contentDescription = null, tint = iconTint, modifier = Modifier.size(ProxyTokens.iconSize))
        }
        Text(
            text, color = textColor, maxLines = 2, overflow = TextOverflow.Ellipsis,
            style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.SemiBold),
        )
    }
}
