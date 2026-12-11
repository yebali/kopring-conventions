package x

import org.springframework.data.domain.PageImpl

class PagedKept {
    fun page() = PageImpl(listOf(1)) // HIT PER-13
}
