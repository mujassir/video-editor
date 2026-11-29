package com.mujassir.cutline.app.editor

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import com.mujassir.cutline.core.ClipCombo
import com.mujassir.cutline.core.ClipEntrance
import com.mujassir.cutline.core.render.LayerGeometry

@Composable
fun ClipAnimationPreview(kind: ClipEntrance, isExit: Boolean, modifier: Modifier = Modifier) {
    val progress by rememberInfiniteTransition(label = "entrance").animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(1_800, easing = LinearEasing), RepeatMode.Restart),
        label = "p",
    )
    val p = if (isExit) 1.0 - progress.toDouble() else progress.toDouble()
    val anim = LayerGeometry.entrance(kind, p)
    PreviewCard(anim, modifier)
}

@Composable
fun ClipAnimationPreview(kind: ClipCombo, modifier: Modifier = Modifier) {
    val progress by rememberInfiniteTransition(label = "combo").animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(1_800, easing = LinearEasing), RepeatMode.Restart),
        label = "p",
    )
    val seconds = progress.toDouble() * 1.8
    val anim = LayerGeometry.combo(kind, seconds)
    PreviewCard(anim, modifier)
}

@Composable
private fun PreviewCard(anim: com.mujassir.cutline.core.render.LayerAnimation, modifier: Modifier = Modifier) {
    BoxWithConstraints(modifier) {
        val w = constraints.maxWidth.toFloat().coerceAtLeast(1f)
        val h = constraints.maxHeight.toFloat().coerceAtLeast(1f)
        Canvas(
            Modifier
                .fillMaxSize()
                .graphicsLayer {
                    scaleX = anim.scale.toFloat()
                    scaleY = anim.scale.toFloat()
                    translationX = (anim.offset.x * w).toFloat()
                    translationY = (anim.offset.y * h).toFloat()
                    rotationZ = Math.toDegrees(anim.rotation).toFloat()
                    alpha = anim.opacity.toFloat()
                    shadowElevation = 0f
                    clip = true
                    renderEffect = null
                },
        ) {
            clipRect {
                drawRoundRect(
                    brush = Brush.linearGradient(
                        listOf(Color(0xFF578EE8), Color(0xFF9DC5FA)),
                        start = Offset(size.width * 0.2f, 0f),
                        end = Offset(size.width * 0.8f, size.height),
                    ),
                    topLeft = Offset(size.width * 0.08f, size.height * 0.08f),
                    size = Size(size.width * 0.84f, size.height * 0.84f),
                    cornerRadius = CornerRadius(size.minDimension * 0.12f, size.minDimension * 0.12f),
                )
                drawRoundRect(
                    color = Color.White.copy(alpha = 0.85f),
                    topLeft = Offset(size.width * 0.2f, size.height * 0.62f),
                    size = Size(size.width * 0.6f, size.height * 0.08f),
                    cornerRadius = CornerRadius(size.height * 0.04f, size.height * 0.04f),
                )
            }
        }
    }
}
