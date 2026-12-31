"""Run: research/.venv/Scripts/python -m unittest discover -s research/tests"""

import sys
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path

import numpy as np
import pandas as pd
from fsrs import Card, Rating, Scheduler

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from eval.evaluate import (  # noqa: E402
    metrics,
    predict_fsrs,
    predict_sm2,
    rmse_bins,
    split_users,
)
from eval.load_revlogs import prepare  # noqa: E402


def reviews(*rows):
    return prepare(pd.DataFrame(rows, columns=["card_id", "day_offset", "rating"]))


class Prepare(unittest.TestCase):
    def test_history_before_each_review(self):
        df = reviews(
            (1, 0, 1), (2, 0, 3), (1, 0, 3),  # card 1 again the same day: dropped
            (1, 2, 1), (1, 5, 2), (2, 9, 4), (1, 9, 3),
        )
        card = df[df.card_id == 1]
        self.assertEqual(card.elapsed.tolist(), [0, 2, 3, 4])
        self.assertEqual(card.rating.tolist(), [1, 1, 2, 3])
        self.assertEqual(card.y.tolist(), [0, 0, 1, 1])
        self.assertEqual(card.right.tolist(), [0, 0, 0, 1])
        self.assertEqual(card.wrong.tolist(), [0, 1, 2, 2])
        # As in srs-benchmark, forgetting on the first review is not a lapse.
        self.assertEqual(card.lapses.tolist(), [0, 0, 1, 1])
        self.assertEqual(card.i.tolist(), [1, 2, 3, 4])
        self.assertEqual(df[df.card_id == 2].elapsed.tolist(), [0, 9])


class Metrics(unittest.TestCase):
    def frame(self, y, p):
        n = len(y)
        return pd.DataFrame(
            {"y": y, "elapsed": [1] * n, "i": [2] * n, "lapses": [0] * n}
        ), np.array(p, dtype=float)

    def test_perfect(self):
        m = metrics(*self.frame([0, 1, 1, 0], [0, 1, 1, 0]))
        self.assertAlmostEqual(m["log_loss"], 0)
        self.assertEqual(m["auc"], 1)
        self.assertEqual(m["rmse_bins"], 0)

    def test_always_half(self):
        m = metrics(*self.frame([0, 1, 1, 1], [0.5] * 4))
        self.assertAlmostEqual(m["log_loss"], np.log(2))
        self.assertEqual(m["auc"], 0.5)
        self.assertAlmostEqual(m["rmse_bins"], 0.25)  # one bin: 0.75 - 0.5

    def test_auc_needs_both_outcomes(self):
        self.assertTrue(np.isnan(metrics(*self.frame([1, 1], [0.9, 0.8]))["auc"]))

    def test_bins(self):
        # Intervals 4 and 13 share the bin [3.62, 13.1); 14 starts the next.
        # Errors: |0.5 - 0.9| over 2 reviews, |1 - 0.8| over 1.
        df = pd.DataFrame(
            {"y": [0, 1, 1], "elapsed": [4, 13, 14], "i": [2] * 3, "lapses": [0] * 3}
        )
        expected = np.sqrt((2 * 0.4**2 + 0.2**2) / 3)
        self.assertAlmostEqual(rmse_bins(df, np.array([0.9, 0.9, 0.8])), expected)


class Predict(unittest.TestCase):
    def test_sm2(self):
        # Good, Good: intervals 1 then 6. Reviewed 2 and 12 days later.
        p = predict_sm2(reviews((1, 0, 3), (1, 2, 3), (1, 14, 3)))
        np.testing.assert_allclose(p[1:], [0.9**2, 0.9**2])

    def test_fsrs_matches_py_fsrs(self):
        df = reviews((1, 0, 3), (1, 3, 1), (1, 4, 3), (2, 4, 4), (2, 30, 3))
        sched, start = Scheduler(enable_fuzzing=False), datetime(2026, 1, 1, tzinfo=timezone.utc)
        expected = []
        for _, rows in df.groupby("card_id"):
            card = Card()
            for row in rows.itertuples():
                t = start + timedelta(days=int(row.day_offset))
                expected.append(sched.get_card_retrievability(card, t))
                card, _ = sched.review_card(card, Rating(row.rating), t)
        np.testing.assert_allclose(predict_fsrs(df), expected)

    def test_answer_never_changes_its_own_prediction(self):
        history = [(1, 0, 3), (1, 3, 3), (1, 10, 3)]
        a, b = reviews(*history, (1, 20, 1)), reviews(*history, (1, 20, 4))
        for predict in (predict_fsrs, predict_sm2):
            np.testing.assert_array_equal(predict(a), predict(b))


class Split(unittest.TestCase):
    def test_users_are_never_in_both_parts(self):
        train, test = split_users(range(1, 200))
        self.assertEqual((len(train), len(test)), (159, 40))
        self.assertFalse(set(train) & set(test))
        self.assertEqual((train, test), split_users(range(1, 200)))


if __name__ == "__main__":
    unittest.main()
