"""Export the order each backlog strategy gives, for the Dart port (L13).

`test/data/srs/review_queue_builder_test.dart` requires `ReviewQueueBuilder`
to return the same order as `sim/strategies.py`.

Usage (from repo root):
    research/.venv/Scripts/python research/export_strategy_vectors.py test/fixtures/strategy_vectors.json
"""

import json
import random
import sys
from datetime import datetime, timedelta, timezone

from fsrs import Card, Scheduler, State

from sim.strategies import STRATEGIES

NOW = datetime(2026, 1, 31, 8, tzinfo=timezone.utc)


def cards() -> list[Card]:
    rnd = random.Random(0)
    out = []
    for i in range(40):
        stability = round(rnd.uniform(0.5, 60), 3)
        interval = max(1, round(stability))
        overdue = rnd.randint(0, 45)
        relearning = i % 10 == 0
        out.append(
            Card(
                card_id=i,
                state=State.Relearning if relearning else State.Review,
                step=0 if relearning else None,
                stability=stability,
                difficulty=round(rnd.uniform(1, 10), 3),
                due=NOW - timedelta(days=overdue),
                last_review=NOW - timedelta(days=overdue + interval),
            )
        )
    # Same memory: 41 is due first, then 40 before 42 by id.
    for i, overdue in ((42, 3), (40, 3), (41, 4)):
        out.append(
            Card(
                card_id=i, state=State.Review, stability=8.0, difficulty=5.0,
                due=NOW - timedelta(days=overdue),
                last_review=NOW - timedelta(days=12),
            )
        )
    return out


def main(path: str) -> None:
    sched, deck = Scheduler(enable_fuzzing=False), cards()
    data = {
        "now": NOW.isoformat(),
        "cards": [
            {
                "id": c.card_id,
                "state": c.state.value,
                "step": c.step,
                "stability": c.stability,
                "difficulty": c.difficulty,
                "due": c.due.isoformat(),
                "last_review": c.last_review.isoformat(),
            }
            for c in deck
        ],
        "orders": {
            name: [c.card_id for c in order(deck, NOW, sched)]
            for name, order in STRATEGIES.items()
        },
    }
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, indent=1)
    print(f"wrote {len(deck)} cards to {path}")


if __name__ == "__main__":
    main(sys.argv[1])
