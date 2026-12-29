"""Run: research/.venv/Scripts/python -m unittest discover -s research/tests"""

import sys
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path

from fsrs import DEFAULT_PARAMETERS, Card, Rating, Scheduler, State

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from sim.learner import Learner  # noqa: E402
from sim.simulate import paired_difference, simulate  # noqa: E402
from sim.strategies import (  # noqa: E402
    STRATEGIES,
    expected_gain,
    order_by_due,
    order_by_lowest_r,
    order_by_max_gain,
)

NOW = datetime(2026, 1, 31, 8, tzinfo=timezone.utc)


def card(card_id, stability, days_ago, due_days_ago, difficulty=5.0):
    return Card(
        card_id=card_id,
        state=State.Review,
        stability=stability,
        difficulty=difficulty,
        due=NOW - timedelta(days=due_days_ago),
        last_review=NOW - timedelta(days=days_ago),
    )


class Strategies(unittest.TestCase):
    def setUp(self):
        self.sched = Scheduler(enable_fuzzing=False)
        # R falls with days_ago / stability: 1 -> 20/20, 2 -> 12/2, 3 -> 25/10.
        self.cards = [card(1, 20, 20, 0), card(2, 2, 12, 10), card(3, 10, 25, 15)]

    def ids(self, cards):
        return [c.card_id for c in cards]

    def test_due_is_longest_overdue_first(self):
        self.assertEqual(self.ids(order_by_due(self.cards, NOW)), [3, 2, 1])

    def test_lowest_r_first(self):
        got = order_by_lowest_r(self.cards, NOW, self.sched)
        self.assertEqual(self.ids(got), [2, 3, 1])

    def test_max_gain_follows_the_formula(self):
        got = order_by_max_gain(self.cards, NOW, self.sched)
        gains = [expected_gain(c, NOW, self.sched) for c in got]
        self.assertEqual(gains, sorted(gains, reverse=True))
        c = self.cards[0]
        r = self.sched.get_card_retrievability(c, NOW)
        good = self.sched.review_card(c, Rating.Good, NOW)[0].stability
        again = self.sched.review_card(c, Rating.Again, NOW)[0].stability
        self.assertAlmostEqual(
            expected_gain(c, NOW, self.sched), r * good + (1 - r) * again - 20
        )

    def test_ties_go_to_the_earlier_due_then_the_lower_id(self):
        same = [card(9, 5, 10, 1), card(4, 5, 10, 1), card(7, 5, 10, 2)]
        for order in (order_by_lowest_r, order_by_max_gain):
            self.assertEqual(self.ids(order(same, NOW, self.sched)), [7, 4, 9])


class LearnerTest(unittest.TestCase):
    def test_parameters_differ_from_the_scheduler_but_stay_close(self):
        p = Learner(seed=1).parameters
        self.assertNotEqual(p, DEFAULT_PARAMETERS)
        self.assertEqual(p, Learner(seed=1).parameters)
        for mine, default in zip(p, DEFAULT_PARAMETERS):
            self.assertLess(abs(mine - default), 0.6 * default + 1e-9)

    def test_recall_frequency_matches_the_true_memory(self):
        learner = Learner(seed=3)
        n, t = 4000, NOW + timedelta(days=30)
        for i in range(n):
            learner.review(i, Rating.Good, NOW)
        p = learner.retrievability(0, t)
        self.assertTrue(0.5 < p < 0.9, p)
        seen = sum(learner.recall(i, t) for i in range(n)) / n
        self.assertAlmostEqual(seen, p, delta=0.03)


class Simulation(unittest.TestCase):
    SMALL = dict(n_cards=150, days=60, break_start=20, break_days=10, daily_limit=20)

    def test_order_does_not_matter_without_a_backlog(self):
        runs = [
            simulate(s, n_cards=150, days=50, break_days=0, daily_limit=10**6)
            for s in STRATEGIES
        ]
        self.assertGreater(runs[0]["total_reviews"], 300)
        for r in runs[1:]:
            self.assertEqual(r["total_reviews"], runs[0]["total_reviews"])
            self.assertAlmostEqual(r["total_r_day90"], runs[0]["total_r_day90"])
        self.assertEqual(runs[0]["days_to_clear_backlog"], 0)

    def test_same_seed_same_result_other_seed_differs(self):
        a = simulate("lowest_r", seed=1, **self.SMALL)
        self.assertEqual(a, simulate("lowest_r", seed=1, **self.SMALL))
        self.assertNotEqual(a, simulate("lowest_r", seed=2, **self.SMALL))

    def test_break_limit_and_backlog(self):
        r = simulate("due", seed=0, **self.SMALL)
        series = r["daily_series"]
        self.assertEqual(len(series), 60)
        self.assertTrue(all(d["reviews"] == 0 for d in series[20:30]))
        self.assertTrue(all(d["reviews"] <= 20 for d in series))
        self.assertGreater(series[30]["backlog"], 0)
        clear = r["days_to_clear_backlog"]
        self.assertEqual(series[30 + clear - 1]["backlog"], 0)
        self.assertTrue(all(d["backlog"] > 0 for d in series[30 : 30 + clear - 1]))
        self.assertEqual(r["total_reviews"], sum(d["reviews"] for d in series))

    def test_never_cleared_is_none(self):
        r = simulate("due", n_cards=200, days=32, break_start=20, break_days=10,
                     daily_limit=10)
        self.assertIsNone(r["days_to_clear_backlog"])


class Summary(unittest.TestCase):
    def test_paired_difference(self):
        # differences 1, 2, 3: mean 2, sd 1, t(2 df, 97.5%) = 4.303
        mean, half = paired_difference([2, 4, 6], [1, 2, 3])
        self.assertAlmostEqual(mean, 2)
        self.assertAlmostEqual(half, 4.303 / 3**0.5, places=2)


if __name__ == "__main__":
    unittest.main()
