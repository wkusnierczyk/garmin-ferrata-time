package io.github.wkusnierczyk.ferrata.ui

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AnimatesTest {
    @Test
    fun `the detail animates from API 28, unless Remove animations is on`() {
        assertTrue(animates(28, animatorsEnabled = true))
        assertTrue(animates(36, animatorsEnabled = true))
        assertFalse(animates(36, animatorsEnabled = false))
        assertFalse(animates(27, animatorsEnabled = true))
    }
}
