# Configuration Conventions

**Owns:** environment placeholders in `application*.yml` and the shape of `@ConfigurationProperties` classes. **Read when:** adding or changing a property in `application*.yml`, a `*Properties` class, or a `${...}` placeholder referenced from Kotlin.

## 1. Hard Rules

| ID | ⚠ | Rule | Detail |
|---|---|---|---|
| CFG-1 |  | A required value has no fallback (a bare `${ENV}` placeholder), and its properties class fails fast when it is unset | [§2](#2-environment-values) |
| CFG-2 |  | `${ENV:default}` only when "absent" has a defined meaning and the default works correctly | [§2](#2-environment-values) |
| CFG-3 |  | Every property Kotlin references is declared in the yml | [§2](#2-environment-values) |
| CFG-4 |  | The JVM, Hibernate and Jackson time zones are pinned to the application time zone | [§2](#2-environment-values) |
| CFG-5 |  | Every outbound client declares its connect and read timeouts as properties; none runs on a library default | [§2](#2-environment-values) |
| CFG-6 |  | No `@ConfigurationProperties` field that no code reads | [§3](#3-properties-classes) |
| CFG-7 |  | `@ConfigurationProperties` classes are registered on the application class | [§3](#3-properties-classes) |
| CFG-8 |  | A properties class is a `data class` under `config/` | [§3](#3-properties-classes) |
| CFG-9 |  | A property's default lives in the yml only, never repeated as a Kotlin default | [§3](#3-properties-classes) |
| CFG-10 |  | A list property is `List<String>`, never a comma-separated string | [§3](#3-properties-classes) |
| CFG-11 |  | A duration property is `Duration` with `@DurationUnit`, keeping its name and env key | [§3](#3-properties-classes) |
| CFG-12 |  | A value operators tune per environment is a property; anything else is a code constant | [§3](#3-properties-classes) |

Durations in code follow [KTR-4](../../kotlin-conventions/references/runtime.md#2-time-and-durations).

## 2. Environment values

**CFG-1** — A required value has no fallback: leave it as a bare placeholder like `${DB_HOST}` instead of starting on a guess. A bare placeholder alone does not fail startup for `@ConfigurationProperties`: Boot's `PropertySourcesPlaceholdersResolver` ignores an unresolvable placeholder, so a `String` field binds the literal `"${API_KEY}"` and the application starts — only `@Value` or a type-conversion failure stops it. A properties class therefore checks each required `String` property in `init`; Bean Validation (`@Validated`) is not used ([CTL-16](controller.md#6-validation)).

```kotlin
data class AppProperties(val apiKey: String) {
    init {
        require(apiKey.isNotBlank() && !apiKey.startsWith("\${")) { "app.api-key is not set" }
    }
}
```

**CFG-2** — An optional knob may use `${ENV:default}` only when "absent" has a well-defined meaning and the default works correctly (`${MAIL_RELAY_URL:}` for "no relay", `${STREAM_REPLICAS:1}`).

**CFG-3** — A property referenced from Kotlin is declared in the yml. `@FeignClient(url = "\${...}")` and `@Scheduled(fixedDelayString = "\${...}")` are no exception.

✅ `stream-replicas: ${STREAM_REPLICAS:1}` in the yml, read by a properties class — ❌ a `\${app.foo:1}` that exists only in Kotlin and has no yml declaration.

**CFG-4** — An `Instant` in a `timestamptz` column is the same value on every host ([KTR-1](../../kotlin-conventions/references/runtime.md#2-time-and-durations)), but whatever derives a date or a wall-clock time still reads a zone: a date boundary computed with a default zone, a formatted timestamp, a log line, a legacy `timestamp` column. The deployment sets `TZ` (or `-Duser.timezone`) to the application time zone, and `application.yml` sets `spring.jpa.properties.hibernate.jdbc.time_zone` and `spring.jackson.time-zone` to the same zone, so none of them depends on the host. Date boundaries still come from the application zone in code (KTR-2), not from the host.

**CFG-5** — Every client that leaves the process declares how long it waits to connect and how long it waits for an answer, as `Duration` properties in the yml (CFG-11): HTTP clients (Feign by [CLI-2](client.md#2-feign-clients), `RestClient` and `WebClient` the same way), Redis, the broker producer (`max.block.ms`, [TX-5](transactions.md#3-external-calls-and-compensation)), SMTP, and the JDBC pool's `connection-timeout`. A library default is not a decision: some wait forever (JavaMail's SMTP timeouts, a JDK HTTP client's read timeout), and one hung peer then holds a request thread — inside a transaction also a pooled connection and its row locks (TX-5) — until the service is restarted.

## 3. Properties classes

**CFG-6** — No `@ConfigurationProperties` field that no code reads. If the only reader of a value is an annotation placeholder, stop at the yml declaration.

**CFG-7** — Every `@ConfigurationProperties` class is registered on the application class, in the `@EnableConfigurationProperties` list, never on a feature `@Configuration`.

```kotlin
@SpringBootApplication
@EnableConfigurationProperties(AppProperties::class, JwtProperties::class)
class OrderApplication
```

**CFG-8** — A properties class is a `data class` in a `config/` package. A `@Configuration` and the properties class it binds share one file ([architecture §7](architecture.md#7-kotlin-rules-in-a-spring-project)).

**CFG-9** — A property's default lives in the yml placeholder only (`${ENV:default}`, CFG-2), never also as a Kotlin default value.

```kotlin
// ❌ the default repeated in Kotlin
data class FooProperties(val retentionDays: Int = 365)
// ✅ the yml owns it: retention-days: ${FOO_RETENTION_DAYS:365}
data class FooProperties(val retentionDays: Int)
```

**CFG-10** — A list property is `List<String>`; Spring binds a comma-separated env value (`CORS_ALLOWED_ORIGINS=a,b`) to it. Never a comma-separated `String` parsed by hand.

```kotlin
// ❌ val allowedOrigins: String   →   allowedOrigins.split(",")
// ✅
data class CorsProperties(val allowedOrigins: List<String>)
```

**CFG-11** — A duration property is a `java.time.Duration` with `@DurationUnit(ChronoUnit.X)` matching the unit it is written in, so the property name and its env key (`…Ms`, `FEIGN_READ_TIMEOUT_MS`) keep working with a plain number.

```kotlin
// yml: read-timeout-ms: ${FEIGN_READ_TIMEOUT_MS:5000}
data class FooClientProperties(
    @DurationUnit(ChronoUnit.MILLIS) val readTimeoutMs: Duration,
)
```

**CFG-12** — A value operators tune per environment is a property; anything else is a code constant. A property nobody changes between environments is a constant wearing a configuration costume.
