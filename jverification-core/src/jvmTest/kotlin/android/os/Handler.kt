package android.os

class Looper private constructor() {
    companion object {
        private val main = Looper()
        val delayed = mutableListOf<() -> Unit>()
        private val queue = ArrayDeque<() -> Unit>()
        fun getMainLooper(): Looper = main
        fun myLooper(): Looper = main
        fun post(action: () -> Unit) { queue.addLast(action) }
        fun drain() { while (queue.isNotEmpty()) queue.removeFirst()() }
    }
}
class Handler(@Suppress("UNUSED_PARAMETER") looper: Looper) {
    fun post(action: () -> Unit) { Looper.post(action) }
    fun postDelayed(action: () -> Unit, delay: Long) {
        check(delay > 0)
        Looper.delayed.add(action)
    }
}
