"""Run: research/.venv/Scripts/python -m unittest discover -s research/tests"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from srs.sm2 import MAX_INTERVAL, QUALITY, SM2, SM2State  # noqa: E402


def run(qualities, state=SM2State()):
    """States after each review, every one done exactly on its due day."""
    states, t = [], 0
    for q in qualities:
        state = SM2().review(state, q, t)
        states.append(state)
        t += state.interval
    return states


class Review(unittest.TestCase):
    def test_three_perfect_answers(self):
        # q = 5 adds 0.1 to EF each time: 2.5 -> 2.6 -> 2.7 -> 2.8.
        # The third interval uses EF from before that review:
        # 6 x 2.7 = 16.2 -> 16.
        states = run([5, 5, 5])
        self.assertEqual([s.interval for s in states], [1, 6, 16])
        for state, ef in zip(states, [2.6, 2.7, 2.8]):
            self.assertAlmostEqual(state.ef, ef)

    def test_good_keeps_ef(self):
        # q = 4: 0.1 - 1 x (0.08 + 0.02) = 0. Intervals 1, 6, 15, 37.5 -> 38.
        states = run([4, 4, 4, 4])
        self.assertEqual([s.interval for s in states], [1, 6, 15, 38])
        self.assertAlmostEqual(states[-1].ef, 2.5)

    def test_hard_lowers_ef_but_keeps_counting(self):
        # q = 3: 0.1 - 2 x (0.08 + 0.04) = -0.14 -> EF 2.36.
        state = run([4, 4, 3])[-1]
        self.assertAlmostEqual(state.ef, 2.36)
        self.assertEqual((state.repetitions, state.interval), (3, 15))

    def test_forgetting_starts_over(self):
        # q = 1: 0.1 - 4 x (0.08 + 0.08) = -0.54 -> EF 1.96.
        # Then again 1 day, 6 days, 6 x 1.96 = 11.76 -> 12.
        states = run([4, 4, 4, 1, 4, 4, 4])
        self.assertEqual((states[3].repetitions, states[3].interval), (0, 1))
        self.assertAlmostEqual(states[3].ef, 1.96)
        self.assertEqual([s.interval for s in states[4:]], [1, 6, 12])

    def test_ef_never_below_1_3(self):
        # 2.5 -> 1.96 -> 1.42 -> 0.88, held at 1.3.
        states = run([1, 1, 1, 1])
        self.assertAlmostEqual(states[1].ef, 1.42)
        self.assertEqual([s.ef for s in states[2:]], [1.3, 1.3])

    def test_interval_is_capped(self):
        self.assertEqual(run([5] * 500)[-1].interval, MAX_INTERVAL)

    def test_quality_out_of_range_is_rejected(self):
        for q in (-1, 6):
            with self.assertRaises(ValueError):
                SM2().review(SM2State(), q, 0)

    def test_anki_ratings(self):
        self.assertEqual(QUALITY, {1: 1, 2: 3, 3: 4, 4: 5})


class Recall(unittest.TestCase):
    def test_curve(self):
        state = run([4, 4])[-1]  # reviewed on day 1, interval 6
        for t, p in [(1, 1.0), (7, 0.9), (13, 0.81)]:
            self.assertAlmostEqual(SM2().p_recall(state, t), p)

    def test_never_reviewed(self):
        self.assertEqual(SM2().p_recall(SM2State(), 5), 0.0)


if __name__ == "__main__":
    unittest.main()
