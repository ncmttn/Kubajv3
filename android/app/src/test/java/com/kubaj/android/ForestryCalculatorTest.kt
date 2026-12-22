package com.kubaj.android

import com.kubaj.android.data.LogRecordEntity
import com.kubaj.android.domain.CalculationMethod
import com.kubaj.android.domain.DraftEntry
import com.kubaj.android.domain.ForestryCalculator
import com.kubaj.android.domain.HollowResult
import com.kubaj.android.domain.LogGrouping
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test
import kotlin.math.PI
import kotlin.math.round

class ForestryCalculatorTest {
    @Test
    fun huberRoundsToThreeDecimals() {
        assertEquals(0.111, ForestryCalculator.huber(21.0, 3.2), 0.0001)
        assertEquals(0.283, ForestryCalculator.huber(30.0, 4.0), 0.0001)
    }

    @Test
    fun smalianUsesTruncatedConeFormula() {
        assertEquals(0.283, ForestryCalculator.smalian(28.0, 32.0, 4.0), 0.0001)

        val top = 24.0
        val butt = 36.0
        val length = 6.0
        val sum = top * top + top * butt + butt * butt
        val expected = round(PI * length * sum / 120_000.0 * 1_000) / 1_000
        assertEquals(expected, ForestryCalculator.smalian(top, butt, length), 0.0001)
    }

    @Test
    fun newtonMatchesKnownValuesAndFormula() {
        assertEquals(0.284, ForestryCalculator.newton(26.0, 30.0, 34.0, 4.0), 0.0001)

        val top = 20.0
        val mid = 28.0
        val butt = 32.0
        val length = 4.5
        val sum = top * top + 4 * mid * mid + butt * butt
        val expected = round(PI * length * sum / 240_000.0 * 1_000) / 1_000
        assertEquals(expected, ForestryCalculator.newton(top, mid, butt, length), 0.0001)
    }

    @Test
    fun hollowProducesEquivalentSolidDiameter() {
        val result = ForestryCalculator.hollow(40.0, 20.0, 3.0)
        assertEquals(35, result.equivalentDiameterCm)
        assertEquals(0.283, result.netVolumeM3, 0.0001)
    }

    @Test
    fun hollowSubtractsRawVolumesBeforeRounding() {
        // outer = 0.785398 (0.785), inner = 0.282743 (0.283)
        // raw diff = 0.502655 -> 0.503 (pre-rounded diff would be 0.502)
        val result = ForestryCalculator.hollow(50.0, 30.0, 4.0)
        assertEquals(0.503, result.netVolumeM3, 0.0001)
        assertEquals(40, result.equivalentDiameterCm)
    }

    @Test
    fun hollowReturnsZeroWithoutNaNForInvalidInputs() {
        val invalidCases = listOf(
            Triple(30.0, 30.0, 4.0),  // inner == outer
            Triple(20.0, 30.0, 4.0),  // inner > outer
            Triple(30.0, 0.0, 4.0),   // inner == 0
            Triple(30.0, -5.0, 4.0),  // inner < 0
            Triple(30.0, 10.0, 0.0),  // length == 0
            Triple(30.0, 10.0, -2.0)  // length < 0
        )

        for ((outer, inner, length) in invalidCases) {
            val result = ForestryCalculator.hollow(outer, inner, length)
            assertFalse("netVolumeM3 should not be NaN for ($outer, $inner, $length)", result.netVolumeM3.isNaN())
            assertEquals(HollowResult(0.0, 0), result)
        }
    }

    @Test
    fun lumberUsesRectangularCrossSection() {
        assertEquals(0.04, ForestryCalculator.lumber(20.0, 5.0, 4.0), 0.0001)
    }

    @Test
    fun groupingDiameterUsesMethodAppropriateDiameter() {
        val smalianDraft = DraftEntry(
            id = "s",
            diameterCm = 20.0,
            lengthM = 4.0,
            quantity = 1,
            volumeM3 = 0.2,
            method = CalculationMethod.SMALIAN,
            topDiameterCm = 20.0,
            buttDiameterCm = 30.0
        )
        val newtonDraft = DraftEntry(
            id = "n",
            diameterCm = 20.0,
            lengthM = 4.0,
            quantity = 1,
            volumeM3 = 0.2,
            method = CalculationMethod.NEWTON,
            topDiameterCm = 20.0,
            midDiameterCm = 26.0,
            buttDiameterCm = 32.0
        )
        val huberDraft = DraftEntry(
            id = "h",
            diameterCm = 25.0,
            lengthM = 4.0,
            quantity = 1,
            volumeM3 = 0.196,
            method = CalculationMethod.HUBER
        )
        val lumberDraft = DraftEntry(
            id = "l",
            diameterCm = 22.0,
            lengthM = 4.0,
            quantity = 1,
            volumeM3 = 0.044,
            method = CalculationMethod.LUMBER,
            isLumber = true,
            lumberThicknessCm = 5.0
        )

        assertEquals(25.0, LogGrouping.groupingDiameter(smalianDraft), 0.0001)
        assertEquals(26.0, LogGrouping.groupingDiameter(newtonDraft), 0.0001)
        assertEquals(25.0, LogGrouping.groupingDiameter(huberDraft), 0.0001)
        assertEquals(22.0, LogGrouping.groupingDiameter(lumberDraft), 0.0001)

        // Grouping merges Smalian(20-30) and Huber(25) because both have groupingDiameter 25.0
        val draftGroups = LogGrouping.groupDrafts(listOf(smalianDraft, huberDraft, newtonDraft, lumberDraft))
        assertEquals(3, draftGroups.size)
        val mergedGroup = draftGroups.first { it.diameterCm == 25.0 && it.lengthM == 4.0 }
        assertEquals(2, mergedGroup.totalQuantity)
        assertEquals(0.396, mergedGroup.totalVolumeM3, 0.0001)
    }

    @Test
    fun groupRecordsUsesMethodAppropriateGroupingDiameter() {
        val smalianRecord = LogRecordEntity(
            id = 1,
            folderId = 1,
            diameterCm = 20.0,
            lengthM = 4.0,
            quantity = 2,
            volumeM3 = 0.2,
            calculationMethod = CalculationMethod.SMALIAN.name,
            topDiameterCm = 20.0,
            buttDiameterCm = 30.0
        )
        val newtonRecord = LogRecordEntity(
            id = 2,
            folderId = 1,
            diameterCm = 20.0,
            lengthM = 4.0,
            quantity = 1,
            volumeM3 = 0.2,
            calculationMethod = CalculationMethod.NEWTON.name,
            topDiameterCm = 20.0,
            midDiameterCm = 25.0,
            buttDiameterCm = 30.0
        )
        val huberRecord = LogRecordEntity(
            id = 3,
            folderId = 1,
            diameterCm = 25.0,
            lengthM = 4.0,
            quantity = 3,
            volumeM3 = 0.196,
            calculationMethod = CalculationMethod.HUBER.name
        )
        val lumberRecord = LogRecordEntity(
            id = 4,
            folderId = 1,
            diameterCm = 20.0,
            lengthM = 4.0,
            quantity = 1,
            volumeM3 = 0.04,
            calculationMethod = CalculationMethod.LUMBER.name,
            isLumber = true,
            lumberThicknessCm = 5.0
        )

        assertEquals(25.0, LogGrouping.groupingDiameter(smalianRecord), 0.0001)
        assertEquals(25.0, LogGrouping.groupingDiameter(newtonRecord), 0.0001)
        assertEquals(25.0, LogGrouping.groupingDiameter(huberRecord), 0.0001)
        assertEquals(20.0, LogGrouping.groupingDiameter(lumberRecord), 0.0001)

        val groups = LogGrouping.group(listOf(smalianRecord, newtonRecord, huberRecord, lumberRecord))
        assertEquals(2, groups.size)
        val group25 = groups.first { it.diameterCm == 25.0 }
        assertEquals(6, group25.totalQuantity)
        assertEquals(2 * 0.2 + 0.2 + 3 * 0.196, group25.totalVolumeM3, 0.0001)
    }
}
