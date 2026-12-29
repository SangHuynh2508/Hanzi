"""Figures of the backlog simulation."""

import statistics
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

NAMES = {"due": "Theo hạn", "lowest_r": "R thấp nhất", "max_gain": "Tăng S nhiều nhất"}
COLORS = {"due": "#4A4F57", "lowest_r": "#C62828", "max_gain": "#2F6DA8"}
LINES = {"due": "-", "lowest_r": "--", "max_gain": ":"}
INK, RULE = "#121212", "#D6D6D0"


def plot_all(results: dict, rows: list[dict], out: Path) -> None:
    plt.rcParams.update(
        {
            "font.size": 10,
            "axes.edgecolor": RULE,
            "axes.labelcolor": INK,
            "axes.spines.top": False,
            "axes.spines.right": False,
            "xtick.color": INK,
            "ytick.color": INK,
        }
    )
    _difference(rows, out / "backlog_total_r.png")
    _clear(rows, out / "backlog_days_to_clear.png")
    _daily(results, out / "backlog_daily.png")


def _scenarios(rows):
    return list(dict.fromkeys((r["break_days"], r["daily_limit"]) for r in rows))


def _difference(rows, path):
    """Totals differ far less than they vary, so plot the paired difference."""
    scenarios = _scenarios(rows)
    fig, ax = plt.subplots(figsize=(7.5, 4.2), layout="constrained")
    ax.axvline(0, color=COLORS["due"], linewidth=1)
    for strategy, shift in (("lowest_r", -0.13), ("max_gain", 0.13)):
        mine = [r for r in rows if r["strategy"] == strategy]
        ax.errorbar(
            [r["vs_due"] for r in mine],
            [i + shift for i in range(len(mine))],
            xerr=[r["vs_due_ci95"] for r in mine],
            fmt="o" if strategy == "lowest_r" else "s",
            color=COLORS[strategy],
            capsize=3,
            label=NAMES[strategy],
        )
    totals = {
        (r["break_days"], r["daily_limit"]): r["total_r_day90"]
        for r in rows
        if r["strategy"] == "due"
    }
    ax.set_yticks(
        range(len(scenarios)),
        [f"nghỉ {n} ngày, {k} lượt/ngày\n(theo hạn: {totals[n, k]:.0f} từ)"
         for n, k in scenarios],
    )
    ax.invert_yaxis()
    ax.set_xlabel("Số từ còn nhớ ở ngày 90, chênh so với xếp theo hạn (khoảng tin cậy 95%)")
    ax.grid(axis="x", color=RULE, linewidth=0.8)
    ax.set_axisbelow(True)
    fig.legend(loc="outside upper left", ncols=2, frameon=False)
    fig.savefig(path, dpi=160)
    plt.close(fig)


def _clear(rows, path):
    scenarios = _scenarios(rows)
    fig, ax = plt.subplots(figsize=(7.5, 3.8), layout="constrained")
    for j, strategy in enumerate(NAMES):
        mine = [r for r in rows if r["strategy"] == strategy]
        bars = ax.bar(
            [i + (j - 1) * 0.27 for i in range(len(mine))],
            [r["days_to_clear_mean"] or 0 for r in mine],
            width=0.25,
            color=COLORS[strategy],
            label=NAMES[strategy],
        )
        ax.bar_label(
            bars,
            [f"{r['days_to_clear_mean']}" if r["days_to_clear_mean"] else "chưa hết"
             for r in mine],
            padding=2,
            fontsize=8,
        )
    ax.set_xticks(
        range(len(scenarios)), [f"nghỉ {n}\n{k} lượt/ngày" for n, k in scenarios]
    )
    ax.set_ylabel("Số ngày để hết dồn bài")
    ax.grid(axis="y", color=RULE, linewidth=0.8)
    ax.set_axisbelow(True)
    fig.legend(loc="outside upper left", ncols=3, frameon=False)
    fig.savefig(path, dpi=160)
    plt.close(fig)


def _daily(results, path):
    """Mean reviews per day over the seeds, one panel per scenario."""
    breaks = sorted({k[1] for k in results})
    limits = sorted({k[2] for k in results})
    seeds = sorted({k[3] for k in results})
    fig, axes = plt.subplots(
        len(breaks), len(limits), figsize=(8.5, 7), sharex=True, sharey=True,
        layout="constrained",
    )
    for row, n in zip(axes, breaks):
        for ax, k in zip(row, limits):
            for strategy, name in NAMES.items():
                runs = [results[strategy, n, k, s]["daily_series"] for s in seeds]
                mean = [statistics.mean(d["reviews"] for d in day)
                        for day in zip(*runs)]
                ax.plot(mean, LINES[strategy], color=COLORS[strategy],
                        linewidth=1.6, label=name)
            ax.set_title(f"nghỉ {n} ngày, tối đa {k} lượt/ngày", loc="left", fontsize=10)
            ax.grid(axis="y", color=RULE, linewidth=0.8)
    fig.supxlabel("Ngày")
    fig.supylabel("Lượt ôn mỗi ngày (trung bình các seed)")
    fig.legend(*axes[0][0].get_legend_handles_labels(), loc="outside upper left",
               ncols=3, frameon=False)
    fig.savefig(path, dpi=160)
    plt.close(fig)
