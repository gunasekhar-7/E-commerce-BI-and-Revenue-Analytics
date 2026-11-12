# Interview pack — how to talk about this project

**Purpose:** the questions this project invites, with answers short enough to say out loud and
specific enough to be checkable. Every figure quoted here is claim-marked and regenerable; every
"no" is as load-bearing as a "yes".

---

## 1. The ninety-second version

> I built a BI platform over two real public datasets that are deliberately kept apart: Olist's
> Brazilian marketplace for transactional revenue, and REES46's event log for funnel behaviour.
> It is a Postgres warehouse in layers — raw, staging, two star schemas, then marts — with 55
> automated gates, a Power BI semantic model, and an executive report where **every number is a
> database row that gets re-executed on every build**.
>
> The interesting part isn't the charts. It's that the data cannot answer several questions people
> assume it can: there is no cost data, so profit is a badged model with a stated band rather than
> an observation; there is no checkout event, so that funnel stage is blocked, not approximated.
> Deciding what *not* to claim was most of the work.

---

## 2. Questions they will actually ask

**"Why two star schemas instead of one?"**
Different retailers, different periods, no shared key. A single star would force a join that means
nothing — the funnel describes a store that has no relationship to the orders. So: separate schemas,
separate date dimensions, and a test that fails if one statement touches both. `docs/adr/0001`.

**"Where does profit come from if there's no cost data?"**
It doesn't come from the data. It comes from a stated assumption: a 25–45% band with a 35% central
case, category-invariant, badged `[MODELLED]`, and constrained at the database level so an unbadged
modelled figure can't exist. I'd rather show a labelled scenario than invent a COGS column.
`docs/adr/0002`, `reports/08_executive_report.md`.

**"Is the 3% repeat rate a problem you'd fix?"**
No — it's a property of this marketplace in this window, and I say so before anyone asks. What it
does change is where spend goes: retention campaigns aimed at a base that barely repeats are
expensive, so the recommendation is acquisition-first. That's a spend argument, not a prediction.

**"You found São Paulo and Rio differ on delivery. Did the delay cause the churn?"**
I didn't test that and I don't claim it. I claim a measured service gap on real revenue: 12.15%
late in Rio against 4.50% in São Paulo, on 13.29% versus 38.36% of revenue. Fixing a service gap is
justifiable on its own terms; claiming it causes churn would need a design this data doesn't have.
`docs/11_causality_statement.md`.

**"How do I know the report's numbers are right?"**
`mart.insight_claim` stores each sentence's value, provenance tag and the SQL that produced it.
`run_insights` re-executes all 25 and fails the build on any mismatch, missing object, missing file
or numeric sentence without a claim id. It also fails if a claim is registered but never cited — so
the register can't drift away from the report. `reports/10_insight_validation.md`.

**"What was your worst bug?"**
Two, both found by reconciliation rather than by reading code. First, a "leak" measure showed 2.62%
by counting undelivered orders when the governed definition said 0.65% — I'd used "not delivered"
instead of the lost-status group. Second, COGS was six cents off because the mart rounded per row
while the reconciliation rounded the sum. Both are in `docs/17_self_review.md`.

**"Did you actually run the Power BI file?"**
No, and that's a stated gap: the model, relationships and DAX measures are documented and
reconciled to SQL at zero variance, but there is no Power BI Desktop on this machine, so no `.pbix`
is committed and no screenshot is claimed. Two of the three DAX-to-SQL checks are structural rather
than executed. `docs/13_dax_measures.md`, assumption A-60.

**"What would you do with one more week?"**
Get the cost feed and the checkout/removal events — those two unlock the blocked KPIs and turn the
margin band into a measurement. Then a CI job running `run_all` against a throwaway Postgres, so the
clean-clone reproduction is continuous rather than a one-off.

---

## 3. Numbers to have ready (all claim-marked)

| Question | Answer | Claim |
|---|---|---|
| Revenue | 15,373,120.01 over 20 months, 96,211 delivered orders | C-01, C-02 |
| Average order value | 159.79 | C-04 |
| Category concentration | top 20% of categories = 76.33%; largest = 9.33% | C-05, C-06 |
| São Paulo vs Rio delivery | 4.50% vs 12.15% late | C-08, C-10 |
| Repeat behaviour | 3.00% repeat, 1.03 orders per customer, 97.00% at F=1 | C-11, C-12, C-13 |
| Second order within 90 days | 2.28% | C-14 |
| Funnel | 490,398 sessions; 8.451% to cart; 58.987% cart→purchase | C-20, C-21, C-22 |
| Session conversion | 4.964% | C-23 |
| Modelled margin | 35.0% central, band 25.0–45.0% | C-17–C-19 |

If asked for a number that is not on this list, the answer is "I'd have to pull it from the
register" — never a remembered figure.

---

## 4. Things not to say

- "I drove a 3% repeat rate" / "the delay caused churn" / "discounts increased volume" — none of
  these were tested. `docs/11_causality_statement.md`.
- "I built a 5-stage funnel" — three stages are observed; checkout and removal are blocked.
- "Real profit margin" — it is modelled and badged.
- "A live client engagement" — it is a public-dataset case study, always described that way.
- Any figure quoted to more precision than the register stores.
