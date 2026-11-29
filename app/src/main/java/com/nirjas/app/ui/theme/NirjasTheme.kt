package com.nirjas.app.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

object NirjasPalette {
    val Paper = Color(0xFFF7F5EF)
    val Surface = Color(0xFFFFFFFF)
    val Ink = Color(0xFF172B32)
    val Muted = Color(0xFF637279)
    val Teal = Color(0xFF0D5960)
    val Deep = Color(0xFF123B43)
    val Gold = Color(0xFFC58A36)
    val Line = Color(0xFFE5E2D9)
    val Soft = Color(0xFFF0EEE7)
    val Green = Color(0xFF287A59)
    val Error = Color(0xFFB3261E)

    val DarkPrimary = Color(0xFF8ECAC3)
    val DarkGold = Color(0xFFE5BD77)
    val DarkPaper = Color(0xFF11191C)
    val DarkSurface = Color(0xFF1A2529)
    val DarkInk = Color(0xFFE9EFED)
    val DarkMuted = Color(0xFFB3C0BC)
    val DarkLine = Color(0xFF354348)
    val DarkSoft = Color(0xFF263438)
}

@Composable
fun NirjasTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit
) {
    val colors = if (darkTheme) {
        darkColorScheme(
            primary = NirjasPalette.DarkPrimary,
            onPrimary = NirjasPalette.DarkPaper,
            secondary = NirjasPalette.DarkGold,
            onSecondary = NirjasPalette.DarkPaper,
            background = NirjasPalette.DarkPaper,
            onBackground = NirjasPalette.DarkInk,
            surface = NirjasPalette.DarkSurface,
            onSurface = NirjasPalette.DarkInk,
            outline = NirjasPalette.DarkLine,
            error = Color(0xFFFFB4AB)
        )
    } else {
        lightColorScheme(
            primary = NirjasPalette.Teal,
            onPrimary = Color.White,
            secondary = NirjasPalette.Gold,
            onSecondary = NirjasPalette.Ink,
            background = NirjasPalette.Paper,
            onBackground = NirjasPalette.Ink,
            surface = NirjasPalette.Surface,
            onSurface = NirjasPalette.Ink,
            outline = NirjasPalette.Line,
            error = NirjasPalette.Error
        )
    }

    MaterialTheme(colorScheme = colors, content = content)
}
