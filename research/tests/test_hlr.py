"""Run: research/.venv/Scripts/python -m unittest discover -s research/tests"""

import sys
import unittest
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from srs.hlr import HLR, MAX_HALF_LIFE, MIN_HALF_LIFE  # noqa: E402


def simulated(theta, n, seed=1):
    """Reviews of learners whose memory follows HLR with these weights."""
    rnd = np.random.default_rng(seed)
    right, wrong = rnd.integers(0, 15, n), rnd.integers(0, 8, n)
    h = 2 ** (theta[0] * np.sqrt(1 + right) + theta[1] * np.sqrt(1 + wrong) + theta[2])
    elapsed = h * rnd.uniform(0.1, 2, n)
    remembered = rnd.random(n) < 2 ** (-elapsed / h)
    return np.column_stack([right, wrong, elapsed, remembered])


class Predict(unittest.TestCase):
    def test_zero_weights_mean_one_day_half_life(self):
        self.assertAlmostEqual(HLR().p_recall([], 1), 0.5)
        self.assertAlmostEqual(HLR().p_recall([3, 1, 4], 2), 0.25)

    def test_by_hand(self):
        # 3 remembered (Hard, Good, Easy), 0 forgotten: x = [sqrt 4, sqrt 1, 1].
        # h = 2^(1 x 2 - 1 x 1 + 1) = 4 days, so 8 days are 2 half-lives.
        self.assertAlmostEqual(HLR([1, -1, 1]).p_recall([2, 3, 4], 8), 0.25)
        # One Again more: x = [2, sqrt 2, 1], h = 2^(3 - 1.41421) = 3.00171.
        self.assertAlmostEqual(
            HLR([1, -1, 1]).p_recall([2, 1, 3, 4], 3.00171), 0.5, places=5
        )

    def test_half_life_stays_in_bounds(self):
        self.assertAlmostEqual(HLR([99, 0, 0]).half_life(500, 0), MAX_HALF_LIFE)
        self.assertAlmostEqual(HLR([0, -99, 0]).half_life(0, 500), MIN_HALF_LIFE)


class Fit(unittest.TestCase):
    def test_recovers_the_weights_behind_the_data(self):
        for theta in ([0.8, -0.5, 1.0], [2.5, -0.9, 2.7]):
            model = HLR()
            model.fit(simulated(theta, 50_000))
            np.testing.assert_allclose(model.theta, theta, atol=0.1)

    def test_result_does_not_depend_on_the_start(self):
        rows = simulated([0.8, -0.5, 1.0], 5_000)
        a, b = HLR(), HLR([2.0, 1.0, -3.0])
        a.fit(rows)
        b.fit(rows)
        np.testing.assert_allclose(a.theta, b.theta, atol=1e-6)

    def test_converges_when_memory_does_not_follow_the_model(self):
        # Real learners: the counts say little and some gaps last years.
        rnd = np.random.default_rng(2)
        rows = simulated([4.0, -2.0, 2.4], 5_000)
        rows[:, 2] = np.ceil(rnd.pareto(0.6, 5_000) * 2).clip(1, 3000)
        rows[:, 3] = rnd.random(5_000) < 0.8
        model = HLR()
        model.fit(rows, max_steps=30)
        self.assertTrue(np.isfinite(model.theta).all())

    def test_nothing_ever_forgotten_still_gives_finite_weights(self):
        rows = simulated([0.8, -0.5, 1.0], 200)
        rows[:, 1], rows[:, 3] = 0, 1
        model = HLR()
        model.fit(rows)
        self.assertTrue(np.isfinite(model.theta).all())
        self.assertGreater(model.p_recall([3], 1), 0.9)

    def test_same_day_reviews_are_rejected(self):
        with self.assertRaises(ValueError):
            HLR().fit([[1, 0, 0, 1]])


if __name__ == "__main__":
    unittest.main()
