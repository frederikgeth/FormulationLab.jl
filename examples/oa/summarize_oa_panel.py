"""Summarize an IVROA panel JSON into a Markdown gap/time table.

python3 examples/oa/summarize_oa_panel.py RESULTS.json [OUTPUT.md]
"""
import json, sys

def fmt(x, digits=3):
    if x is None:
        return "—"
    if isinstance(x, float):
        return f"{x:.{digits}g}"
    return str(x)

def main(path, out=None):
    data = json.load(open(path))
    cases = [c for c in data["cases"] if "oa" in c]
    configs = []
    for c in cases:
        for k in c["oa"]:
            if k not in configs:
                configs.append(k)
    def table(title, cell):
        out = ["", f"## {title}", "", head, "|" + "---|" * (head.count("|") - 1)]
        for c in cases:
            row = [c["name"], str(c.get("buses")), fmt(c["nlp"].get("objective_W"), 6)]
            row += [cell(c["oa"].get(k, {})) for k in configs]
            if "soc" in c:
                s = c["soc"]
                row.append(fmt(s.get("gap_percent")) if s.get("status") == "OPTIMAL" else s.get("status", "err")[:8])
            out.append("| " + " | ".join(row) + " |")
        return out
    lines = [f"# IVROA panel: {path}", "",
             "Gap = (local IVRNLP − bound) / |IVRNLP| in percent. Bound = conic dual objective "
             "(Ipopt: primal objective, an estimate). `*` = solver stopped near-optimal "
             "(ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean OPTIMAL. Otherwise the status is shown.",
             ]
    head = "| Case | Buses | NLP W | " + " | ".join(configs) + (" | IVRSOC |" if any("soc" in c for c in cases) else " |")
    def safe(e):
        if "safe_gap_percent" in e and e["safe_gap_percent"] is not None:
            return fmt(e["safe_gap_percent"])
        return "−∞" if "safe_bound_W" in e else ("err" if "error" in e else "—")
    lines += table("Certified gap (%) from oa_safe_bound (valid for any solver status; −∞ = unboxed)", safe)
    # Every configuration relaxes the same problem, so the best certified bound
    # over configurations is itself certified (a portfolio).
    lines += ["", "## Best certified gap over configurations (portfolio)", "",
              "| Case | Buses | best % | from | total build+solve s |", "|---|---|---|---|---|"]
    for c in cases:
        cand = [(e["safe_gap_percent"], k) for k, e in c["oa"].items() if e.get("safe_gap_percent") is not None]
        tot = sum((e.get("build_seconds") or 0) + (e.get("solve_seconds") or 0) for e in c["oa"].values())
        best = min(cand) if cand else (None, "—")
        lines.append(f"| {c['name']} | {c.get('buses')} | {fmt(best[0])} | {best[1]} | {tot:.1f} |")
    lines += ["", "## Solver gap (%)", ""]
    lines += [head, "|" + "---|" * (head.count("|") - 1)]
    for c in cases:
        row = [c["name"], str(c.get("buses")), fmt(c["nlp"].get("objective_W"), 6)]
        for k in configs:
            e = c["oa"].get(k, {})
            if "bound_gap_percent" in e:
                row.append(fmt(e["bound_gap_percent"]) + ("" if e.get("clean") else "*"))
            else:
                row.append("err" if "error" in e else e.get("status", "—")[:8])
        if "soc" in c:
            s = c["soc"]
            row.append(fmt(s.get("gap_percent")) if s.get("status") == "OPTIMAL" else s.get("status", "err")[:8])
        lines.append("| " + " | ".join(row) + " |")
    lines += ["", "## Build + solve seconds", ""]
    lines += [head, "|" + "---|" * (head.count("|") - 1)]
    for c in cases:
        row = [c["name"], str(c.get("buses")), fmt(c["nlp"].get("objective_W"), 6)]
        for k in configs:
            e = c["oa"].get(k, {})
            b, s = e.get("build_seconds"), e.get("solve_seconds")
            row.append(f"{b:.2f}+{s:.2f}" if b is not None and s is not None else "—")
        if "soc" in c:
            s = c["soc"]
            b, t = s.get("build_seconds"), s.get("solve_seconds")
            row.append(f"{b:.2f}+{t:.2f}" if b is not None and t is not None else "—")
        lines.append("| " + " | ".join(row) + " |")
    lines += ["", "## Containment violations (exact optimum with X = xxᵀ)", ""]
    for c in cases:
        bad = {k: e.get("containment_violations") for k, e in c["oa"].items() if e.get("containment_violations")}
        lines.append(f"- {c['name']}: " + (json.dumps(bad) if bad else "none"))
    text = "\n".join(lines) + "\n"
    if out:
        open(out, "w").write(text)
    print(text)

if __name__ == "__main__":
    main(*sys.argv[1:])
