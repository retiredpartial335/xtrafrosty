package com.github.andreyasadchy.xtra.ui.mobile

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class MobileNavAnimationTest {

    @Test
    fun selectedScaleStartsAtRestAndEndsAtAppleLikeOvershoot() {
        assertEquals(1f, MobileNavAnimation.scaleFor(0f), 0.001f)
        assertEquals(1.14f, MobileNavAnimation.scaleFor(1f), 0.001f)
        assertTrue(MobileNavAnimation.scaleFor(0.5f) > 1.14f)
    }

    @Test
    fun selectedScaleClampsOutsideTheAnimationRange() {
        assertEquals(1f, MobileNavAnimation.scaleFor(-1f), 0.001f)
        assertEquals(1.14f, MobileNavAnimation.scaleFor(2f), 0.001f)
    }
}
