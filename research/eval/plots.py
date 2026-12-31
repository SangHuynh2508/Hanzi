"""Calibration figure: when a model says 80%, are 80% remembered?"""

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

INK, RULE, MARK = "#121212", "#D6D6D0", "#2F6DA8"


def plot_calibration(bins: dict, path) -> None:
    """bins: model -> 3 x 20 array of review count, sum of p, sum remembered."""
    plt.rcParams.update({"font.size": 10, "axes.edgecolor": RULE,
                         "axes.spines.top": False, "axes.spines.right": False})
    fig, axes = plt.subplots(1, len(bins), figsize=(9, 3.7), sharex=True, sharey=True,
                             layout="constrained")
    for ax, (name, (n, p, y)) in zip(axes, bins.items()):
        some = n >= 100  # fewer reviews are mostly noise
        ax.plot([0, 100], [0, 100], color=INK, linewidth=1, linestyle="--")
        ax.scatter(100 * p[some] / n[some], 100 * y[some] / n[some],
                   s=12 + 600 * n[some] / n.sum(), color=MARK, alpha=0.75,
                   edgecolor="white", linewidth=1)
        ax.set_title(name, loc="left", fontsize=11)
        ax.grid(color=RULE, linewidth=0.8)
        ax.set_axisbelow(True)
        ax.set_aspect("equal")
    axes[0].annotate("dự đoán đúng", (32, 32), xytext=(38, 22), color=INK, fontsize=9)
    axes[0].set_ylabel("Thực tế nhớ (%)")
    fig.supxlabel("Mô hình dự đoán nhớ (%). Chấm càng to thì càng nhiều lượt ôn", fontsize=10)
    fig.savefig(path, dpi=160)
    plt.close(fig)
