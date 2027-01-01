#!/usr/bin/env python3
"""Fetch GitHub Downloads, Watchers & Stars and render XKCD hand-drawn SVGs."""

from __future__ import annotations

import argparse
import datetime as dt
import json
import math
import os
import pathlib
import random
import sys
import urllib.error
import urllib.request
from typing import Any

import matplotlib
matplotlib.use("Agg")

import matplotlib.font_manager as fm
import matplotlib.patheffects as patheffects
import matplotlib.pyplot as plt
import matplotlib.ticker as mticker
import numpy as np


ROOT_DIR = pathlib.Path(__file__).resolve().parents[2]
STATS_DIR = ROOT_DIR / ".github" / "stats"
HISTORY_FILE = STATS_DIR / "history.json"
DARK_SVG = STATS_DIR / "repo-stats-dark.svg"
LIGHT_SVG = STATS_DIR / "repo-stats-light.svg"

THEMES = {
    "dark": {
        "bg": "#0d1117",
        "ink": "#e6edf3",
        "muted": "#8b949e",
        "grid": "#30363d",
        "legend_bg": "#161b22",
        "downloads": "#10b981",
        "watchers": "#38bdf8",
        "stars": "#f59e0b",
    },
    "light": {
        "bg": "#ffffff",
        "ink": "#1f2328",
        "muted": "#57606a",
        "grid": "#d0d7de",
        "legend_bg": "#ffffff",
        "downloads": "#059669",
        "watchers": "#0284c7",
        "stars": "#d97706",
    },
}


def register_handdrawn_fonts() -> list[str]:
    """Register Humor Sans / xkcd fonts if present on disk and return font priority."""
    candidate_paths = [
        "/usr/share/fonts/truetype/humor-sans/Humor-Sans.ttf",
        "/usr/share/fonts/truetype/humor-sans/Humor-Sans-1.0.ttf",
        str(pathlib.Path.home() / ".local/share/fonts/xkcd-script.ttf"),
        str(pathlib.Path.home() / ".local/share/fonts/Humor-Sans.ttf"),
    ]
    for font_path in candidate_paths:
        if os.path.isfile(font_path):
            try:
                fm.fontManager.addfont(font_path)
            except Exception:
                pass
    return ["Humor Sans", "xkcd Script", "Comic Sans MS", "DejaVu Sans"]


def github_get_json(url: str, token: str | None) -> Any:
    headers = {
        "Accept": "application/vnd.github+json",
        "User-Agent": "pulse-hud-stats-bot",
        "X-GitHub-Api-Version": "2022-11-28",
    }
    if token:
        headers["Authorization"] = f"Bearer {token}"

    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=20) as resp:
        return json.loads(resp.read().decode("utf-8"))


def fetch_repo_metrics(repo: str, token: str | None) -> dict[str, Any]:
    repo_data = github_get_json(f"https://api.github.com/repos/{repo}", token)
    stars = int(repo_data.get("stargazers_count", 0))
    # subscribers_count is the real GitHub Watchers metric (watchers_count mirrors stars).
    watchers = int(repo_data.get("subscribers_count", 0))
    created_at = str(repo_data.get("created_at", ""))[:10]

    downloads = 0
    page = 1
    while True:
        releases = github_get_json(
            f"https://api.github.com/repos/{repo}/releases?per_page=100&page={page}",
            token,
        )
        if not releases:
            break
        for rel in releases:
            for asset in rel.get("assets", []) or []:
                downloads += int(asset.get("download_count", 0))
        if len(releases) < 100:
            break
        page += 1

    return {
        "created_at": created_at,
        "downloads": downloads,
        "watchers": watchers,
        "stars": stars,
    }


def load_history() -> dict[str, Any]:
    if HISTORY_FILE.is_file():
        try:
            data = json.loads(HISTORY_FILE.read_text(encoding="utf-8"))
            if isinstance(data, dict) and isinstance(data.get("daily"), list):
                return data
        except Exception:
            pass
    return {"repo": "", "created_at": "", "daily": []}


def upsert_today(history: dict[str, Any], repo: str, metrics: dict[str, Any], today_str: str) -> tuple[dict[str, Any], bool]:
    changed = False
    if history.get("repo") != repo:
        history["repo"] = repo
        changed = True
    if metrics.get("created_at") and history.get("created_at") != metrics["created_at"]:
        history["created_at"] = metrics["created_at"]
        changed = True

    daily_map: dict[str, dict[str, Any]] = {}
    for row in history.get("daily", []):
        if isinstance(row, dict) and row.get("date"):
            daily_map[str(row["date"])] = {
                "date": str(row["date"]),
                "downloads": int(row.get("downloads", 0)),
                "watchers": int(row.get("watchers", 0)),
                "stars": int(row.get("stars", 0)),
            }

    new_row = {
        "date": today_str,
        "downloads": int(metrics["downloads"]),
        "watchers": int(metrics["watchers"]),
        "stars": int(metrics["stars"]),
    }

    prev_row = daily_map.get(today_str)
    if prev_row != new_row:
        daily_map[today_str] = new_row
        changed = True

    history["daily"] = [daily_map[k] for k in sorted(daily_map.keys())]
    return history, changed


def format_short_date(iso_date: str) -> str:
    try:
        parsed = dt.date.fromisoformat(iso_date)
        return parsed.strftime("%b %d")
    except ValueError:
        return iso_date


def build_series(daily: list[dict[str, Any]]) -> tuple[list[str], list[int], list[int], list[int]]:
    if len(daily) == 1:
        row = daily[0]
        labels = ["Launch", format_short_date(row["date"])]
        downloads = [0, int(row["downloads"])]
        watchers = [0, int(row["watchers"])]
        stars = [0, int(row["stars"])]
        return labels, downloads, watchers, stars

    labels = [format_short_date(r["date"]) for r in daily]
    downloads = [int(r["downloads"]) for r in daily]
    watchers = [int(r["watchers"]) for r in daily]
    stars = [int(r["stars"]) for r in daily]
    return labels, downloads, watchers, stars


def render_chart(
    output_path: pathlib.Path,
    theme_name: str,
    repo: str,
    daily: list[dict[str, Any]],
    font_families: list[str],
) -> None:
    theme = THEMES[theme_name]
    labels, downloads, watchers, stars = build_series(daily)
    latest = daily[-1]

    # Deterministic hand-drawn wobble across runs
    random.seed(42)
    np.random.seed(42)

    x = np.arange(len(labels), dtype=float)
    max_val = max(max(downloads), max(watchers), max(stars), 1)
    y_top = max(5, int(math.ceil(max_val * 1.25)))
    y_bottom = -max(0.35, y_top * 0.04)

    with plt.xkcd(scale=0.85, length=105, randomness=1.6):
        plt.rcParams["font.family"] = font_families
        plt.rcParams["svg.fonttype"] = "path"
        plt.rcParams["path.effects"] = [
            patheffects.withStroke(linewidth=4.0, foreground=theme["bg"])
        ]

        fig, ax = plt.subplots(figsize=(8.6, 5.0), dpi=100)
        fig.patch.set_facecolor(theme["bg"])
        ax.set_facecolor(theme["bg"])

        # Subtle hand-drawn horizontal gridlines
        ax.yaxis.grid(True, linestyle="--", linewidth=0.9, color=theme["grid"], alpha=0.55)
        ax.set_axisbelow(True)

        marker_size = 6.5 if len(labels) <= 14 else 4.5

        ax.plot(
            x,
            downloads,
            color=theme["downloads"],
            linewidth=2.8,
            marker="o",
            markersize=marker_size,
            label=f"Downloads ({latest['downloads']})",
            zorder=4,
        )
        ax.plot(
            x,
            watchers,
            color=theme["watchers"],
            linewidth=2.5,
            marker="s",
            markersize=marker_size - 0.5,
            label=f"Watchers ({latest['watchers']})",
            zorder=3,
        )
        ax.plot(
            x,
            stars,
            color=theme["stars"],
            linewidth=2.5,
            marker="^",
            markersize=marker_size,
            label=f"Stars ({latest['stars']})",
            zorder=3,
        )

        # Direct hand-written callout on the latest non-zero points (avoid overlap at any scale)
        end_points = [
            (latest["downloads"], theme["downloads"]),
            (latest["watchers"], theme["watchers"]),
            (latest["stars"], theme["stars"]),
        ]
        used_norm: list[float] = []
        min_norm_gap = 0.085
        for val, color in end_points:
            if val <= 0:
                continue
            y_norm = float(val) / float(y_top)
            y_adj = y_norm
            while any(abs(y_adj - prev) < min_norm_gap for prev in used_norm):
                y_adj += min_norm_gap
            used_norm.append(y_adj)
            dy_pts = (y_adj - y_norm) * 240.0
            ax.annotate(
                f"{val:,}",
                xy=(x[-1], val),
                xytext=(8, dy_pts),
                textcoords="offset points",
                fontsize=11,
                color=color,
                fontweight="bold",
                va="center",
                zorder=5,
            )

        # Clean L-shaped hand-drawn axes
        ax.spines["top"].set_visible(False)
        ax.spines["right"].set_visible(False)
        ax.spines["left"].set_color(theme["ink"])
        ax.spines["bottom"].set_color(theme["ink"])
        ax.spines["left"].set_linewidth(2.0)
        ax.spines["bottom"].set_linewidth(2.0)

        ax.set_ylim(y_bottom, y_top)
        x_pad = 0.14 if len(labels) == 2 else max(0.2, (len(labels) - 1) * 0.05)
        ax.set_xlim(-x_pad * 0.45, (len(labels) - 1) + x_pad * 1.1)

        # Smart X tick spacing (at most 7 ticks so labels stay clean over long timelines)
        if len(labels) <= 7:
            tick_idx = list(range(len(labels)))
        else:
            tick_idx = sorted(set(np.linspace(0, len(labels) - 1, 7, dtype=int).tolist()))
        ax.set_xticks(tick_idx)
        ax.set_xticklabels([labels[i] for i in tick_idx], fontsize=11, color=theme["ink"])

        ax.yaxis.set_major_locator(mticker.MaxNLocator(nbins=5, integer=True, min_n_ticks=3))
        ax.yaxis.set_major_formatter(
            mticker.FuncFormatter(lambda v, _: "" if v < 0 else f"{int(round(v)):,}")
        )
        ax.tick_params(axis="both", colors=theme["ink"], labelsize=11, width=1.6, length=5)

        ax.set_xlabel("Date", fontsize=13, color=theme["ink"], labelpad=10)
        ax.set_ylabel("Count", fontsize=13, color=theme["ink"], labelpad=10)

        # Handwritten title & subtitle
        fig.text(
            0.5,
            0.945,
            "Pulse HUD — Repository Growth",
            ha="center",
            va="top",
            fontsize=17,
            color=theme["ink"],
        )
        fig.text(
            0.5,
            0.885,
            "Downloads, Watchers & Stars",
            ha="center",
            va="top",
            fontsize=11,
            color=theme["muted"],
        )

        # Hand-drawn legend box
        legend = ax.legend(
            loc="upper left",
            frameon=True,
            facecolor=theme["legend_bg"],
            edgecolor=theme["ink"],
            framealpha=0.95,
            fontsize=11,
            borderpad=0.7,
            handlelength=2.2,
        )
        legend.get_frame().set_linewidth(1.8)
        for text in legend.get_texts():
            text.set_color(theme["ink"])

        # Subtle footer signature
        fig.text(
            0.975,
            0.025,
            f"{repo}  |  Updated {latest['date']} UTC",
            ha="right",
            va="bottom",
            fontsize=9.5,
            color=theme["muted"],
        )

        fig.subplots_adjust(left=0.11, right=0.94, top=0.82, bottom=0.16)
        output_path.parent.mkdir(parents=True, exist_ok=True)
        fig.savefig(
            output_path,
            format="svg",
            facecolor=theme["bg"],
            edgecolor="none",
            metadata={"Date": None},
        )
        plt.close(fig)


def main() -> int:
    parser = argparse.ArgumentParser(description="Update Pulse HUD hand-drawn SVG stats charts.")
    parser.add_argument("--repo", default=os.environ.get("GITHUB_REPOSITORY", "1zetsubou/pulse-hud"))
    parser.add_argument("--force", action="store_true", help="Always regenerate SVG files.")
    args = parser.parse_args()

    token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    today_str = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%d")

    try:
        metrics = fetch_repo_metrics(args.repo, token)
    except urllib.error.HTTPError as exc:
        print(f"GitHub API error ({exc.code}): {exc.reason}", file=sys.stderr)
        return 1
    except Exception as exc:
        print(f"Failed to fetch GitHub metrics: {exc}", file=sys.stderr)
        return 1

    history = load_history()
    history, changed = upsert_today(history, args.repo, metrics, today_str)

    svgs_missing = (not DARK_SVG.is_file()) or (not LIGHT_SVG.is_file())
    if not changed and not svgs_missing and not args.force:
        print(
            f"No stat changes for {today_str} "
            f"(downloads={metrics['downloads']}, watchers={metrics['watchers']}, stars={metrics['stars']}). Skipping SVG regeneration."
        )
        return 0

    STATS_DIR.mkdir(parents=True, exist_ok=True)
    HISTORY_FILE.write_text(json.dumps(history, indent=2) + "\n", encoding="utf-8")

    fonts = register_handdrawn_fonts()
    render_chart(DARK_SVG, "dark", args.repo, history["daily"], fonts)
    render_chart(LIGHT_SVG, "light", args.repo, history["daily"], fonts)

    print(
        f"Updated stats charts for {args.repo} on {today_str}: "
        f"downloads={metrics['downloads']}, watchers={metrics['watchers']}, stars={metrics['stars']}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
