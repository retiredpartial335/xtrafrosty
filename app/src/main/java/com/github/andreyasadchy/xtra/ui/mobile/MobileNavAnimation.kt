package com.github.andreyasadchy.xtra.ui.mobile

import android.animation.ValueAnimator
import android.view.View
import android.view.ViewGroup
import com.google.android.material.navigation.NavigationBarView
import kotlin.math.PI
import kotlin.math.sin

object MobileNavAnimation {

    fun scaleFor(progress: Float): Float {
        val clamped = progress.coerceIn(0f, 1f)
        val smooth = clamped * clamped * (3f - 2f * clamped)
        val overshoot = sin(clamped * PI).toFloat() * 0.08f
        return 1f + smooth * 0.14f + overshoot
    }

    fun animateSelectedItem(navigationBar: NavigationBarView, itemId: Int) {
        val index = (0 until navigationBar.menu.size()).firstOrNull {
            navigationBar.menu.getItem(it).itemId == itemId
        } ?: return
        val menuView = navigationBar.getChildAt(0) as? ViewGroup ?: return
        for (i in 0 until menuView.childCount) {
            val icon = menuView.getChildAt(i)?.findViewById<View>(
                com.google.android.material.R.id.navigation_bar_item_icon_view
            ) ?: continue
            icon.animate().cancel()
            if (i != index) {
                icon.scaleX = 1f
                icon.scaleY = 1f
                continue
            }

            ValueAnimator.ofFloat(0f, 1f).apply {
                duration = 260L
                addUpdateListener { animator ->
                    val scale = scaleFor(animator.animatedValue as Float)
                    icon.scaleX = scale
                    icon.scaleY = scale
                }
                start()
            }
        }
    }
}
