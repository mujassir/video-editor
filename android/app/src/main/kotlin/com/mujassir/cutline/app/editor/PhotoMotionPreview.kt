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
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import com.mujassir.cutline.core.PhotoMotion
import com.mujassir.cutline.core.render.LayerGeometry

/** ANM-4: looping preview of a photo motion, same easing as the compositor. */
@Composable
fun PhotoMotionPreview(motion: PhotoMotion, modifier: Modifier = Modifier) {
    val progress by rememberInfiniteTransition(label = "motion").animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(2_400, easing = LinearEasing), RepeatMode.Restart),
        label = "p",
    )
    val p = if (motion == PhotoMotion.NONE) 0.0 else progress.toDouble()
    val anim = LayerGeometry.photoMotion(motion, p)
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
                    clip = true
                },
        ) {
            clipRect {
                drawRect(
                    brush = Brush.verticalGradient(
                        listOf(Color(0xFF599EEF), Color(0xFFB8DBFA)),
                        startY = 0f,
                        endY = size.height * 0.55f,
                    ),
                )
                val hill = Path().apply {
                    moveTo(0f, size.height * 0.62f)
                    cubicTo(
                        size.width * 0.28f, size.height * 0.48f,
                        size.width * 0.7f, size.height * 0.72f,
                        size.width, size.height * 0.58f,
                    )
                    lineTo(size.width, size.height)
                    lineTo(0f, size.height)
                    close()
                }
                drawPath(hill, Color(0xFF388C57))
                val sunR = minOf(size.width, size.height) * 0.14f
                drawCircle(Color(0xFFFFD659), sunR, Offset(size.width * 0.68f, size.height * 0.22f))
            }
        }
    }
}
