"""Reads anki-revlogs-10k (see research/README.md for how to get it)."""

from pathlib import Path

import pandas as pd

REVLOGS = Path(__file__).resolve().parents[1] / "data/anki-revlogs-10k/revlogs"


def user_ids() -> list[int]:
    return sorted(int(p.name.split("=")[1]) for p in REVLOGS.glob("user_id=*"))


def load_user(user_id: int) -> pd.DataFrame:
    return prepare(
        pd.read_parquet(
            REVLOGS / f"user_id={user_id}/data.parquet",
            columns=["card_id", "day_offset", "rating"],
        )
    )


def prepare(df: pd.DataFrame) -> pd.DataFrame:
    """Reviews in time order -> grouped by card, with the history before each.

    Only the first review of a card per day is kept: right after seeing the
    answer, recall says little about memory.

    Adds elapsed (days, 0 on the first review), y (remembered), right, wrong,
    and i and lapses, which rmse_bins needs.
    """
    df = df.drop_duplicates(["card_id", "day_offset"])
    df = df.sort_values("card_id", kind="stable", ignore_index=True)
    card = df.card_id
    df["elapsed"] = df.groupby("card_id").day_offset.diff().fillna(0).astype(int)
    df["y"] = (df.rating > 1).astype(int)
    df["i"] = df.groupby("card_id").cumcount() + 1
    df["right"] = df.y.groupby(card).cumsum() - df.y
    df["wrong"] = df.i - 1 - df.right
    lapse = ((df.y == 0) & (df.elapsed > 0)).astype(int)
    df["lapses"] = lapse.groupby(card).cumsum() - lapse
    return df
