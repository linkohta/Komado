package io.github.linkohta.komado

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SiteTest {

    @Test
    fun findsSiteByHostIncludingSubdomains() {
        assertEquals(Site.YOUTUBE, Site.of("m.youtube.com"))
        assertEquals(Site.YOUTUBE, Site.of("youtu.be"))
        assertEquals(Site.NICONICO, Site.of("www.nicovideo.jp"))
        assertEquals(Site.NICONICO, Site.of("SP.NICOVIDEO.JP"))
        assertEquals(Site.NICONICO, Site.of("live.nicovideo.jp"))
        assertEquals(Site.NICONICO, Site.of("account.nicovideo.jp"))
        assertEquals(Site.NICONICO, Site.of("nico.ms"))
    }

    @Test
    fun rejectsLookalikeHosts() {
        assertNull(Site.of("evilnicovideo.jp"))
        assertNull(Site.of("nicovideo.jp.example.com"))
        assertNull(Site.of("notyoutube.com"))
        assertNull(Site.of(null))
    }

    @Test
    fun idMatchesPageSide() {
        // web/src/site.ts の Site 型と同じ値
        assertEquals(Site.YOUTUBE, Site.fromId("youtube"))
        assertEquals(Site.NICONICO, Site.fromId("niconico"))
        assertNull(Site.fromId("other"))
    }
}
