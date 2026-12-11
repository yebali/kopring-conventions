package x

interface OrderRepository {
    fun getByCode(code: String): String? // HIT PER-8

    fun getReferenceById(id: Long): String

    fun findByCode(code: String): String?

    fun findAllByStatus(status: String): List<String> // HIT PER-12
}
