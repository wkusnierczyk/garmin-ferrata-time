package io.github.wkusnierczyk.ferrata.pages

import io.github.wkusnierczyk.ferrata.pages.Pages.F4

/** What turning a page on or off did: the new list, or refused, as the last page of 1 to 37. */
sealed interface Toggle {
    data class Done(val list: List<String>) : Toggle

    /** Turning off the last of pages 1 to 37: one always stays on (125.3). */
    data object LastPage : Toggle
}

/**
 * The rules of the Pages screen (owner's picks 125.1 to 125.3), on the list of the pages on, in the
 * order Up and Down step through them, as the watch takes it (`PageSet.fromPhone`): nothing is
 * locked; F4 stays first while on; one of pages 1 to 37 always stays on; a page turned on takes its
 * place in the app's order among the pages on. Pure, tested.
 */
object PageRules {
    /**
     * A list made safe to use: unknown ids and repeats dropped, F4 first while on, and page 1 on
     * when no page of 1 to 37 is (as the watch does).
     */
    fun normalize(list: List<String>): List<String> {
        val known = list.filter { Pages[it] != null }.distinct()
        val pages = known.filter { it != F4 }
        val withF4 = if (F4 in known) listOf(F4) + pages else pages
        return if (pages.isEmpty()) placeOn(withF4, Pages.DEFAULT[1]) else withF4
    }

    /**
     * The list with [id] turned on: F4 first; any other page after the last page on that comes
     * before it in the app's order, or right after F4 (or first) when none does. The watch's
     * `PageSet.placeOn`, and the mock-up's.
     */
    fun placeOn(list: List<String>, id: String): List<String> {
        if (id in list) return list
        if (id == F4) return listOf(F4) + list
        val rank = Pages.APP.indexOf(id)
        val after = list.indexOfLast { it != F4 && Pages.APP.indexOf(it) < rank }
        val at = if (after >= 0) after + 1 else if (list.firstOrNull() == F4) 1 else 0
        return list.toMutableList().apply { add(at, id) }
    }

    /** Turns [id] on or off; turning off the last of pages 1 to 37 is refused. */
    fun setOn(list: List<String>, id: String, on: Boolean): Toggle = when {
        on -> Toggle.Done(placeOn(list, id))
        id !in list -> Toggle.Done(list)
        id != F4 && list.count { it != F4 } == 1 -> Toggle.LastPage
        else -> Toggle.Done(list - id)
    }

    /** Whether [id] can move: any page on but F4, which stays first. */
    fun movable(list: List<String>, id: String) = id != F4 && id in list

    /** Whether [id] is pinned first: F4 while on (#250). Its row shows a pin, and a hold does not lift it. */
    fun pinned(list: List<String>, id: String) = id == F4 && id in list

    /**
     * The list with [id] moved to where [target] is, the rows between shifting by one (a drag);
     * unchanged when either cannot move (F4 keeps its place, and nothing goes above it).
     */
    fun moveTo(list: List<String>, id: String, target: String): List<String> {
        if (!movable(list, id) || !movable(list, target) || id == target) return list
        val to = list.indexOf(target)
        return list.toMutableList().apply {
            remove(id)
            add(to, id)
        }
    }

    /** The neighbour [id] would swap with moving by [step] (-1 up, 1 down), or null at an end. */
    fun neighbour(list: List<String>, id: String, step: Int): String? {
        if (!movable(list, id)) return null
        return list.getOrNull(list.indexOf(id) + step)?.takeIf { movable(list, it) }
    }

    /** The list with [id] moved one place up or down (TalkBack's Move up and Move down). */
    fun moveBy(list: List<String>, id: String, step: Int): List<String> =
        neighbour(list, id, step)?.let { moveTo(list, id, it) } ?: list

    /** The pages off, in the site's groups. */
    fun off(list: List<String>): List<String> = Pages.SITE.filter { it !in list }
}
