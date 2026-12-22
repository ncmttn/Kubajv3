package com.kubaj.android

import com.kubaj.android.domain.CalculationMethod
import com.kubaj.android.domain.DraftEntry
import com.kubaj.android.domain.LogEntryDisplay
import org.junit.Assert.assertEquals
import org.junit.Test

class LogEntryDisplayTest {
    @Test
    fun smalianShowsBothDiameters() {
        val entry = DraftEntry(
            id = "1",
            diameterCm = 21.0,
            lengthM = 3.0,
            quantity = 1,
            volumeM3 = 0.1,
            method = CalculationMethod.SMALIAN,
            topDiameterCm = 20.0,
            buttDiameterCm = 24.0
        )
        assertEquals("20-24", LogEntryDisplay.diameterLabel(entry))
    }

    @Test
    fun newtonShowsAllDiameters() {
        val entry = DraftEntry(
            id = "1",
            diameterCm = 22.0,
            lengthM = 3.0,
            quantity = 1,
            volumeM3 = 0.1,
            method = CalculationMethod.NEWTON,
            topDiameterCm = 20.0,
            midDiameterCm = 22.0,
            buttDiameterCm = 24.0
        )
        assertEquals("20-22-24", LogEntryDisplay.diameterLabel(entry))
    }

    @Test
    fun lumberShowsWidthAndThickness() {
        val entry = DraftEntry(
            id = "1",
            diameterCm = 20.0,
            lengthM = 4.0,
            quantity = 1,
            volumeM3 = 0.04,
            method = CalculationMethod.LUMBER,
            isLumber = true,
            lumberThicknessCm = 5.0
        )
        assertEquals("20×5", LogEntryDisplay.diameterLabel(entry))
    }

    @Test
    fun decimalValuesTrimTrailingZeros() {
        val smalian = DraftEntry(
            id = "s",
            diameterCm = 22.375,
            lengthM = 3.0,
            quantity = 1,
            volumeM3 = 0.1,
            method = CalculationMethod.SMALIAN,
            topDiameterCm = 20.5,
            buttDiameterCm = 24.25
        )
        assertEquals("20.5-24.25", LogEntryDisplay.diameterLabel(smalian))

        val newton = DraftEntry(
            id = "n",
            diameterCm = 22.0,
            lengthM = 3.0,
            quantity = 1,
            volumeM3 = 0.1,
            method = CalculationMethod.NEWTON,
            topDiameterCm = 20.0,
            midDiameterCm = 22.5,
            buttDiameterCm = 24.1
        )
        assertEquals("20-22.5-24.1", LogEntryDisplay.diameterLabel(newton))

        val lumber = DraftEntry(
            id = "l",
            diameterCm = 20.5,
            lengthM = 4.0,
            quantity = 1,
            volumeM3 = 0.04,
            method = CalculationMethod.LUMBER,
            isLumber = true,
            lumberThicknessCm = 4.5
        )
        assertEquals("20.5×4.5", LogEntryDisplay.diameterLabel(lumber))
    }

    @Test
    fun formattingIsThreadSafe() {
        val entries = listOf(
            DraftEntry(
                id = "1",
                diameterCm = 20.0,
                lengthM = 3.0,
                quantity = 1,
                volumeM3 = 0.1,
                method = CalculationMethod.SMALIAN,
                topDiameterCm = 20.0,
                buttDiameterCm = 24.0
            ) to "20-24",
            DraftEntry(
                id = "2",
                diameterCm = 22.0,
                lengthM = 3.0,
                quantity = 1,
                volumeM3 = 0.1,
                method = CalculationMethod.NEWTON,
                topDiameterCm = 20.5,
                midDiameterCm = 22.25,
                buttDiameterCm = 24.0
            ) to "20.5-22.25-24",
            DraftEntry(
                id = "3",
                diameterCm = 20.0,
                lengthM = 4.0,
                quantity = 1,
                volumeM3 = 0.04,
                method = CalculationMethod.LUMBER,
                isLumber = true,
                lumberThicknessCm = 5.0
            ) to "20×5"
        )

        val errors = java.util.concurrent.CopyOnWriteArrayList<Throwable>()
        val threads = (1..8).map {
            Thread {
                try {
                    repeat(200) {
                        for ((entry, expected) in entries) {
                            assertEquals(expected, LogEntryDisplay.diameterLabel(entry))
                        }
                    }
                } catch (t: Throwable) {
                    errors.add(t)
                }
            }
        }
        threads.forEach { it.start() }
        threads.forEach { it.join() }
        if (errors.isNotEmpty()) {
            throw errors.first()
        }
    }
}
