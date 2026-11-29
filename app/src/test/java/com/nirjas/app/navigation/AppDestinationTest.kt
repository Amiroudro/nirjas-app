package com.nirjas.app.navigation

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class AppDestinationTest {
    @Test
    fun everyDestinationRoundTripsThroughItsStableRoute() {
        AppDestination.entries.forEach { destination ->
            assertEquals(destination, AppDestination.fromRoute(destination.route))
        }
    }

    @Test
    fun everyRouteIsUnique() {
        val routes = AppDestination.entries.map(AppDestination::route)
        assertEquals(routes.size, routes.toSet().size)
    }

    @Test
    fun everyDestinationRoundTripsThroughItsAppDeepLink() {
        AppDestination.entries.forEach { destination ->
            assertEquals(destination, AppDestination.fromDeepLink(destination.toDeepLink()))
        }
    }

    @Test
    fun deepLinksRejectForeignHostsSchemesAndExtraComponents() {
        assertNull(AppDestination.fromDeepLink(null))
        assertNull(AppDestination.fromDeepLink("https://nirjas.app/article"))
        assertNull(AppDestination.fromDeepLink("nirjas://other/article"))
        assertNull(AppDestination.fromDeepLink("nirjas://user@app/article"))
        assertNull(AppDestination.fromDeepLink("nirjas://app:8080/article"))
        assertNull(AppDestination.fromDeepLink("nirjas://app/not-a-screen"))
        assertNull(AppDestination.fromDeepLink("nirjas://app/article/extra"))
        assertNull(AppDestination.fromDeepLink("nirjas://app/article?source=external"))
        assertNull(AppDestination.fromDeepLink("nirjas://app/article#section"))
        assertNull(AppDestination.fromDeepLink("nirjas://app/%61rticle"))
        assertNull(AppDestination.fromDeepLink("nirjas://app/article%2Fextra"))
        assertNull(AppDestination.fromDeepLink("nirjas://app//article"))
        assertNull(AppDestination.fromDeepLink("nirjas://app/article/"))
        assertNull(AppDestination.fromDeepLink("nirjas://app/article?"))
        assertNull(AppDestination.fromDeepLink("nirjas://app/article#"))
    }

    @Test
    fun unknownOrMissingRoutesAreRejected() {
        assertNull(AppDestination.fromRoute(null))
        assertNull(AppDestination.fromRoute(""))
        assertNull(AppDestination.fromRoute("article/"))
        assertNull(AppDestination.fromRoute("not-a-real-screen"))
    }
}
