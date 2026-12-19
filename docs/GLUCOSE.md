# Single-dose glucose accounting

For a new query, supply the dose, stomach amount, upper bound on all other unabsorbed material, and proposed minimum absorption. The four arguments are in grams. Use `unknown` when the only bound on the other pool comes from conservation.

```sh
lake exe nutriform glucose 75 15 unknown 50
lake exe nutriform glucose 75 15 10 50
lake exe nutriform glucose 75 15 10 61
lake exe nutriform glucose 75 76 10 50
```

| Inputs | Possible absorption | Verdict |
|---|---|---|
| 75 g dose, 15 g in stomach, no extra cap | [0, 60] g | Undetermined for ≥ 50 g |
| Same dose and stomach, other pool ≤ 10 g | [50, 60] g | Entailed for ≥ 50 g |
| Same inputs, higher threshold | [50, 60] g | Refuted for ≥ 61 g |
| 76 g remaining from 75 g | Empty | Inconsistent inputs |

These are synthetic scenarios. They make no claim about how fast a person absorbs glucose. The CLI accepts integers, finite decimals and fractions with a positive denominator, using exact rational arithmetic. Exit status 0 means a consistent query was evaluated, 1 means inconsistent inputs and 2 means invalid syntax. Read the verdict to distinguish entailment, refutation and uncertainty.

## Accounting and transfer rules

### Account for one dose

[Model.lean](../NutriForm/Model.lean) tracks the original dose at one instant. Every quantity is a rational number of grams of dose equivalent. Each portion belongs to exactly one pool.

| Symbol | Role |
|---|---|
| D | Initial ingested dose |
| S | Unabsorbed amount still in the stomach |
| A | Amount already absorbed from this dose |
| U | All other unabsorbed material, including any unabsorbed losses |
| C | Supplied upper bound on U |

`Feasible o a` asks whether there exists a value of U satisfying

$$
 D=S+A+U,\qquad S,A,U\ge0,\qquad U\le C.
$$

The model assumes exact D and S, no additional input, no return from absorption and no untracked sink. Absorbed material stays in the cumulative absorbed account regardless of later metabolism. A bound on intestinal contents alone would require a separate argument about any losses before it could serve as C. Plasma glucose concentration is outside this model.

[Bounds.lean](../NutriForm/Bounds.lean) proves `feasible_iff`. Inputs admit a state exactly when $0\le S\le D$ and $C\ge0$. For valid inputs the exact feasible set is

$$
 \boxed{\max(0,D-S-C)\le A\le D-S}.
$$

The proof constructs $U=D-S-A$ for each A inside the interval. This matters because a wide overestimate cannot demonstrate that two different physiological histories are possible. `endpoints` proves that both extremes are attainable. `interval_width` gives the width $\min(D-S,C)$. `feasible_unique_iff` shows that only a zero cap or a full dose still in the stomach determines A uniquely in this model.

### Relate the interval to histories

[Transit.lean](../NutriForm/Transit.lean) starts at $(S,U,A)=(D,0,0)$. A step first empties E grams from the stomach, then absorbs B grams from the available outside pool.

$$
 (S,U,A)\longmapsto(S-E,\ U+E-B,\ A+B).
$$

`Transit.run` rejects negative doses and steps outside $0\le E\le S$ or $0\le B\le U+E$. `run_prefix_invariants` proves nonnegativity and conservation at every accepted prefix. For instance, transfers of (35, 20) and (25, 30) from 75 g reach (15, 10, 50). Changing the second absorption to 41 g overdraws the available 40 g and fails.

The steps have no fitted rates or durations. In this abstraction all outside material is available for transfer. Any permanently lost material would need a separate irreversible pool to model its later behavior. `feasible_iff_exists_run` proves that the endpoints permitted by accounting are exactly those reachable by some allowed schedule. Adding rate limits or elapsed time would require revisiting this equivalence.

## Decide a claim and explain the answer

[Checker.lean](../NutriForm/Checker.lean) decides a query of the form $x\ge t$. [Reasoning.lean](../NutriForm/Reasoning.lean) defines `Verdict.Means` independently of the algorithm using a predicate for possible values.

| Verdict | Mathematical obligation |
|---|---|
| `inconsistent` | No value is possible. |
| `entailed` | At least one value is possible and all possible values satisfy the claim. |
| `refuted` | At least one value is possible and all possible values fall below the threshold. |
| `undetermined` | A compatible value exists on each side of the decision. |

`classify_correct` applies to any predicate with a proof of `ExactBounds`. An empty set can be represented by `none` or a reversed interval. A nonempty interval includes both endpoints. A model with gaps in its feasible set needs a different representation or a separate proof before reusing this interface.

`check_correct` connects the decision procedure to glucose accounting for every rational observation and threshold. [Glucose.lean](../NutriForm/Glucose.lean) strengthens the interpretation to histories via `check_runs`.

- `baseline_undetermined` proves the existence of compatible histories below 50 g and at or above 50 g.
- `measured_entailed` proves that at least one history exists and all compatible histories reach 50 g or more under the 10 g cap.
- `cap_threshold` proves necessity and sufficiency. With D = 75 and S = 15, every compatible history reaches at least 50 g **if and only if** the nonnegative cap C is at most 10 g. Even a slightly weaker upper bound loses that guarantee.

The last theorem identifies a measurement requirement. A researcher can ask whether an experiment can actually supply that bound and whether its error budget covers all relevant losses.
