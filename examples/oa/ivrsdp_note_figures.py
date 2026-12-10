#!/usr/bin/env python3
"""Table and figure for docs/src/ivrsdp_method.md from a panel directory.

    python3 examples/oa/ivrsdp_note_figures.py RESULT_DIR [SVG_OUT]

RESULT_DIR holds {small,large}_{scenario}.json from run_ivrsdp_note_panel.sh and
multiplier_{small,large}_{scenario}.json from multiplier_gap_panel.jl. Prints the
Markdown table of safe-bound gaps and writes the gap chart (default
docs/src/assets/ivrsdp_gaps.svg). Gaps are (UB - LB)/|UB| in percent, with UB a
local IVRNLP solution (Ipopt, tolerance 1e-10; not verified).
"""
import json, math, os, re, sys

SCENARIOS = [("base", "base"), ("der2", "DER ×2"), ("der2_imax08", "DER ×2, i_max ×0.8"), ("load12", "load ×1.2")]
BLUE, ORANGE, INK, MUTED, GRID, SURFACE = "#2a78d6", "#eb6834", "#0b0b0b", "#52514e", "#dddcd6", "#fcfcfb"

def short(name):
    m = re.search(r"[Nn]etwork_(\d+)_Feeder_(\d+)", name)
    if m: return f"{m.group(1)}_{m.group(2)}"
    m = re.search(r"_t(\d+)", name)
    return f"t{m.group(1)}" if m else name

def load(d):
    rows = {}  # feeder -> scenario -> dict
    order = []
    for key, _ in SCENARIOS:
        for size in ("small", "large"):
            sdp = json.load(open(os.path.join(d, f"{size}_{key}.json")))["cases"]
            mult = {c["name"]: c for c in json.load(open(os.path.join(d, f"multiplier_{size}_{key}.json")))["cases"]}
            for c in sdp:
                f = short(c["name"])
                if f not in rows: rows[f] = {}; order.append((c.get("buses", 0), f))
                nlp = c.get("nlp", {})
                e = {"feasible": bool(nlp.get("optimal")), "buses": c.get("buses"),
                     "nlp_status": nlp.get("status"), "skipped": c.get("skipped"), "error": c.get("error")}
                s = c.get("sdp", {})
                e["safe"] = s.get("safe_gap_percent"); e["dual"] = s.get("dual_gap_percent"); e["status"] = s.get("status")
                e["seconds"] = (s.get("build_seconds") or 0) + (s.get("solve_seconds") or 0) + (s.get("repair_seconds") or 0)
                e["repaired"] = s.get("safe_repaired")
                e["multiplier"] = mult.get(c["name"], {}).get("multiplier_gap_percent")
                rows[f][key] = e
    return rows, [f for _, f in sorted(order)]

def fmt(x):
    if x is None: return "–"
    return f"{x:.2g}" if abs(x) < 0.001 else f"{x:.4f}" if abs(x) < 0.1 else f"{x:.3f}"

def missing(e):
    """Why a case has no gap, from the recorded statuses (never inferred)."""
    if e.get("skipped"): return "skipped"
    if e.get("error"): return "error"
    return f"no candidate: Ipopt `{e['nlp_status']}`, Clarabel `{e['status']}`"

def table(rows, order):
    out = ["| Feeder | Buses | " + " | ".join(label for _, label in SCENARIOS) + " | Time, base (s) |", "|:--|--:|" + "--:|" * (len(SCENARIOS) + 1)]
    notes = {}
    for f in order:
        cells = []
        for k, _ in SCENARIOS:
            e = rows[f][k]
            if e["feasible"]:
                cells.append(fmt(e["safe"]))
            else:
                text = missing(e); mark = notes.setdefault(text, chr(ord("a") + len(notes)))
                cells.append(f"({mark})")
        out.append(f"| {f} | {rows[f]['base']['buses']} | " + " | ".join(cells) + f" | {rows[f]['base']['seconds']:.0f} |")
    out.append("")
    out += [f"({m}) {t}." for t, m in notes.items()]
    return "\n".join(out)

def chart(rows, order, path):
    left, pw, gap, top, rh = 70, 168, 14, 86, 21
    lo, hi = -8.0, 2.0
    width = left + len(SCENARIOS) * (pw + gap) + 6; height = top + rh * len(order) + 44
    x = lambda p, v: left + p * (pw + gap) + (min(max(math.log10(max(v, 1e-300)), lo), hi) - lo) / (hi - lo) * pw
    y = lambda i: top + rh * i + rh / 2
    s = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}" role="img" aria-labelledby="title desc">',
         '<title id="title">Gap of two lower bounds on 14 feeders in four scenarios</title>',
         '<desc id="desc">For each feeder and scenario, the gap of the IVRSDP safe bound and of the multiplier bound against a local solution, in percent on a logarithmic axis. The multiplier bound is below one hundred-thousandth of a percent except in a few cases with doubled generation, where it exceeds one percent and the IVRSDP gap stays below half a percent.</desc>',
         f'<rect width="{width}" height="{height}" rx="8" fill="{SURFACE}"/>',
         f'<g font-family="sans-serif" font-size="13" fill="{INK}">',
         f'<circle cx="{left+6}" cy="22" r="5" fill="{BLUE}"/><text x="{left+18}" y="26">IVRSDP safe bound</text>',
         f'<rect x="{left+170}" y="17" width="9" height="9" fill="{ORANGE}" transform="rotate(45 {left+174.5} 21.5)"/><text x="{left+188}" y="26">multiplier bound</text>',
         f'<text x="{left+320}" y="26" fill="{MUTED}">gap to a local solution, percent (log scale); × = no local solution</text>', '</g>']
    for p, (key, label) in enumerate(SCENARIOS):
        x0 = left + p * (pw + gap)
        s.append(f'<text x="{x0}" y="{top-30}" font-family="sans-serif" font-size="13" font-weight="600" fill="{INK}">{label}</text>')
        for e, lab in ((-6, "10⁻⁶"), (-3, "10⁻³"), (0, "1")):
            xx = x(p, 10.0 ** e)
            s.append(f'<path d="M{xx:.1f} {top-6}V{top+rh*len(order)}" stroke="{GRID}" stroke-width="1"/>')
            s.append(f'<text x="{xx:.1f}" y="{top-12}" text-anchor="middle" font-family="sans-serif" font-size="11" fill="{MUTED}">{lab}</text>')
        for i, f in enumerate(order):
            e = rows[f][key]; yy = y(i)
            if p == 0:
                s.append(f'<text x="{left-10}" y="{yy+4:.1f}" text-anchor="end" font-family="sans-serif" font-size="12" fill="{MUTED}">{f}</text>')
            if not e["feasible"]:
                s.append(f'<text x="{x0+pw/2:.1f}" y="{yy+4:.1f}" text-anchor="middle" font-family="sans-serif" font-size="12" fill="{MUTED}">×<title>{f}, {label}: {missing(e)}</title></text>'); continue
            if e["multiplier"] is not None:
                xm = x(p, e["multiplier"])
                s.append(f'<rect x="{xm-4.5:.1f}" y="{yy-4.5:.1f}" width="9" height="9" fill="{ORANGE}" stroke="{SURFACE}" stroke-width="1.5" transform="rotate(45 {xm:.1f} {yy:.1f})"><title>{f}, {label}: multiplier bound gap {e["multiplier"]:.3g} %</title></rect>')
            if e["safe"] is not None:
                xs = x(p, e["safe"])
                s.append(f'<circle cx="{xs:.1f}" cy="{yy:.1f}" r="5" fill="{BLUE}" stroke="{SURFACE}" stroke-width="1.5"><title>{f}, {label}: IVRSDP safe-bound gap {e["safe"]:.3g} %</title></circle>')
    s.append(f'<text x="{left}" y="{height-14}" font-family="sans-serif" font-size="12" fill="{MUTED}">Feeders ordered by number of buses. Markers left of 10⁻⁸ are drawn at the axis edge.</text>')
    s.append('</svg>')
    open(path, "w").write("\n".join(s) + "\n")

if __name__ == "__main__":
    d = sys.argv[1]; out = sys.argv[2] if len(sys.argv) > 2 else "docs/src/assets/ivrsdp_gaps.svg"
    rows, order = load(d)
    print(table(rows, order)); chart(rows, order, out)
    neg = [(f, k, rows[f][k]["safe"]) for f in order for k, _ in SCENARIOS if rows[f][k]["feasible"] and rows[f][k]["safe"] is not None and rows[f][k]["safe"] < 0]
    print("\nnegative safe-bound gaps:", neg or "none", file=sys.stderr)
