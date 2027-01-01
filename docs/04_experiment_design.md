# 04. Experiment design

## Why an experiment

Customers whose first purchase has two or more items return at 2.90%, against 1.87% for single-item buyers, and
the gap holds after accounting for category, payment and delivery (odds ratio 1.43). That is an association.
It could mean a broader first basket makes people more likely to return. It could equally mean that engaged
customers are the ones who buy more. Only a randomised test can tell these apart.

## The intervention

For first-time buyers, show one relevant second-item suggestion at checkout. Control sees the normal checkout.

## Hypotheses

- **Primary.** H0: the share of first purchases with 2+ items is the same in treatment and control.
  H1: the shares differ (two-sided, 5% significance, 80% power).
- **Secondary.** H0: the 180-day repeat rate is the same in treatment and control. H1: the rates differ.

## Why the primary metric is the first basket, not retention

I first designed this around the 180-day repeat rate. The numbers showed that was the wrong primary metric.

| | Retention as primary | First basket as primary |
|---|---|---|
| Baseline | 1.98% | 10.91% (6,132 of 56,194 first purchases have 2+ items) |
| Sample to detect the target lift | 27,378 (+0.5 points) | 8,234 (+2 points) |
| Enrolment at 6,403 new customers a month | 4.3 months | about 6 weeks |
| Wait after enrolment | 180 days | none |
| Time to a result | about 10 months | about 6 weeks |

Value of the retention outcome alone: a +0.5 point lift on about 76,800 new customers a year is about 384 extra
returners. At an average second purchase of 149.98 reais, that is about 57,600 reais a year in goods sold, of
which the marketplace keeps only a commission. That does not justify a ten-month test by itself.

The checkout suggestion acts on the first basket directly, the result is visible immediately, and each accepted
suggestion is revenue whether or not the customer returns. A first purchase with 2+ items is worth 248.78 reais
on average against 148.37 for a single item, a gap of about 100 reais. If a +2 point lift moved about 1,540 first
purchases a year (2% of 76,800) into the multi-item group at that gap, it would add roughly 154,000 reais a year
in goods sold. That is an upper estimate: customers nudged into adding an item will probably add less than
customers who chose to buy several. Retention is kept as a secondary metric, read 180
days later on the same customers. That is what answers the causal question.

## Sample size

Two-proportion test, two-sided, alpha 0.05, power 0.80, equal arms:

`n per arm = [ z(a/2) * sqrt(2 * p * (1 - p)) + z(b) * sqrt(p1(1 - p1) + p2(1 - p2)) ]^2 / (p1 - p2)^2`

where p is the average of p1 and p2, z(a/2) = 1.960 and z(b) = 0.842.

**Primary metric (baseline 10.91%)**

| Lift to detect | Per arm | Total | Enrolment |
|---|---|---|---|
| +1.0 point | 15,869 | 31,738 | about 5 months |
| +1.5 points | 7,187 | 14,374 | about 10 weeks |
| **+2.0 points** | **4,117** | **8,234** | **about 6 weeks** |
| +3.0 points | 1,896 | 3,792 | about 18 days |

**Secondary metric (baseline 1.98%)**

| Lift to detect | Per arm | Total |
|---|---|---|
| +0.25 points | 51,756 | 103,512 |
| +0.50 points | 13,689 | 27,378 |
| +1.00 point | 3,796 | 7,592 |

Plan: size the test for +2 points on the primary metric (8,234 customers). If the true effect is smaller, the
test will not detect it, and the +1 point row shows what a larger test would need. With 8,234 customers the
secondary metric can only detect a lift of about 1 point, which is optimistic. So the retention read from this
test is directional. A firm answer on retention needs the test to keep running to about 27,000 customers.

## Design

- **Unit:** the customer, assigned at their first checkout, 50/50.
- **Eligibility:** first-time buyers only (no earlier delivered order).
- **Stratification:** by product category of the first item and by state (São Paulo or other), since both relate
  to the outcome.
- **Analysis:** intention to treat. Everyone shown the suggestion counts as treated, whether or not they accept,
  because customers who accept are different from those who do not.
- **Clean control:** control customers see no cross-sell at checkout during the test, and neither arm receives
  other retention campaigns.

## Guardrail metrics

| Metric | Why |
|---|---|
| Checkout completion rate | A suggestion must not distract people into abandoning the purchase |
| Cancellation and return rate of first orders | Added items that get sent back are not real sales |
| Review score of the first order | A low review had a small negative link to returning (odds ratio 0.80) |
| Average first-order value | Should rise if the suggestion works. Baseline: 148.37 reais for 1-item first purchases and 248.78 for 2+ item ones (medians 97.78 and 171.99) |
| Late-delivery rate | A second item from another seller can slow delivery |

## Duration and rollout

1. Week 1: 5% of first-time buyers, to check the feature works and guardrails are stable.
2. Weeks 2 to 7: full 50/50 until 8,234 customers are enrolled. Read the primary metric once, at the end.
3. Day 180 after the last enrolment: read the secondary metric.
4. If the primary metric wins and guardrails hold: roll out to 50%, then 100%, keeping a 10% holdout so the
   retention effect can still be measured on a larger sample.

## Risks and limits

- **The causal story may be wrong.** If engaged customers are simply the ones who buy more, the suggestion could
  raise basket size and leave retention unchanged. That would still be a useful result, and a commercial win on
  the primary metric.
- **Nudging unwanted items.** A suggestion that pushes people into purchases they regret would show up as
  cancellations, returns and lower reviews. The guardrails exist to catch this.
- **The historical data is from 2017-18.** Baselines must be re-measured before launch.
- **Category effects were not tested here.** Steering first-time buyers toward high-return categories is a
  separate experiment.
