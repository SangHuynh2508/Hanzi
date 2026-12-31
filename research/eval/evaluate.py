"""FSRS-6, SM-2 and HLR on real Anki reviews: how good is their chance of recall?

Run: research/.venv/Scripts/python research/eval/evaluate.py
"""

import csv
import random
import statistics
import sys
from concurrent.futures import ProcessPoolExecutor
from datetime import datetime, timedelta, timezone
from pathlib import Path

import numpy as np
import pandas as pd
from fsrs import Card, Rating, Scheduler
from sklearn.metrics import log_loss, roc_auc_score, root_mean_squared_error

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from eval.load_revlogs import load_user, user_ids  # noqa: E402
from srs.hlr import HLR  # noqa: E402
from srs.sm2 import QUALITY, SM2, SM2State  # noqa: E402

FIGURES = Path(__file__).resolve().parents[1] / "figures"
METRICS = ("log_loss", "rmse_bins", "auc")
DAY0 = datetime(2000, 1, 1, tzinfo=timezone.utc)
WORKERS = 8


def split_users(users, test_share=0.2, seed=0):
    users = sorted(users)
    test = set(random.Random(seed).sample(users, round(len(users) * test_share)))
    return [u for u in users if u not in test], sorted(test)


def predict_fsrs(df: pd.DataFrame) -> np.ndarray:
    """Default parameters, as in the app. Rows must be grouped by card."""
    sched = Scheduler(enable_fuzzing=False)
    out, last, card = [], None, None
    for card_id, day, rating in zip(df.card_id, df.day_offset, df.rating):
        if card_id != last:
            last, card = card_id, Card(card_id=card_id, due=DAY0)
        t = DAY0 + timedelta(days=day)
        out.append(sched.get_card_retrievability(card, t))
        card, _ = sched.review_card(card, Rating(rating), t)
    return np.array(out, dtype=float)


def predict_sm2(df: pd.DataFrame) -> np.ndarray:
    model = SM2()
    out, last, state = [], None, None
    for card_id, day, rating in zip(df.card_id, df.day_offset, df.rating):
        if card_id != last:
            last, state = card_id, SM2State()
        out.append(model.p_recall(state, day))
        state = model.review(state, QUALITY[rating], day)
    return np.array(out, dtype=float)


def rmse_bins(df: pd.DataFrame, p: np.ndarray) -> float:
    """RMSE between mean prediction and share remembered, per bin of interval,
    number of reviews and lapses. Same bins as srs-benchmark:
    https://github.com/open-spaced-repetition/srs-benchmark/blob/d26d9790e28f0f68260fb6e1655355d67fc638f7/utils.py#L99-L126
    """

    def log_bin(x, scale, base, digits):
        x = np.asarray(x, dtype=float)
        exponent = np.floor(np.log(np.maximum(x, 1e-6)) / np.log(base))
        return np.where(x == 0, 0, np.round(scale * base**exponent, digits))

    bins = (
        pd.DataFrame(
            {
                "elapsed": log_bin(df.elapsed, 2.48, 3.62, 2),
                "i": log_bin(df.i, 1.99, 1.89, 0),
                "lapses": log_bin(df.lapses, 1.65, 1.73, 0),
                "y": df.y.to_numpy(),
                "p": p,
            }
        )
        .groupby(["elapsed", "i", "lapses"])
        .agg(y=("y", "mean"), p=("p", "mean"), n=("y", "size"))
    )
    return float(root_mean_squared_error(bins.y, bins.p, sample_weight=bins.n))


def metrics(df: pd.DataFrame, p: np.ndarray) -> dict[str, float]:
    return {
        "log_loss": float(log_loss(df.y, p, labels=[0, 1])),
        "rmse_bins": rmse_bins(df, p),
        "auc": float(roc_auc_score(df.y, p)) if df.y.nunique() == 2 else float("nan"),
    }


def _training_rows(user_id):
    df = load_user(user_id)
    return df.loc[df.i > 1, ["right", "wrong", "elapsed", "y"]].to_numpy()


def _evaluate_user(args):
    """Metrics of one test user, and counts per 5% of prediction for the plot."""
    user_id, theta, constant = args
    df = load_user(user_id)
    fsrs, sm2 = predict_fsrs(df), predict_sm2(df)
    asked = (df.i > 1).to_numpy()  # nobody can predict a first review
    df = df[asked]
    predictions = {
        "FSRS-6": fsrs[asked],
        "SM-2": sm2[asked],
        "HLR": 2 ** (-df.elapsed.to_numpy() / HLR(theta).half_life(df.right, df.wrong)),
        "constant": np.full(len(df), constant),
    }
    result, bins = {}, {}
    for name, p in predictions.items():
        result[name] = metrics(df, p)
        k = np.minimum((p * 20).astype(int), 19)
        bins[name] = np.array(
            [np.bincount(k, w, minlength=20) for w in (np.ones(len(p)), p, df.y)]
        )
    return len(df), result, bins


def main():
    train, test = split_users(user_ids())
    with ProcessPoolExecutor(WORKERS) as pool:
        rows = np.vstack(list(pool.map(_training_rows, train)))
        hlr = HLR()
        hlr.fit(rows)
        constant = rows[:, 3].mean()
        jobs = [(u, hlr.theta, constant) for u in test]
        results = list(pool.map(_evaluate_user, jobs))
    print(f"train: {len(train)} users, {len(rows)} reviews, "
          f"theta {hlr.theta.round(4).tolist()}, remembered {constant:.4f}")
    print(f"test: {len(test)} users, {sum(r[0] for r in results)} reviews")

    with open(FIGURES / "eval_summary.csv", "w", newline="") as f:
        out = csv.writer(f, lineterminator="\n")
        out.writerow(["model", *(c for k in METRICS for c in (k, f"{k}_ci95"))])
        for name in results[0][1]:
            line = [name]
            for k in METRICS:
                values = [r[1][name][k] for r in results]
                values = [v for v in values if not np.isnan(v)]
                ci = 1.96 * statistics.stdev(values) / len(values) ** 0.5
                line += [round(statistics.mean(values), 4), round(ci, 4)]
            out.writerow(line)
            print(line)
    for name in ("SM-2", "HLR", "constant"):
        wins = sum(r[1]["FSRS-6"]["log_loss"] < r[1][name]["log_loss"] for r in results)
        print(f"FSRS-6 has the lower log-loss than {name} for {wins}/{len(test)} users")

    from eval.plots import plot_calibration

    plot_calibration(
        {name: sum(r[2][name] for r in results) for name in ("FSRS-6", "SM-2", "HLR")},
        FIGURES / "eval_calibration.png",
    )


if __name__ == "__main__":
    main()
