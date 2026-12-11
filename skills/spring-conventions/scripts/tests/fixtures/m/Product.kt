package x

import jakarta.persistence.Entity
import jakarta.persistence.EnumType
import jakarta.persistence.Enumerated
import jakarta.persistence.Id

@Entity
data class Product( // HIT PER-29
    @Id
    val id: Long,
    @Enumerated // HIT PER-22
    val kind: ProductKind,
    @Enumerated(EnumType.STRING)
    val status: ProductStatus,
)
