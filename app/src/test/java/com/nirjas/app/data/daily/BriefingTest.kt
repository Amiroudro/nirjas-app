package com.nirjas.app.data.daily

import java.io.File
import java.time.LocalDate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class BriefingTest {
    private val raw = File("src/main/assets/daily.json").readText()
    private val day = LocalDate.of(2026, 12, 18)

    @Test fun engineSnapshotHasBilingualContent() {
        val edition = BriefingCodec.parse(raw, day)
        assertEquals(day, edition.date)
        assertEquals(15, edition.stories.size)
        assertTrue(edition.words.size >= 20)
        assertTrue(edition.quiz.size >= 25)
        assertTrue(edition.stories.all { it.brief.bn != it.brief.en })
    }

    @Test fun alteredOrFutureOrIncompleteDownloadsAreRejected() {
        assertTrue(runCatching { BriefingCodec.parse(raw.replace("published", "unreviewed"), day) }.isFailure)
        assertTrue(runCatching { BriefingCodec.parse(raw, day.minusDays(1)) }.isFailure)
        assertTrue(runCatching { BriefingCodec.parse(raw.take(500), day) }.isFailure)
    }
}
