package io.github.wkusnierczyk.ferrata.pages

import android.content.Context
import androidx.core.content.edit
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/**
 * The pages on, in order ([list]), and whether the watch has yet to take this list ([pending]): it
 * goes over the messaging while Ferrata on the watch has said hello and the app listens, and waits
 * for the next hello otherwise.
 */
data class PagesState(val list: List<String> = Pages.DEFAULT, val pending: Boolean = false)

/**
 * The Pages screen's list, kept in the app's preferences. The first run starts from the default
 * set, which the watch has too, so nothing waits to be sent.
 */
class PageStore(context: Context) {
    private val prefs = context.getSharedPreferences("pages", Context.MODE_PRIVATE)
    private val state = MutableStateFlow(load())
    val flow: StateFlow<PagesState> = state.asStateFlow()
    val value: PagesState get() = state.value

    private fun load(): PagesState {
        val kept = prefs.getString(LIST, null) ?: return PagesState()
        return PagesState(PageRules.normalize(kept.split(' ').filter { it.isNotEmpty() }), prefs.getBoolean(PENDING, false))
    }

    /** A new list, from the screen: kept, and waiting to go to the watch. Returns whether it changed. */
    fun change(list: List<String>): Boolean {
        val new = PageRules.normalize(list)
        if (new == state.value.list) return false
        save(PagesState(new, pending = true))
        return true
    }

    /** The watch took [list]: no longer waiting, unless the list changed since it was sent. */
    fun delivered(list: List<String>) {
        val now = state.value
        if (now.pending && now.list == list) save(now.copy(pending = false))
    }

    private fun save(new: PagesState) {
        prefs.edit {
            putString(LIST, new.list.joinToString(" "))
            putBoolean(PENDING, new.pending)
        }
        state.value = new
    }

    private companion object {
        const val LIST = "list"
        const val PENDING = "pending"
    }
}
