#!/usr/bin/env python3
"""Fetch GitHub Downloads, Watchers & Stars and render hand-drawn pen-stroke SVGs.

Zero external dependencies (Python 3 stdlib only). Works locally and in GitHub Actions.
"""

from __future__ import annotations

import argparse
import base64
import datetime as dt
import html
import json
import math
import os
import pathlib
import random
import sys
import urllib.error
import urllib.request
from typing import Any


ROOT_DIR = pathlib.Path(__file__).resolve().parents[2]
SCRIPT_DIR = pathlib.Path(__file__).resolve().parent
FONT_FILE = SCRIPT_DIR / "patrick-hand-latin.woff2"
STATS_DIR = ROOT_DIR / ".github" / "stats"
HISTORY_FILE = STATS_DIR / "history.json"
DARK_SVG = STATS_DIR / "repo-stats-dark.svg"
LIGHT_SVG = STATS_DIR / "repo-stats-light.svg"

WIDTH = 840
HEIGHT = 480
PLOT_LEFT = 84.0
PLOT_RIGHT = 786.0
PLOT_TOP = 86.0
PLOT_BOTTOM = 402.0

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
    # subscribers_count is the real GitHub Watchers count (watchers_count mirrors stars).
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


def upsert_today(
    history: dict[str, Any], repo: str, metrics: dict[str, Any], today_str: str
) -> tuple[dict[str, Any], bool]:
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

    if daily_map.get(today_str) != new_row:
        daily_map[today_str] = new_row
        changed = True

    history["daily"] = [daily_map[k] for k in sorted(daily_map.keys())]
    return history, changed


def format_short_date(iso_date: str) -> str:
    try:
        return dt.date.fromisoformat(iso_date).strftime("%b %d")
    except ValueError:
        return iso_date


def build_series(
    daily: list[dict[str, Any]]
) -> tuple[list[str], list[int], list[int], list[int]]:
    if len(daily) == 1:
        row = daily[0]
        return (
            ["Launch", format_short_date(row["date"])],
            [0, int(row["downloads"])],
            [0, int(row["watchers"])],
            [0, int(row["stars"])],
        )

    return (
        [format_short_date(r["date"]) for r in daily],
        [int(r["downloads"]) for r in daily],
        [int(r["watchers"]) for r in daily],
        [int(r["stars"]) for r in daily],
    )


def nice_y_scale(max_val: int) -> tuple[int, list[int]]:
    """Compute a clean integer Y upper bound and ~5 human-readable tick values."""
    target = max(5, int(math.ceil(max_val * 1.25)))
    raw_step = target / 5.0
    mag = 10 ** math.floor(math.log10(max(raw_step, 1.0)))
    norm = raw_step / mag
    if norm <= 1.0:
        step = int(1 * mag)
    elif norm <= 2.0:
        step = int(2 * mag)
    elif norm <= 2.5:
        step = max(1, int(round(2.5 * mag)))
    elif norm <= 5.0:
        step = int(5 * mag)
    else:
        step = int(10 * mag)
    step = max(1, step)
    y_max = int(math.ceil(target / step) * step)
    ticks = list(range(0, y_max + 1, step))
    return y_max, ticks


def fmt(v: float) -> str:
    return f"{v:.2f}"


def rough_segment_path(
    x1: float,
    y1: float,
    x2: float,
    y2: float,
    rng: random.Random,
    roughness: float = 1.25,
    bowing: float = 1.0,
) -> str:
    """Generate one organic hand-drawn cubic Bezier pen stroke between two points."""
    dx = x2 - x1
    dy = y2 - y1
    length = math.hypot(dx, dy)
    if length < 0.01:
        return f"M {fmt(x1)} {fmt(y1)}"

    max_off = min(roughness * 1.75, length * 0.08)
    nx = -dy / length
    ny = dx / length
    bow = bowing * rng.uniform(-1.0, 1.0) * min(2.6, length * 0.012)

    sx = x1 + rng.uniform(-max_off, max_off) * 0.55
    sy = y1 + rng.uniform(-max_off, max_off) * 0.55
    ex = x2 + rng.uniform(-max_off, max_off) * 0.55
    ey = y2 + rng.uniform(-max_off, max_off) * 0.55

    t1 = 0.33 + rng.uniform(-0.06, 0.06)
    t2 = 0.67 + rng.uniform(-0.06, 0.06)
    c1x = x1 + dx * t1 + nx * (bow + rng.uniform(-max_off, max_off) * 0.7)
    c1y = y1 + dy * t1 + ny * (bow + rng.uniform(-max_off, max_off) * 0.7)
    c2x = x1 + dx * t2 + nx * (bow + rng.uniform(-max_off, max_off) * 0.7)
    c2y = y1 + dy * t2 + ny * (bow + rng.uniform(-max_off, max_off) * 0.7)

    return f"M {fmt(sx)} {fmt(sy)} C {fmt(c1x)} {fmt(c1y)}, {fmt(c2x)} {fmt(c2y)}, {fmt(ex)} {fmt(ey)}"


def rough_line_svg(
    x1: float,
    y1: float,
    x2: float,
    y2: float,
    color: str,
    width: float,
    rng: random.Random,
    roughness: float = 1.2,
    double_stroke: bool = True,
    opacity: float = 1.0,
    dasharray: str | None = None,
) -> str:
    dash = f' stroke-dasharray="{dasharray}"' if dasharray else ""
    d1 = rough_segment_path(x1, y1, x2, y2, rng, roughness=roughness)
    out = [
        f'<path d="{d1}" fill="none" stroke="{color}" stroke-width="{fmt(width)}" '
        f'stroke-linecap="round" stroke-linejoin="round" opacity="{fmt(opacity)}"{dash} />'
    ]
    if double_stroke:
        d2 = rough_segment_path(x1, y1, x2, y2, rng, roughness=roughness * 1.15, bowing=1.2)
        out.append(
            f'<path d="{d2}" fill="none" stroke="{color}" stroke-width="{fmt(width * 0.62)}" '
            f'stroke-linecap="round" stroke-linejoin="round" opacity="{fmt(opacity * 0.65)}"{dash} />'
        )
    return "\n".join(out)


def rough_curve_path(
    pts: list[tuple[float, float]], rng: random.Random, wobble: float = 1.4
) -> str:
    """Subdivide a polyline into subtle hand-tremor ink waves like xkcd / Rough.js."""
    if len(pts) < 2:
        return ""
    dense: list[tuple[float, float]] = []
    for i in range(len(pts) - 1):
        x1, y1 = pts[i]
        x2, y2 = pts[i + 1]
        dist = math.hypot(x2 - x1, y2 - y1)
        steps = max(4, int(dist / 24.0))
        dx = x2 - x1
        dy = y2 - y1
        nx = -dy / dist if dist > 0.01 else 0.0
        ny = dx / dist if dist > 0.01 else 0.0
        phase = rng.uniform(0.0, math.tau)
        freq = rng.uniform(1.1, 2.2)
        for s in range(steps):
            t = s / steps
            # Keep exact anchor proximity near segment endpoints while wobbling mid-span
            envelope = math.sin(math.pi * t)
            wave = math.sin(t * math.pi * freq + phase) * wobble * 0.85 * envelope
            jitter = rng.uniform(-wobble * 0.45, wobble * 0.45) * (0.35 + 0.65 * envelope)
            px = x1 + dx * t + nx * (wave + jitter)
            py = y1 + dy * t + ny * (wave + jitter)
            dense.append((px, py))
    dense.append(pts[-1])

    cmds = [f"M {fmt(dense[0][0])} {fmt(dense[0][1])}"]
    for i in range(1, len(dense) - 1):
        mx = (dense[i][0] + dense[i + 1][0]) * 0.5
        my = (dense[i][1] + dense[i + 1][1]) * 0.5
        cmds.append(f"Q {fmt(dense[i][0])} {fmt(dense[i][1])}, {fmt(mx)} {fmt(my)}")
    cmds.append(f"L {fmt(dense[-1][0])} {fmt(dense[-1][1])}")
    return " ".join(cmds)


def rough_series_svg(
    pts: list[tuple[float, float]],
    color: str,
    bg: str,
    width: float,
    rng: random.Random,
) -> str:
    d_main = rough_curve_path(pts, rng, wobble=1.55)
    d_second = rough_curve_path(pts, rng, wobble=1.85)
    return "\n".join(
        [
            # Classic XKCD background halo so overlapping ink lines read cleanly
            f'<path d="{d_main}" fill="none" stroke="{bg}" stroke-width="{fmt(width + 4.2)}" '
            f'stroke-linecap="round" stroke-linejoin="round" opacity="0.92" />',
            f'<path d="{d_main}" fill="none" stroke="{color}" stroke-width="{fmt(width)}" '
            f'stroke-linecap="round" stroke-linejoin="round" />',
            f'<path d="{d_second}" fill="none" stroke="{color}" stroke-width="{fmt(width * 0.55)}" '
            f'stroke-linecap="round" stroke-linejoin="round" opacity="0.62" />',
        ]
    )


def rough_rect_svg(
    x: float,
    y: float,
    w: float,
    h: float,
    fill: str,
    stroke: str,
    rng: random.Random,
) -> str:
    # Slightly organic filled paper panel + 4 hand-sketched sides with subtle overshoots
    over = 2.2
    parts = [
        f'<rect x="{fmt(x)}" y="{fmt(y)}" width="{fmt(w)}" height="{fmt(h)}" '
        f'rx="5" fill="{fill}" opacity="0.94" />',
        rough_line_svg(x - over, y, x + w + over, y, stroke, 1.8, rng, roughness=1.0),
        rough_line_svg(x + w, y - over, x + w, y + h + over, stroke, 1.8, rng, roughness=1.0),
        rough_line_svg(x + w + over, y + h, x - over, y + h, stroke, 1.8, rng, roughness=1.0),
        rough_line_svg(x, y + h + over, x, y - over, stroke, 1.8, rng, roughness=1.0),
    ]
    return "\n".join(parts)


def rough_marker_svg(
    cx: float, cy: float, kind: str, color: str, bg: str, rng: random.Random, r: float = 5.0
) -> str:
    if kind == "circle":
        # Hand-sketched dot: filled circle + slightly wobbly ink outline
        rx = r + rng.uniform(-0.35, 0.35)
        ry = r + rng.uniform(-0.35, 0.35)
        rot = rng.uniform(-12, 12)
        return (
            f'<ellipse cx="{fmt(cx)}" cy="{fmt(cy)}" rx="{fmt(rx)}" ry="{fmt(ry)}" '
            f'transform="rotate({fmt(rot)} {fmt(cx)} {fmt(cy)})" '
            f'fill="{color}" stroke="{bg}" stroke-width="2.0" />'
            f'<ellipse cx="{fmt(cx + rng.uniform(-0.4, 0.4))}" cy="{fmt(cy + rng.uniform(-0.4, 0.4))}" '
            f'rx="{fmt(rx + 0.3)}" ry="{fmt(ry - 0.2)}" fill="none" stroke="{color}" stroke-width="1.3" />'
        )
    if kind == "square":
        s = r * 1.65
        rot = rng.uniform(-6, 6)
        return (
            f'<rect x="{fmt(cx - s / 2)}" y="{fmt(cy - s / 2)}" width="{fmt(s)}" height="{fmt(s)}" '
            f'rx="1.2" transform="rotate({fmt(rot)} {fmt(cx)} {fmt(cy)})" '
            f'fill="{color}" stroke="{bg}" stroke-width="1.8" />'
        )
    # triangle (Stars)
    p1 = (cx + rng.uniform(-0.4, 0.4), cy - r * 1.15)
    p2 = (cx - r * 1.05, cy + r * 0.85)
    p3 = (cx + r * 1.05, cy + r * 0.85)
    pts = f"{fmt(p1[0])},{fmt(p1[1])} {fmt(p2[0])},{fmt(p2[1])} {fmt(p3[0])},{fmt(p3[1])}"
    return f'<polygon points="{pts}" fill="{color}" stroke="{bg}" stroke-width="1.8" stroke-linejoin="round" />'


def pen_nib_doodle_svg(x: float, y: float, accent: str, ink: str) -> str:
    """Small hand-drawn pen/sparkle emblem at bottom-left of the chart."""
    return (
        f'<g transform="translate({fmt(x)}, {fmt(y)})" stroke-linecap="round" stroke-linejoin="round">'
        f'<path d="M 2 14 L 12 4 L 16 8 L 6 18 L 1 19 Z" fill="none" stroke="{accent}" stroke-width="1.8" />'
        f'<path d="M 10 6 L 14 10" fill="none" stroke="{ink}" stroke-width="1.5" />'
        f'<path d="M 1 19 C 5 20, 9 18.5, 14 19.5" fill="none" stroke="{accent}" stroke-width="1.4" opacity="0.75" />'
        f"</g>"
    )


def load_embedded_font_css() -> str:
    if FONT_FILE.is_file():
        b64 = base64.b64encode(FONT_FILE.read_bytes()).decode("ascii")
        return (
            "@font-face{"
            "font-family:'Patrick Hand';"
            "font-style:normal;"
            "font-weight:400;"
            f"src:url(data:font/woff2;base64,{b64}) format('woff2');"
            "}"
        )
    return ""


def render_svg(
    output_path: pathlib.Path,
    theme_name: str,
    repo: str,
    daily: list[dict[str, Any]],
) -> None:
    theme = THEMES[theme_name]
    labels, downloads, watchers, stars = build_series(daily)
    latest = daily[-1]
    rng = random.Random(20270101)

    max_val = max(max(downloads), max(watchers), max(stars), 1)
    y_max, y_ticks = nice_y_scale(max_val)

    plot_w = PLOT_RIGHT - PLOT_LEFT
    plot_h = PLOT_BOTTOM - PLOT_TOP
    x_inset_left = 34.0
    x_inset_right = 46.0
    usable_w = plot_w - x_inset_left - x_inset_right
    y_zero_offset = 10.0  # Lift 0 slightly above axis spine so 0-lines stay visible
    usable_h = plot_h - y_zero_offset - 18.0

    def map_x(idx: int) -> float:
        if len(labels) <= 1:
            return PLOT_LEFT + x_inset_left
        return PLOT_LEFT + x_inset_left + (idx / (len(labels) - 1)) * usable_w

    def map_y(val: int) -> float:
        return (PLOT_BOTTOM - y_zero_offset) - (val / y_max) * usable_h

    font_css = load_embedded_font_css()
    font_stack = "'Patrick Hand', 'Segoe Print', 'Bradley Hand', 'Comic Sans MS', cursive"

    els: list[str] = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{HEIGHT}" '
        f'viewBox="0 0 {WIDTH} {HEIGHT}" role="img" '
        f'aria-label="Pulse HUD Repository Growth: Downloads, Watchers and Stars">',
        "<defs>",
        "<style>",
        font_css,
        f".hand {{ font-family: {font_stack}; }}",
        "</style>",
        "</defs>",
        # Clean canvas background
        f'<rect width="{WIDTH}" height="{HEIGHT}" rx="10" fill="{theme["bg"]}" />',
    ]

    # Title & subtitle
    els.append(
        f'<text x="{WIDTH / 2:.1f}" y="38" text-anchor="middle" class="hand" '
        f'font-size="25" font-weight="700" fill="{theme["ink"]}">Pulse HUD &#8212; Repository Growth</text>'
    )
    els.append(
        f'<text x="{WIDTH / 2:.1f}" y="61" text-anchor="middle" class="hand" '
        f'font-size="14.5" fill="{theme["muted"]}">Downloads, Watchers &amp; Stars (auto-tracked)</text>'
    )

    # Subtle hand-drawn horizontal gridlines + Y-axis labels
    for tick in y_ticks:
        ty = map_y(tick)
        if tick > 0:
            els.append(
                rough_line_svg(
                    PLOT_LEFT + 6,
                    ty,
                    PLOT_RIGHT - 8,
                    ty,
                    theme["grid"],
                    1.15,
                    rng,
                    roughness=0.85,
                    double_stroke=False,
                    opacity=0.6,
                    dasharray="5 6",
                )
            )
        # Small hand-drawn Y tick notch
        els.append(
            rough_line_svg(
                PLOT_LEFT - 6, ty, PLOT_LEFT + 1, ty, theme["ink"], 1.8, rng, roughness=0.5, double_stroke=False
            )
        )
        els.append(
            f'<text x="{fmt(PLOT_LEFT - 12)}" y="{fmt(ty + 5)}" text-anchor="end" class="hand" '
            f'font-size="14" fill="{theme["ink"]}">{tick:,}</text>'
        )

    # Smart X-axis tick indices (max 7 readable labels)
    if len(labels) <= 7:
        x_tick_indices = list(range(len(labels)))
    else:
        x_tick_indices = sorted(
            {int(round(i * (len(labels) - 1) / 6.0)) for i in range(7)}
        )

    for idx in x_tick_indices:
        tx = map_x(idx)
        els.append(
            rough_line_svg(
                tx, PLOT_BOTTOM - 1, tx, PLOT_BOTTOM + 6, theme["ink"], 1.8, rng, roughness=0.5, double_stroke=False
            )
        )
        els.append(
            f'<text x="{fmt(tx)}" y="{fmt(PLOT_BOTTOM + 24)}" text-anchor="middle" class="hand" '
            f'font-size="14" fill="{theme["ink"]}">{html.escape(labels[idx])}</text>'
        )

    # Hand-drawn L-shaped axes + sketchy arrowheads
    els.append(
        rough_line_svg(PLOT_LEFT, PLOT_BOTTOM + 2, PLOT_LEFT, PLOT_TOP - 8, theme["ink"], 2.4, rng, roughness=1.35)
    )
    els.append(
        rough_line_svg(PLOT_LEFT - 2, PLOT_BOTTOM, PLOT_RIGHT + 8, PLOT_BOTTOM, theme["ink"], 2.4, rng, roughness=1.35)
    )
    # Arrowhead top of Y-axis
    els.append(
        rough_line_svg(PLOT_LEFT - 5, PLOT_TOP, PLOT_LEFT, PLOT_TOP - 10, theme["ink"], 2.0, rng, roughness=0.45, double_stroke=False)
    )
    els.append(
        rough_line_svg(PLOT_LEFT + 5, PLOT_TOP, PLOT_LEFT, PLOT_TOP - 10, theme["ink"], 2.0, rng, roughness=0.45, double_stroke=False)
    )
    # Arrowhead right of X-axis
    els.append(
        rough_line_svg(PLOT_RIGHT, PLOT_BOTTOM - 5, PLOT_RIGHT + 10, PLOT_BOTTOM, theme["ink"], 2.0, rng, roughness=0.45, double_stroke=False)
    )
    els.append(
        rough_line_svg(PLOT_RIGHT, PLOT_BOTTOM + 5, PLOT_RIGHT + 10, PLOT_BOTTOM, theme["ink"], 2.0, rng, roughness=0.45, double_stroke=False)
    )

    # Axis titles
    els.append(
        f'<text x="{fmt((PLOT_LEFT + PLOT_RIGHT) / 2)}" y="454" text-anchor="middle" class="hand" '
        f'font-size="16" font-weight="700" fill="{theme["ink"]}">Date</text>'
    )
    els.append(
        f'<text x="28" y="{fmt((PLOT_TOP + PLOT_BOTTOM) / 2)}" text-anchor="middle" class="hand" '
        f'font-size="16" font-weight="700" fill="{theme["ink"]}" '
        f'transform="rotate(-90 28 {fmt((PLOT_TOP + PLOT_BOTTOM) / 2)})">Count</text>'
    )

    # Data series (draw Stars & Watchers first, Downloads on top so the hero green line shines)
    series_spec = [
        ("stars", "Stars", stars, theme["stars"], "triangle", 2.7),
        ("watchers", "Watchers", watchers, theme["watchers"], "square", 2.7),
        ("downloads", "Downloads", downloads, theme["downloads"], "circle", 3.1),
    ]

    marker_radius = 5.2 if len(labels) <= 14 else 3.8
    for _key, _label, values, color, marker_kind, stroke_w in series_spec:
        pts = [(map_x(i), map_y(v)) for i, v in enumerate(values)]
        els.append(rough_series_svg(pts, color, theme["bg"], stroke_w, rng))
        # Draw markers at every point if <= 20 points, otherwise start & end points
        indices = range(len(pts)) if len(pts) <= 20 else (0, len(pts) - 1)
        for i in indices:
            els.append(rough_marker_svg(pts[i][0], pts[i][1], marker_kind, color, theme["bg"], rng, r=marker_radius))

    # Direct end-of-line handwritten value callout (with collision avoidance)
    end_x = map_x(len(labels) - 1)
    used_y: list[float] = []
    for label_val, color in [
        (latest["downloads"], theme["downloads"]),
        (latest["watchers"], theme["watchers"]),
        (latest["stars"], theme["stars"]),
    ]:
        if label_val <= 0:
            continue
        ly = map_y(label_val)
        while any(abs(ly - prev) < 20.0 for prev in used_y):
            ly -= 20.0
        used_y.append(ly)
        els.append(
            f'<text x="{fmt(end_x + 12)}" y="{fmt(ly + 5)}" text-anchor="start" class="hand" '
            f'font-size="16" font-weight="700" fill="{color}">{label_val:,}</text>'
        )

    # Hand-drawn Legend Box (top-left)
    leg_x, leg_y, leg_w, leg_h = PLOT_LEFT + 18, PLOT_TOP + 8, 198.0, 96.0
    els.append(rough_rect_svg(leg_x, leg_y, leg_w, leg_h, theme["legend_bg"], theme["ink"], rng))

    legend_rows = [
        ("Downloads", latest["downloads"], theme["downloads"], "circle"),
        ("Watchers", latest["watchers"], theme["watchers"], "square"),
        ("Stars", latest["stars"], theme["stars"], "triangle"),
    ]
    for idx, (name, count, color, marker_kind) in enumerate(legend_rows):
        ry = leg_y + 23.0 + idx * 25.0
        els.append(rough_line_svg(leg_x + 14, ry, leg_x + 42, ry, color, 2.8, rng, roughness=0.75))
        els.append(rough_marker_svg(leg_x + 28, ry, marker_kind, color, theme["legend_bg"], rng, r=4.3))
        els.append(
            f'<text x="{fmt(leg_x + 52)}" y="{fmt(ry + 5)}" class="hand" '
            f'font-size="15.5" fill="{theme["ink"]}">{name}</text>'
        )
        els.append(
            f'<text x="{fmt(leg_x + leg_w - 14)}" y="{fmt(ry + 5)}" text-anchor="end" class="hand" '
            f'font-size="15.5" font-weight="700" fill="{color}">{count:,}</text>'
        )

    # Bottom-left pen nib doodle + bottom-right signature
    els.append(pen_nib_doodle_svg(PLOT_LEFT, 444, theme["downloads"], theme["muted"]))
    els.append(
        f'<text x="{fmt(PLOT_LEFT + 24)}" y="460" class="hand" font-size="13" fill="{theme["muted"]}">'
        f"hand-drawn stats</text>"
    )
    els.append(
        f'<text x="{fmt(PLOT_RIGHT)}" y="460" text-anchor="end" class="hand" font-size="13" fill="{theme["muted"]}">'
        f"{html.escape(repo)} &#8226; Updated {html.escape(latest['date'])} UTC</text>"
    )

    els.append("</svg>")
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text("\n".join(els) + "\n", encoding="utf-8")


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
            f"(downloads={metrics['downloads']}, watchers={metrics['watchers']}, stars={metrics['stars']}). Skipping."
        )
        return 0

    STATS_DIR.mkdir(parents=True, exist_ok=True)
    HISTORY_FILE.write_text(json.dumps(history, indent=2) + "\n", encoding="utf-8")

    render_svg(DARK_SVG, "dark", args.repo, history["daily"])
    render_svg(LIGHT_SVG, "light", args.repo, history["daily"])

    print(
        f"Updated hand-drawn stats charts for {args.repo} on {today_str}: "
        f"downloads={metrics['downloads']}, watchers={metrics['watchers']}, stars={metrics['stars']}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
