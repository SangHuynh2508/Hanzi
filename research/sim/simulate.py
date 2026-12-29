"""Backlog simulation (spec 9.3): which order is best after a break?

Run the whole grid from the repo root (some seconds):
    research/.venv/Scripts/python research/sim/simulate.py

Writes research/figures/backlog_*.csv and *.png.
"""

import csv
import statistics
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from datetime import datetime, timedelta, timezone
from itertools import product
from pathlib import Path

from fsrs import Card, Rating, Scheduler

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from sim.learner import Learner  # noqa: E402
from sim.strategies import STRATEGIES  # noqa: E402

START = datetime(2026, 1, 1, 8, tzinfo=timezone.utc)
BREAKS = (7, 14, 30)
LIMITS = (50, 100)
SEEDS = range(20)
FIGURES = Path(__file__).resolve().parents[1] / "figures"


def simulate(
    strategy: str,
    n_cards: int = 1000,
    days: int = 90,
    break_start: int = 30,
    break_days: int = 14,
    daily_limit: int = 100,
    new_per_day: int = 10,
    seed: int = 0,
) -> dict:
    """One learner, one session a day at the same hour, none in the break.

    The queue is the app's: due cards in the order of [strategy], then up to
    [new_per_day] new cards, all cut at [daily_limit]. A new card is rated
    Good, an old one Good if remembered, else Again. A card with a step of
    some minutes (new or forgotten) comes back in the next day's session.
    """
    order = STRATEGIES[strategy]
    app = Scheduler(enable_fuzzing=False)
    learner = Learner(seed)
    cards: dict[int, Card] = {}
    series = []
    for day in range(days):
        t = START + timedelta(days=day)
        due = [c for c in cards.values() if c.due <= t]
        if break_start <= day < break_start + break_days:
            series.append({"day": day, "reviews": 0, "new": 0, "backlog": len(due)})
            continue
        session = order(due, t, app)[:daily_limit]
        for card in session:
            good = learner.recall(card.card_id, t)
            _answer(card, Rating.Good if good else Rating.Again, t, app, learner, cards)
        room = min(new_per_day, daily_limit - len(session), n_cards - len(cards))
        for _ in range(room):
            card = Card(card_id=len(cards), due=t)
            _answer(card, Rating.Good, t, app, learner, cards)
        series.append(
            {
                "day": day,
                "reviews": len(session) + room,
                "new": room,
                "backlog": len(due) - len(session),
            }
        )

    end = START + timedelta(days=days)
    return {
        # Expected number of words remembered at the end, by the true memory.
        "total_r_day90": sum(learner.retrievability(i, end) for i in cards),
        "learned": len(cards),
        "days_to_clear_backlog": _days_to_clear(series, break_start, break_days),
        "total_reviews": sum(d["reviews"] for d in series),
        "daily_series": series,
    }


def _answer(card, rating, t, app, learner, cards):
    cards[card.card_id], _ = app.review_card(card, rating, t)
    learner.review(card.card_id, rating, t)


def _days_to_clear(series, break_start, break_days) -> int | None:
    """Sessions after the break until none is left waiting; None = never."""
    if break_days == 0:
        return 0
    for i, d in enumerate(series[break_start + break_days :], start=1):
        if d["backlog"] == 0:
            return i
    return None


# Two-sided 95% points of Student's t for 1..30 degrees of freedom.
_T95 = (
    12.706, 4.303, 3.182, 2.776, 2.571, 2.447, 2.365, 2.306, 2.262, 2.228,
    2.201, 2.179, 2.160, 2.145, 2.131, 2.120, 2.110, 2.101, 2.093, 2.086,
    2.080, 2.074, 2.069, 2.064, 2.060, 2.056, 2.052, 2.048, 2.045, 2.042,
)  # fmt: skip


def paired_difference(a, b) -> tuple[float, float]:
    """Mean of a - b over the same seeds, and half its 95% interval."""
    d = [x - y for x, y in zip(a, b, strict=True)]
    half = _T95[len(d) - 2] * statistics.stdev(d) / len(d) ** 0.5
    return statistics.mean(d), half


def _run(job):
    strategy, break_days, limit, seed = job
    result = simulate(strategy, break_days=break_days, daily_limit=limit, seed=seed)
    return job, result


def run_grid(workers: int = 6) -> dict:
    jobs = list(product(STRATEGIES, BREAKS, LIMITS, SEEDS))
    with ProcessPoolExecutor(workers) as pool:
        return dict(pool.map(_run, jobs, chunksize=4))


def summarise(results: dict) -> list[dict]:
    rows = []
    for break_days, limit, strategy in product(BREAKS, LIMITS, STRATEGIES):
        runs = [results[strategy, break_days, limit, s] for s in SEEDS]
        base = [results["due", break_days, limit, s] for s in SEEDS]
        diff, half = paired_difference(
            [r["total_r_day90"] for r in runs], [r["total_r_day90"] for r in base]
        )
        cleared = [
            r["days_to_clear_backlog"]
            for r in runs
            if r["days_to_clear_backlog"] is not None
        ]
        rows.append(
            {
                "break_days": break_days,
                "daily_limit": limit,
                "strategy": strategy,
                "total_r_day90": round(_mean(runs, "total_r_day90"), 1),
                "vs_due": round(diff, 1) + 0.0,  # no "-0.0"
                "vs_due_ci95": round(half, 1),
                "learned": round(_mean(runs, "learned"), 1),
                "total_reviews": round(_mean(runs, "total_reviews"), 1),
                "seeds_cleared": len(cleared),
                "days_to_clear_mean": (
                    round(statistics.mean(cleared), 1) if cleared else ""
                ),
            }
        )
    return rows


def _mean(runs, key):
    return statistics.mean(r[key] for r in runs)


def write_csv(path: Path, rows: list[dict]) -> None:
    with open(path, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, rows[0].keys(), lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def main() -> None:
    began = time.perf_counter()
    results = run_grid()
    FIGURES.mkdir(exist_ok=True)
    write_csv(
        FIGURES / "backlog_runs.csv",
        [
            {"strategy": s, "break_days": n, "daily_limit": k, "seed": seed}
            | {key: v for key, v in r.items() if key != "daily_series"}
            for (s, n, k, seed), r in results.items()
        ],
    )
    rows = summarise(results)
    write_csv(FIGURES / "backlog_summary.csv", rows)

    from sim.plots import plot_all  # matplotlib is slow to import in workers

    plot_all(results, rows, FIGURES)
    for r in rows:
        print(*(f"{v!s:>9}" for v in r.values()))
    print(f"{len(results)} runs in {time.perf_counter() - began:.0f} s")


if __name__ == "__main__":
    main()
