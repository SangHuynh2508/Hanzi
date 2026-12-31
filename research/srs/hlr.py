"""Half-life regression (Settles & Meeder, 2016), a trained baseline.

p = 2^(-elapsed / h), h = 2^(theta . x), x = [sqrt(1+right), sqrt(1+wrong), 1].

Only the counts of the original are used: its per-word weights do not apply to
cards that belong to one learner each.
"""

import numpy as np

LN2 = np.log(2)
MIN_HALF_LIFE = 15 / (24 * 60)  # 15 minutes in days, as in Duolingo's code
MAX_HALF_LIFE = 36500.0  # days; theirs is 274, too short for years of Anki


def _features(right, wrong) -> np.ndarray:
    right, wrong = np.broadcast_arrays(right, wrong)
    return np.stack(
        [np.sqrt(1 + right), np.sqrt(1 + wrong), np.ones(right.shape)], axis=-1
    )


class HLR:
    def __init__(self, theta=(0.0, 0.0, 0.0)):
        self.theta = np.array(theta, dtype=float)

    def half_life(self, right, wrong):
        """Days until recall drops to 50%. Takes numbers or arrays."""
        low, high = np.log2(MIN_HALF_LIFE), np.log2(MAX_HALF_LIFE)
        return 2 ** np.clip(_features(right, wrong) @ self.theta, low, high)

    def p_recall(self, history, elapsed_days: float) -> float:
        """history: ratings of the earlier reviews; 1 (Again) is forgotten."""
        wrong = sum(rating == 1 for rating in history)
        h = self.half_life(len(history) - wrong, wrong)
        return float(2 ** (-elapsed_days / h))

    def fit(self, rows, l2: float = 1e-3, max_steps: int = 100) -> None:
        """rows: (right, wrong, elapsed_days, remembered) of each review, with
        the counts from before it.

        Maximises the likelihood of what was remembered (log-loss). Duolingo
        fits a squared error because it has recall rates per session; one Anki
        review is only yes or no, which is also how srs-benchmark trains HLR.

        With u = ln(-ln p) = ln(elapsed ln 2) - ln 2 (theta . x) this is a
        linear model with a convex loss: Newton steps find the one best theta.
        """
        rows = np.asarray(rows, dtype=float)
        right, wrong, elapsed, remembered = rows.T
        if (elapsed <= 0).any():
            raise ValueError("elapsed_days must be positive")
        x = _features(right, wrong)
        offset = np.log(elapsed * LN2)

        def state(theta):
            m = np.exp(np.clip(offset - LN2 * (x @ theta), -30, 30))  # -ln p
            log_forget = np.log(-np.expm1(-m))
            loss = np.sum(np.where(remembered, m, -log_forget))
            return m, loss + l2 / 2 * theta @ theta

        theta = self.theta
        m, loss = state(theta)
        for _ in range(max_steps):
            forget = -np.expm1(-m)
            odds = m * np.exp(-m) / forget  # m p / (1 - p)
            gradient = LN2 * x.T @ np.where(remembered, -m, odds) + l2 * theta
            curve = np.where(remembered, m, odds * (m / forget - 1))
            hessian = LN2**2 * (x.T * curve) @ x + l2 * np.eye(3)
            step = np.linalg.solve(hessian, gradient)
            while True:
                new_m, new_loss = state(theta - step)
                if new_loss <= loss or np.abs(step).max() < 1e-9:
                    break
                step /= 2
            theta, m, loss = theta - step, new_m, new_loss
            if np.abs(step).max() < 1e-9:
                self.theta = theta
                return
        raise RuntimeError("HLR did not converge")
