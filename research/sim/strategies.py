"""Three ways to order due cards (spec 9.3). Ties go to the earlier due, then
the lower card id, so the Dart port in L13 can be compared one to one."""

from datetime import datetime

from fsrs import Card, Rating, Scheduler


def order_by_due(cards: list[Card], t: datetime, sched: Scheduler | None = None):
    """Longest overdue first: what the app does today."""
    return sorted(cards, key=_tie)


def order_by_lowest_r(cards: list[Card], t: datetime, sched: Scheduler):
    """Most likely forgotten first."""
    return sorted(cards, key=lambda c: (sched.get_card_retrievability(c, t), *_tie(c)))


def order_by_max_gain(cards: list[Card], t: datetime, sched: Scheduler):
    """Largest expected growth of stability first."""
    return sorted(cards, key=lambda c: (-expected_gain(c, t, sched), *_tie(c)))


def expected_gain(card: Card, t: datetime, sched: Scheduler) -> float:
    """R * S'(Good) + (1 - R) * S'(Again) - S, as in SrsScheduler (Dart)."""
    r = sched.get_card_retrievability(card, t)
    good = sched.review_card(card, Rating.Good, t)[0].stability
    again = sched.review_card(card, Rating.Again, t)[0].stability
    return r * good + (1 - r) * again - card.stability


def _tie(card: Card):
    return card.due, card.card_id


STRATEGIES = {
    "due": order_by_due,
    "lowest_r": order_by_lowest_r,
    "max_gain": order_by_max_gain,
}
