"""Read the last private RTS combat capture from a local text file or stdin."""

import argparse
from collections import Counter
import re
import sys


MARKER = "[RTS Trace] "
ALIASES = dict(s="side", p="pos", f="dir", v="speed", o="order", m="move",
               a="target", n="native", b="peer", q="other", c="face", l="los",
               k="combat", w="weapon", g="drawn", x="shot", y="reload", z="down",
               e="mode", j="permitted", r="role", i="variant")
FIELDS = "t id side pos dir speed peer other d face los order move target native combat weapon drawn shot ammo reload down hp mode permitted role variant".split()
LABELS = dict(other="peerPos", face="facingDot", target="assigned")
NUMBER = r"[+-]?(?:[0-9]{1,10}(?:\.[0-9]{1,8})?|\.[0-9]{1,8})"
PATTERNS = {
    **dict.fromkeys("id side peer target native weapon ammo hp samples incidents skipped role variant personality".split(), r"[0-9]{1,10}"),
    **dict.fromkeys("move los combat drawn shot reload down permitted cop".split(), r"[01]"),
    **dict.fromkeys("t since d speed face".split(), NUMBER),
    **dict.fromkeys(("pos", "other"), ",".join([NUMBER] * 3)),
    "dir": ",".join([NUMBER] * 2),
    "order": r"[A-Za-z0-9_-]{1,24}",
    "mode": r"[WHR]",
    "kind": r"[A-Za-z][A-Za-z0-9_-]{0,31}",
    "reason": r"(?:toggle|reset|limit|fault)",
}


def parse(event, tokens):
    # Project only typed fields. Never echo a raw line, handle, or unknown key.
    row = {}
    for token in tokens:
        key, _, value = token.partition("=")
        if event == "sample":
            key = ALIASES.get(key, key)
        if not key or not value or key in row:
            raise ValueError
        if key not in PATTERNS:
            continue
        if value != "?" and (not re.fullmatch(PATTERNS[key], value)
                             or re.fullmatch(r"0[xX][0-9a-fA-F]+|[0-9a-fA-F]{12,}", value)):
            raise ValueError
        row[key] = value
    if "t" not in row or (event in ("sample", "incident", "profile") and "id" not in row):
        raise ValueError
    if event == "incident" and "kind" not in row:
        raise ValueError
    return row


def last_capture(lines):
    capture = None
    for line in lines:
        parts = line.partition(MARKER)[2].split()
        if not parts or parts[0] not in ("start", "sample", "incident", "profile", "end"):
            continue
        event = parts[0]
        try:
            row = parse(event, parts[1:])
        except ValueError:
            if capture and not capture["end"]:
                capture["invalid"] += 1
            continue
        if event == "start" or not capture or capture["end"]:
            capture = dict(start=None, end=None, samples=[], incidents=[], profiles=[], invalid=0)
        if event in ("start", "end"):
            capture[event] = row
        else:
            capture[event + "s"].append(row)
    return capture


def summarize(capture):
    samples, incidents = capture["samples"], capture["incidents"]
    start, end = capture["start"] or {}, capture["end"] or {}
    issues = []
    if not start:
        issues.append("missing start")
    if not end:
        issues.append("missing end")
    if end.get("reason") == "fault":
        issues.append("recorder stopped on fault")
    if capture["invalid"]:
        issues.append(f"{capture['invalid']} malformed records")
    for key in ("samples", "incidents"):
        expected = end.get(key, "?")
        if end and expected == "?":
            issues.append(f"missing {key} count")
        elif expected != "?" and int(expected) != len(capture[key]):
            issues.append(f"end reported {expected} {key}")
    state = "partial (" + ", ".join(issues) + ")" if issues else "closed"
    print(f"Last capture {start.get('t', '?')} to {end.get('t', '?')} s | {state}")

    if "skipped" in end:
        print(f"Stopped on {end.get('reason', '?')} | skipped probes {end['skipped']}")
    last = {}
    assigned = shots = drops = 0
    for row in samples:
        assigned += row.get("target", "?") not in ("0", "?")
        shots += row.get("shot") == "1"
        actor = row["id"]
        if actor == "?":
            continue
        prev = last.get(actor, {})
        # Compare successive observations of the same actor and weapon only.
        weapon = row.get("weapon", "?")
        before, after = prev.get("ammo", "?"), row.get("ammo", "?")
        if weapon not in ("0", "?") and prev.get("weapon") == weapon and "?" not in (before, after):
            drops += int(after) < int(before)
        last[actor] = row
    print(f"samples {len(samples)} | actors {len(last)} | assigned samples {assigned} | "
          f"shooting samples {shots} | same-weapon ammo decreases {drops}")
    kinds = Counter(row["kind"] for row in incidents)
    counts = " ".join(f"{k}={n}" for k, n in kinds.items())
    print(f"incidents {len(incidents)}" + (" | " + counts if counts else ""))


def response_context(samples, event):
    """Separate what was observed from the reason for the silence."""
    kind = event["kind"]
    if kind not in ("stationary", "hurtquiet", "silentturn"):
        return
    if kind == "hurtquiet":
        print("Silence after observed HP loss. The shooter is unknown.")
    elif kind == "silentturn":
        print("Native combat stayed active while the actor lost forward sight and turned away. "
              "This does not establish who fired or why sight was lost.")
    else:
        print("Stationary with an assignment and no observed native combat against that peer.")
    since, at = event.get("since", "?"), event["t"]
    if "?" in (since, at, event["id"]) or float(since) > float(at):
        return
    rows = [row for row in samples if row["id"] == event["id"] and row["t"] != "?"
            and float(since) <= float(row["t"]) <= float(at)]
    if not rows:
        return
    # Missing fields, including those from older captures, are not negatives.
    sight = [row["los"] for row in rows if row.get("los") in ("0", "1")]
    combat = [row["combat"] for row in rows if row.get("combat") in ("0", "1")]
    print(f"Review window {float(at)-float(since):.2f} s | actor samples {len(rows)} | "
          f"clear sight {sight.count('1')}/{len(sight)} known | "
          f"native combat {combat.count('1')}/{len(combat)} known")


def timeline(capture, actor, incident):
    actors = {str(actor)}
    window = None
    if incident is not None:
        if not 1 <= incident <= len(capture["incidents"]):
            return False
        event = capture["incidents"][incident - 1]
        peer = event.get("peer", "?")
        actors = {event["id"], peer} - {"0", "?"}
        since, at = event.get("since", "?"), event["t"]
        if at != "?":
            begin = float(since) if since != "?" else float(at)
            window = (min(begin, float(at)) - 2, float(at) + 2)
        print(f"Incident #{incident} {event['kind']} id={event['id']} peer={peer} since={since} t={at}")
        response_context(capture["samples"], event)
    for row in capture.get("profiles", []):
        if row["id"] in actors:
            print("Profile " + " ".join(f"{key}={row.get(key, '?')}" for key in
                                        ("id", "role", "variant", "personality", "cop")))
    found = False
    for row in capture["samples"]:
        if row["id"] not in actors:
            continue
        if window and (row["t"] == "?" or not window[0] <= float(row["t"]) <= window[1]):
            continue
        found = True
        print(" ".join(f"{LABELS.get(k, k)}={row.get(k, '?')}" for k in FIELDS))
    return found


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", nargs="?", default="-", help="local UTF-8 log, default stdin")
    select = parser.add_mutually_exclusive_group()
    select.add_argument("--list", action="store_true", help="list incident numbers, actors and times")
    select.add_argument("--actor", type=int, help="show samples for this RTS actor ID")
    select.add_argument("--incident", type=int, help="show both actors around this 1-based incident, including 2 s either side")
    args = parser.parse_args(argv)
    if args.file == "-":
        capture = last_capture(sys.stdin)
    else:
        if args.file.replace("\\", "/").startswith("//") or "://" in args.file:
            parser.error("expected a local log or stdin")
        try:
            with open(args.file, encoding="utf-8-sig", errors="replace") as stream:
                capture = last_capture(stream)
        except OSError:
            parser.error("cannot read local log")
    if not capture:
        print("No RTS trace records found.", file=sys.stderr)
        return 1
    summarize(capture)
    if args.list:
        for index, row in enumerate(capture["incidents"], 1):
            print(f"#{index} {row['kind']} id={row['id']} peer={row.get('peer', '?')} "
                  f"since={row.get('since', '?')} t={row['t']}")
    if args.actor is not None or args.incident is not None:
        if not timeline(capture, args.actor, args.incident):
            print("No matching timeline in this capture.", file=sys.stderr)
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
