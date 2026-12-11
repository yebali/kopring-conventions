# Test Design

**Owns:** Which cases a test covers: input partitions and boundaries, decision tables, state transitions and invariants. **Read when:** Choosing cases for new or changed behavior, or judging whether existing cases would expose a mistake.

How a test is written — names, assertions, fixtures, the test framework — belongs to the convention skill of its language.

## 1. Hard Rules

| ID | Rule | Detail |
|---|---|---|
| TD-1 | Choose cases from the changed behavior's input partitions, interacting conditions or state transitions. Check the outcome and any effects the contract promises on rejection | [§2](#2-choosing-cases) |

## 2. Choosing cases

**TD-1** — Start with the observable rule and its owner. Derive expected results from the contract, a worked example or an independent model, never from running the code. Choose the technique that exposes the likely mistake.

| Behavior | Cases to exercise |
|---|---|
| A value changes meaning at a limit | Partition inputs by expected behavior, including invalid inputs. Pick a representative from each relevant partition. At a risky cutoff, use the cutoff and its nearest representable neighbors in the input's unit. Consider an empty collection, duplicates, missing versus explicit null, precision or overflow when they change the outcome |
| Several conditions decide an outcome | Make a decision table. Cover each feasible decision rule. Collapse rows only where a condition cannot affect the outcome. Hold other inputs valid when isolating a rejection. If simultaneous failures have a defined precedence, include a row that distinguishes it. Pairwise sampling can reduce a large matrix of options. Include known three-way or higher interactions explicitly |
| An event's meaning depends on prior state | Exercise the public calls in order. Include the allowed transition, a relevant forbidden transition and a repeat or retry if the contract defines one. Check the final state and promised effects, including what must be preserved, released or delivered only once after partial failure |
| Many inputs share a guarantee | Use an invariant, a relation between operations, or a simpler reference model as the oracle. Enumerate a small finite space when cheap. For a large space, use bounded generated cases and keep explicit examples for critical edges |

Exercise the broad set at the cheapest layer that actually makes the decision. Keep a representative integration check where binding, storage, transactions or delivery changes the outcome. A business rule enforced by the database needs the real database for its decisive cases.

For a bug fix, reproduce the reported failure through the public boundary and check that the test fails for that reason on the faulty implementation when available. For a high-risk assertion whose strength is unclear, try a targeted mutation in isolation, such as making an inclusive bound exclusive or dropping a cleanup operation. Investigate a surviving change when it breaks a promised behavior. Keep the regression case and restore the original implementation after the experiment.
