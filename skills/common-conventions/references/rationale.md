# Rationale

Why a rule exists. Each entry is named for the rule it explains.

## Test design

### TD-1 Choosing inputs and checking assertions

Partitioning and boundary analysis expose different faults from a decision table or a sequence of transitions. Pairwise selection compresses combinations of options. A known interaction involving more conditions needs its own case. [ISTQB Foundation syllabus §4.2](https://istqb.org/wp-content/uploads/2024/11/ISTQB_CTFL_Syllabus_v4.0.1.pdf) · [Kuhn, Kacker and Lei on combinatorial testing](https://www.nist.gov/publications/practical-combinatorial-testing)

A property expresses a guarantee across inputs. A model or a relation between outputs can supply an independent expectation. Shrinking finds a smaller example of a failure, and replaying the seed helps reproduce the exploration. [John Hughes on specifying properties](https://research.chalmers.se/publication/517894/file/517894_Fulltext.pdf) · [jqwik user guide](https://jqwik.net/docs/current/user-guide.html)

Test-driven development chooses a scenario and observes the test fail before making it pass. Mutation testing works in the other direction by introducing a small fault into a passing implementation. Both help answer which defect a test can detect. A surviving mutation merits a new assertion when its changed behavior matters to the caller. [Kent Beck on TDD](https://newsletter.kentbeck.com/p/canon-tdd) · [PIT on mutation outcomes](https://pitest.org/quickstart/basic_concepts/)
