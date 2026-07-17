import matplotlib.pyplot as plt
import numpy as np


def signal_steps(width=55, idle=5, count=2, beg=0):
    assert count > 0
    a = []
    h = [0]

    t = beg

    for _ in range(count):
        a.append(t)
        a.append(t + idle)
        h.append(0)
        h.append(1)
        t += width + idle

    return np.array(a), np.array(h[:-1])


def main():
    plt.figure(figsize=(16, 8), dpi=70)

    # timing settings - S_SYNC and MIPI CSI2 data latency
    ssync_w = 55
    ssync_l = 5
    ssync_t = ssync_w + ssync_l
    csi2_w = 34.2
    csi2_l = ssync_t - csi2_w
    csi2_delay = 54.7

    N = 8  # number of s_sync pulses to draw
    S = 3  # power update on every `S` s_sync pulses
    T = 2  # draw the update line `T` times

    # draw the s_sync pulses
    x0, y0 = signal_steps(width=ssync_w, idle=ssync_l, count=N, beg=0)
    y0 = y0 / 2
    plt.step(x0, y0, where="pre", c="r", label="S_SYNC")

    # draw the MIPI data pulses
    x1, y1 = signal_steps(
        width=csi2_w, idle=csi2_l, count=N - 1, beg=ssync_t - csi2_l + csi2_delay
    )
    y1 = y1 / 2 - 0.7
    plt.step(x1, y1 / 1, where="pre", c="b", label="MIPI Data")

    # draw the power update timing
    x2 = ssync_t
    x3 = ssync_t + csi2_delay
    x4 = ssync_l + ssync_w / 2

    for i in range(T):
        plt.annotate(
            "data",
            xytext=(x2, y0[1] / 2),
            xy=(x3, y1[1] / 2),
            size=14,
            va="center",
            ha="right",
            arrowprops=dict(arrowstyle="simple"),
        )

        plt.axvline(x=x3 + csi2_w, linestyle="--", linewidth=2, color="g")

        plt.annotate(
            " power update", xy=(x3 + csi2_w, -0.1), size=14, ha="left", color="g"
        )

        for _ in range(S):
            plt.annotate(f"PL{i}", xy=(x4, 0.1), size=14, ha="left", color="b")
            x4 += ssync_t

        x2 += ssync_t * S
        x3 += ssync_t * S

    plt.suptitle("S_SYNC and MIPI Data Timing")

    plt.title(
        f"S_SYNC pulse width {ssync_w}us, low time {ssync_l}us / MIPI data delay {csi2_delay}us, burst time {csi2_w}us"
    )

    plt.xlabel("time (us)")
    plt.grid()
    plt.legend()
    plt.show()


if __name__ == "__main__":
    main()
