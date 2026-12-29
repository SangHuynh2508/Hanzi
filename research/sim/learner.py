"""A simulated learner whose real memory differs a little from what the app's
scheduler assumes (spec 9.3)."""

import math
import random
from datetime import datetime

from fsrs import DEFAULT_PARAMETERS, Card, Rating, Scheduler
from fsrs.fsrs import LOWER_BOUNDS_PARAMETERS, UPPER_BOUNDS_PARAMETERS


class Learner:
    """Memory follows FSRS-6 with parameters = default x log-normal noise.

    The app never sees these parameters: it schedules with the defaults, so
    its R and S are only estimates of what is kept here.
    """

    def __init__(self, seed: int = 0, sigma: float = 0.1):
        rnd = random.Random(f"parameters/{seed}")
        self.parameters = tuple(
            min(max(w * math.exp(rnd.gauss(0, sigma)), low), high)
            for w, low, high in zip(
                DEFAULT_PARAMETERS, LOWER_BOUNDS_PARAMETERS, UPPER_BOUNDS_PARAMETERS
            )
        )
        self._memory = Scheduler(self.parameters, enable_fuzzing=False)
        self._seed = seed
        self._cards: dict[int, Card] = {}
        self._luck: dict[int, random.Random] = {}

    def retrievability(self, card_id: int, t: datetime) -> float:
        """True chance of remembering now; 0 for a card never seen."""
        card = self._cards.get(card_id)
        return 0.0 if card is None else self._memory.get_card_retrievability(card, t)

    def recall(self, card_id: int, t: datetime) -> bool:
        """Draws whether the learner remembers.

        Each card has its own random stream. Its n-th review then gets the
        same luck whatever the order of the queue, so strategies are compared
        on equal terms.
        """
        luck = self._luck.setdefault(
            card_id, random.Random(f"recall/{self._seed}/{card_id}")
        )
        return luck.random() < self.retrievability(card_id, t)

    def review(self, card_id: int, rating: Rating, t: datetime) -> None:
        """The review changes the real memory too."""
        card = self._cards.get(card_id) or Card(card_id=card_id, due=t)
        self._cards[card_id], _ = self._memory.review_card(card, rating, t)
