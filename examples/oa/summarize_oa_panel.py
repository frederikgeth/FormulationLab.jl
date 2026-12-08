"""Summarize IVROA / IVRSDP panel JSONs into Markdown tables.

python3 examples/oa/summarize_oa_panel.py RESULTS.json [MORE.json ...] [OUTPUT.md]

Reads output of run_oa_panel.jl (per-case key "oa", one column per
configuration) and of run_sdp_panel.jl (per-case key "sdp", column "IVRSDP").
Several files are merged by (scenario, case name), where the scenario is the
file's BENCH_* settings, so an IVROA panel and an IVRSDP panel of the same
scenario can be compared; the "wins" table then counts, per method, the cases
where its safe bound is the largest.

Evidence levels: the safe bound (oa_safe_bound / oa_model_safe_bound) is a
lower bound with a-priori rounding error terms; box provenance and the
network-to-model mapping are not verified. The reference upper bound is the
local Ipopt objective, not verified. So a gap here is a safe-bound gap against
an unverified candidate; a negative gap means the bound lies above the
candidate (Ipopt tolerance, or a defect) and is flagged with "!".
"""
import json, sys

OPTIMAL_NLP = ("OPTIMAL", "LOCALLY_SOLVED")
TIE_RTOL = 1e-9


def fmt(x, digits=3):
    if x is None:
        return "—"
    if isinstance(x, float):
        return f"{x:.{digits}g}"
    return str(x)


def scenario(data):
    return (f"q_pf={data.get('bench_q_pf', '?')} load={data.get('bench_load_scale', '?')} "
            f"der={data.get('bench_der_scale', '?')} imax={data.get('bench_imax_scale', '?')}")


def has_ub(case):
    nlp = case.get("nlp") or {}
    if nlp.get("objective_W") is None:
        return False
    if "optimal" in nlp:
        return bool(nlp["optimal"])
    return nlp.get("status") in OPTIMAL_NLP


def load(paths):
    """Merge files into rows keyed by (scenario, name); each row maps method -> entry."""
    rows, failed, order = {}, [], []
    for path in paths:
        data = json.load(open(path))
        sc = scenario(data)
        for c in data["cases"]:
            name = c.get("name", "?")
            methods = {}
            if "oa" in c:
                methods.update(c["oa"])
            if "sdp" in c:
                methods["IVRSDP"] = c["sdp"]
            reason = None
            if "skipped" in c:
                reason = "skipped: " + str(c["skipped"])
            elif "input_error" in c:
                reason = "input error: " + str(c["input_error"])
            elif "error" in c:
                reason = "error: " + str(c["error"])
            elif not methods:
                reason = "no results"
            if reason:
                failed.append((sc, name, c.get("buses"), reason, path))
            if not methods:
                continue
            key = (sc, name)
            if key not in rows:
                rows[key] = {"name": name, "scenario": sc, "buses": c.get("buses"), "nlp": c.get("nlp") or {},
                             "has_ub": has_ub(c), "methods": {}, "soc": c.get("soc"),
                             "containment_checked": c.get("containment_checked")}
                order.append(key)
            r = rows[key]
            r["buses"] = r["buses"] or c.get("buses")
            if has_ub(c) and not r["has_ub"]:
                r["nlp"], r["has_ub"] = c.get("nlp") or {}, True
            if "soc" in c:
                r["soc"] = c["soc"]
            if c.get("containment_checked") is not None:
                r["containment_checked"] = c["containment_checked"]
            r["methods"].update(methods)
    return [rows[k] for k in order], failed


def safe_cell(row, e):
    if not e:
        return "—"
    if "error" in e and "safe_bound_W" not in e:
        return "err"
    if not row["has_ub"]:
        return "no UB"
    g = e.get("safe_gap_percent")
    if g is not None:
        return fmt(g) + ("!" if g < 0 else "")
    if "safe_bound_W" in e and e.get("safe_bound_W") is None:
        return "−∞ (unboxed)"
    return "—"


def solver_cell(e):
    if not e:
        return "—"
    if "bound_gap_percent" in e:          # IVROA: dual objective (Ipopt: primal estimate)
        return fmt(e["bound_gap_percent"]) + ("" if e.get("clean") else "*")
    if e.get("dual_gap_percent") is not None:   # IVRSDP: solver dual objective
        return fmt(e["dual_gap_percent"]) + ("" if e.get("status") == "OPTIMAL" else "*")
    return "err" if "error" in e else str(e.get("status", "—"))[:8]


def soc_cell(s):
    if s is None:
        return None
    return fmt(s.get("gap_percent")) if s.get("status") == "OPTIMAL" else str(s.get("status", "err"))[:8]


def main(*args):
    outs = [a for a in args if a.endswith(".md")]
    paths = [a for a in args if not a.endswith(".md")]
    if not paths:
        sys.exit(__doc__)
    out = outs[0] if outs else None
    rows, failed = load(paths)
    methods = []
    for r in rows:
        for k in r["methods"]:
            if k not in methods:
                methods.append(k)
    scen = sorted({r["scenario"] for r in rows} | {f[0] for f in failed})
    multi = len(scen) > 1
    with_soc = any(r["soc"] is not None for r in rows)
    head = "| Case | Buses | NLP W | " + " | ".join(methods) + (" | IVRSOC |" if with_soc else " |")
    sep = "|" + "---|" * (head.count("|") - 1)

    def label(r):
        return f"{r['name']} [{r['scenario']}]" if multi else r["name"]

    def table(cell, soc=False):
        lines = [head, sep]
        for r in rows:
            nlp = fmt(r["nlp"].get("objective_W"), 6) if r["has_ub"] else "no UB"
            cells = [label(r), str(r["buses"]), nlp] + [cell(r, r["methods"].get(k, {})) for k in methods]
            if with_soc:
                cells.append((soc_cell(r["soc"]) or "—") if soc else "—")
            lines.append("| " + " | ".join(cells) + " |")
        return lines

    lines = [f"# Panel summary: {', '.join(paths)}", "",
             "Scenarios: " + "; ".join(scen), "",
             "Safe-bound gap = (local IVRNLP objective − safe bound) / |IVRNLP| in percent. "
             "The safe bound (`oa_safe_bound` / `oa_model_safe_bound`, valid for any solver status) "
             "has a-priori rounding error terms; its box provenance and the network-to-model mapping "
             "are not verified. The IVRNLP objective is Ipopt's local solution, not a verified upper bound. "
             "`!` = negative gap (bound above the candidate: suspect), `no UB` = the NLP did not solve, "
             "`−∞ (unboxed)` = some variable had no finite box, `err` = the run threw.",
             "", "## Safe-bound gap vs Ipopt candidate (%, UB not verified)", ""]
    lines += table(safe_cell)

    # Every method relaxes the same problem, so the largest safe bound over
    # methods is itself a safe bound (a portfolio).
    lines += ["", "## Best safe-bound gap over methods (portfolio, UB not verified)", "",
              "| Case | Buses | best % | from | total build+solve s |", "|---|---|---|---|---|"]
    suspect = []
    for r in rows:
        cand = [(e["safe_gap_percent"], k) for k, e in r["methods"].items() if e.get("safe_gap_percent") is not None]
        tot = sum((e.get("build_seconds") or 0) + (e.get("solve_seconds") or 0) for e in r["methods"].values())
        neg = [(g, k) for g, k in cand if g < 0]
        suspect += [(label(r), k, g) for g, k in neg]
        if not r["has_ub"]:
            best = "no UB"; src = "—"
        elif cand:
            g, src = min(cand)
            best = fmt(g) + ("!" if g < 0 else "")
        else:
            best, src = "—", "—"
        lines.append(f"| {label(r)} | {r['buses']} | {best} | {src} | {tot:.1f} |")
    if suspect:
        lines += ["", "Suspect (negative) safe-bound gaps: the bound lies above the unverified candidate, "
                  "so either the candidate is not optimal/feasible to the bound's accuracy or the bound is wrong. "
                  "The portfolio minimum above may be one of these.", ""]
        lines += [f"- {n}: {k} {fmt(g)}%" for n, k, g in suspect]

    # Wins: per case with at least two safe bounds, which method's bound is largest.
    lines += ["", "## Wins (largest safe bound per case)", "",
              f"Cases with a finite safe bound from at least two methods; ties within {TIE_RTOL:g} relative "
              "are counted as ties, not wins. Needs no upper bound.", "",
              "| Method | cases with a safe bound | wins | ties for best |", "|---|---|---|---|"]
    wins = {k: 0 for k in methods}; ties = {k: 0 for k in methods}; have = {k: 0 for k in methods}
    compared = 0
    for r in rows:
        b = {k: e["safe_bound_W"] for k, e in r["methods"].items() if e.get("safe_bound_W") is not None}
        if len(b) < 2:
            continue
        compared += 1
        for k in b:
            have[k] += 1
        top = max(b.values())
        best = [k for k, v in b.items() if top - v <= TIE_RTOL * max(abs(top), abs(v), 1e-300)]
        if len(best) == 1:
            wins[best[0]] += 1
        else:
            for k in best:
                ties[k] += 1
    for k in methods:
        lines.append(f"| {k} | {have[k]} | {wins[k]} of {compared} | {ties[k]} |")

    lines += ["", "## Solver gap (%, numerical)", "",
              "IVROA: solver dual objective (Ipopt: primal objective, an estimate); IVRSDP: solver dual "
              "objective. `*` = solver stopped near-optimal (ALMOST_OPTIMAL / SLOW_PROGRESS), not a clean "
              "OPTIMAL. Otherwise the status is shown.", ""]
    lines += table(lambda r, e: (solver_cell(e) if r["has_ub"] or not e else "no UB"), soc=True)

    lines += ["", "## Build + solve seconds", "", head, sep]
    for r in rows:
        nlp = fmt(r["nlp"].get("objective_W"), 6) if r["has_ub"] else "no UB"
        cells = [label(r), str(r["buses"]), nlp]
        for k in methods:
            e = r["methods"].get(k, {})
            b, s = e.get("build_seconds"), e.get("solve_seconds")
            cells.append(f"{b:.2f}+{s:.2f}" if b is not None and s is not None else "—")
        if with_soc:
            s = r["soc"] or {}
            b, t = s.get("build_seconds"), s.get("solve_seconds")
            cells.append(f"{b:.2f}+{t:.2f}" if b is not None and t is not None else "—")
        lines.append("| " + " | ".join(cells) + " |")

    if any(k != "IVRSDP" for k in methods):
        lines += ["", "## Containment violations (local optimum with X = xxᵀ, IVROA only)", ""]
        for r in rows:
            oa = {k: e for k, e in r["methods"].items() if k != "IVRSDP"}
            if not oa:
                continue
            ran = r["containment_checked"]
            if ran is None:   # older files: infer from the entries
                ran = any("containment_violations" in e for e in oa.values())
            bad = {k: e.get("containment_violations") for k, e in oa.items() if e.get("containment_violations")}
            if bad:
                lines.append(f"- {label(r)}: " + json.dumps(bad))
            elif ran:
                lines.append(f"- {label(r)}: none")
            else:
                lines.append(f"- {label(r)}: not run (NLP not solved or more than 20000 variables)")

    if failed:
        lines += ["", "## Failed / skipped cases", "", "| Case | Scenario | Buses | Reason | File |", "|---|---|---|---|---|"]
        for sc, name, buses, reason, path in failed:
            lines.append(f"| {name} | {sc} | {buses if buses is not None else '—'} | {reason[:200].replace('|', '/')} | {path} |")

    text = "\n".join(lines) + "\n"
    if out:
        open(out, "w").write(text)
    print(text)


if __name__ == "__main__":
    main(*sys.argv[1:])
