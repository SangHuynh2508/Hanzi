"""SM-2 (Wozniak, 1990), the baseline FSRS is compared with.

Follows the author's own code, https://super-memory.com/english/ol/sm2source.htm:
- an interval uses EF from before the review;
- a failed review lowers EF too. The article (sm2.htm) says it should not, but
  the author's code and srs-benchmark both do.
"""

import math
from dataclasses import dataclass

MIN_EF = 1.3
MAX_INTERVAL = 36500  # days, same as py-fsrs

# Anki rating (Again, Hard, Good, Easy) -> SM-2 quality 0-5.
QUALITY = {1: 1, 2: 3, 3: 4, 4: 5}


@dataclass(frozen=True)
class SM2State:
    """[interval] and [last_review] are in days."""

    ef: float = 2.5
    repetitions: int = 0
    interval: int = 0
    last_review: float | None = None


class SM2:
    def review(self, state: SM2State, q: int, t: float) -> SM2State:
        """State after answering with quality q (0-5) on day t."""
        if not 0 <= q <= 5:
            raise ValueError(f"quality must be 0-5, got {q}")
        if q < 3:
            repetitions, interval = 0, 1
        else:
            repetitions = state.repetitions + 1
            if repetitions == 1:
                interval = 1
            elif repetitions == 2:
                interval = 6
            else:
                interval = math.floor(state.interval * state.ef + 0.5)
        ef = state.ef + 0.1 - (5 - q) * (0.08 + (5 - q) * 0.02)
        return SM2State(
            ef=max(MIN_EF, ef),
            repetitions=repetitions,
            interval=min(interval, MAX_INTERVAL),
            last_review=t,
        )

    def p_recall(self, state: SM2State, t: float) -> float:
        """Chance of remembering on day t; 0 for a card never reviewed.

        SM-2 itself predicts no probability. Our assumption: it aims at 90%
        on the due day, with exponential forgetting.
        """
        if state.last_review is None:
            return 0.0
        return 0.9 ** ((t - state.last_review) / state.interval)
