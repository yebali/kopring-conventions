package x

data class FooProperties(
    val retentionDays: Int = 365, // HIT CFG-9
    val host: String,
)
