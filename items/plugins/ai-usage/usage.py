#!/usr/bin/env python3
"""AI Usage for NullRoot: plan limits, pace, tokens and prepaid balances.

  usage.py state                 everything as JSON (the plugin reads this)
  usage.py hook                  Claude Code status line (reads its JSON on stdin)
  usage.py connect-claude        install the status line hook in ~/.claude/settings.json
  usage.py disconnect-claude     put your old status line back
  NR_KEY=... usage.py setkey P   save an API key for provider P (openrouter|deepseek|moonshot)
  usage.py delkey P              forget it

Where the numbers come from:
  Claude Code  plan limits (5-hour, weekly…) that Claude Code itself passes to
               status line scripts; tokens from ~/.claude/projects transcripts
  Codex CLI    rate limits written into ~/.codex/sessions logs
  OpenRouter, DeepSeek, Moonshot   prepaid balance from their APIs (your key)
Keys live in keys.json next to this file, readable only by you.
"""
import datetime as dt
import glob
import json
import os
import shlex
import subprocess
import sys
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
STATE = os.path.join(os.environ.get("XDG_STATE_HOME", os.path.expanduser("~/.local/state")), "nullroot", "ai-usage")
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache")), "nullroot", "ai-usage")
KEYS = os.path.join(HERE, "keys.json")
CLAUDE_DIR = os.path.expanduser("~/.claude")
CLAUDE_SETTINGS = os.path.join(CLAUDE_DIR, "settings.json")
CODEX_DIR = os.path.expanduser(os.environ.get("CODEX_HOME", "~/.codex"))
HOOK_FILE = os.path.join(STATE, "claude-hook.json")
PREV_FILE = os.path.join(STATE, "claude-prev-statusline.json")

DAY = 86400


def load(path, default):
    try:
        with open(path) as f:
            return json.load(f)
    except (OSError, ValueError):
        return default


def save(path, data, private=False):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600 if private else 0o644), "w") as f:
        json.dump(data, f, indent=1)
    os.replace(tmp, path)


def epoch(v):
    """resets_at may be epoch seconds, epoch ms or an ISO time."""
    if v is None or v == "":
        return None
    if isinstance(v, (int, float)):
        return v / 1000 if v > 1e12 else float(v)
    try:
        return dt.datetime.fromisoformat(str(v).replace("Z", "+00:00")).timestamp()
    except ValueError:
        return None


WINDOWS = {  # status line key -> (label, length in seconds)
    "five_hour": ("5-hour", 5 * 3600),
    "seven_day": ("Weekly", 7 * DAY),
    "seven_day_opus": ("Weekly · Opus", 7 * DAY),
    "seven_day_sonnet": ("Weekly · Sonnet", 7 * DAY),
}


# ─────────────────────────── Claude Code ───────────────────────────
def hook():
    """Status line: save the limits Claude Code hands us, print a line."""
    raw = sys.stdin.read()
    try:
        data = json.loads(raw or "{}")
    except ValueError:
        data = {}
    rl = data.get("rate_limits") or {}
    if rl:
        save(HOOK_FILE, {"at": time.time(), "rate_limits": rl,
                         "model": (data.get("model") or {}).get("display_name", "")})
    prev = load(PREV_FILE, {}).get("command")
    if prev:  # you had your own status line: keep showing it
        try:
            out = subprocess.run(prev, shell=True, input=raw, capture_output=True, text=True, timeout=5).stdout
            sys.stdout.write(out)
            return
        except (OSError, subprocess.SubprocessError):
            pass
    parts = [(data.get("model") or {}).get("display_name", "")]
    for key, (label, _) in WINDOWS.items():
        w = rl.get(key)
        if isinstance(w, dict) and w.get("used_percentage") is not None:
            parts.append(f"{label.split(' ')[0].lower()} {round(w['used_percentage'])}%")
    print(" · ".join(p for p in parts if p))


def hook_command():
    return f"python3 {shlex.quote(os.path.join(HERE, 'usage.py'))} hook"


def claude_connected():
    s = load(CLAUDE_SETTINGS, {})
    return "usage.py" in str((s.get("statusLine") or {}).get("command", "")) and "ai-usage" in str(s.get("statusLine"))


def connect_claude():
    s = load(CLAUDE_SETTINGS, {})
    cur = s.get("statusLine")
    if cur and not claude_connected():
        save(PREV_FILE, cur)
    s["statusLine"] = {"type": "command", "command": hook_command()}
    save(CLAUDE_SETTINGS, s)
    print("connected")


def disconnect_claude():
    s = load(CLAUDE_SETTINGS, {})
    prev = load(PREV_FILE, None)
    if prev:
        s["statusLine"] = prev
    else:
        s.pop("statusLine", None)
    save(CLAUDE_SETTINGS, s)
    try:
        os.remove(PREV_FILE)
    except OSError:
        pass
    print("disconnected")


def claude_plan():
    # only the plan name; nothing else is read from the sign-in file
    try:
        with open(os.path.join(CLAUDE_DIR, ".credentials.json")) as f:
            t = json.load(f).get("claudeAiOauth", {}).get("subscriptionType") or ""
        return {"pro": "Pro", "max": "Max", "team": "Team", "enterprise": "Enterprise"}.get(t, t.title())
    except (OSError, ValueError, AttributeError):
        return ""


def claude_tokens():
    """Tokens from Claude Code transcripts, read incrementally (only new lines)."""
    idx_path = os.path.join(CACHE, "claude-index.json")
    idx = load(idx_path, {"files": {}, "msgs": {}})
    files, msgs = idx["files"], idx["msgs"]
    cutoff = time.time() - 8 * DAY
    for path in glob.glob(os.path.join(CLAUDE_DIR, "projects", "**", "*.jsonl"), recursive=True):
        try:
            size = os.path.getsize(path)
            if os.path.getmtime(path) < cutoff:
                continue
        except OSError:
            continue
        start = files.get(path, 0)
        if start > size:
            start = 0
        if start == size:
            continue
        with open(path, "rb") as f:
            f.seek(start)
            for line in f:
                if not line.endswith(b"\n"):
                    break
                start += len(line)
                if b'"usage"' not in line:
                    continue
                try:
                    d = json.loads(line)
                except ValueError:
                    continue
                m = d.get("message") or {}
                u = m.get("usage") or {}
                if d.get("type") != "assistant" or not u:
                    continue
                ts = epoch(d.get("timestamp"))
                if not ts or ts < cutoff:
                    continue
                key = (m.get("id") or "") + ":" + (d.get("requestId") or "")
                msgs[key] = [round(ts), m.get("model") or "?",
                             (u.get("input_tokens") or 0) + (u.get("cache_creation_input_tokens") or 0),
                             u.get("output_tokens") or 0, u.get("cache_read_input_tokens") or 0]
        files[path] = start
    for k in [k for k, v in msgs.items() if v[0] < cutoff]:
        del msgs[k]
    save(idx_path, idx)

    now = time.time()
    midnight = dt.datetime.now().replace(hour=0, minute=0, second=0, microsecond=0).timestamp()

    def total(since):
        rows = [v for v in msgs.values() if v[0] >= since]
        models = {}
        for v in rows:
            models[v[1]] = models.get(v[1], 0) + v[2] + v[3]
        return {"tokens": sum(v[2] + v[3] for v in rows), "cacheRead": sum(v[4] for v in rows),
                "replies": len(rows),
                "models": sorted(([pretty_model(k), n] for k, n in models.items()), key=lambda x: -x[1])[:4]}
    # tokens per day for the last 7 days (oldest first) for the little chart
    days = []
    for i in range(6, -1, -1):
        a = midnight - i * DAY
        days.append(sum(v[2] + v[3] for v in msgs.values() if a <= v[0] < a + DAY))
    return {"today": total(midnight), "fiveHour": total(now - 5 * 3600), "week": total(now - 7 * DAY), "days": days}


def pretty_model(m):
    m = m.replace("claude-", "")
    p = m.split("-")
    if len(p) >= 3 and p[1].isdigit():
        return f"{p[0].title()} {p[1]}.{p[2]}" if p[2].isdigit() and len(p[2]) <= 2 else f"{p[0].title()} {p[1]}"
    return m


def claude():
    if not os.path.isdir(CLAUDE_DIR):
        return None
    hk = load(HOOK_FILE, {})
    windows = []
    extra = []
    for key, w in (hk.get("rate_limits") or {}).items():
        if not isinstance(w, dict):
            continue
        if key in WINDOWS and w.get("used_percentage") is not None:
            label, length = WINDOWS[key]
            windows.append({"label": label, "used": float(w["used_percentage"]),
                            "resets": epoch(w.get("resets_at")), "length": length})
        elif key == "spend_limit" and w.get("limit_usd"):
            extra.append({"label": "Spend limit (" + str(w.get("period") or "month") + ")",
                          "used": float(w.get("used_usd") or 0), "limit": float(w["limit_usd"]), "currency": "USD"})
        elif w.get("used_percentage") is not None:
            windows.append({"label": key.replace("_", " ").title(), "used": float(w["used_percentage"]),
                            "resets": epoch(w.get("resets_at")), "length": 7 * DAY})
    connected = claude_connected()
    note = ""
    if not connected:
        note = "Connect Claude Code to see your plan limits (Settings)."
    elif not hk:
        note = "Connected. Limits appear after your next message in Claude Code."
    return {"id": "claude", "name": "Claude Code", "icon": "asterisk", "plan": claude_plan(),
            "connected": connected, "updated": hk.get("at"), "note": note,
            "windows": windows, "spend": extra, "tokens": claude_tokens()}


# ─────────────────────────── Codex CLI ───────────────────────────
def codex():
    if not os.path.isdir(CODEX_DIR):
        return None
    logs = sorted(glob.glob(os.path.join(CODEX_DIR, "sessions", "**", "*.jsonl"), recursive=True),
                  key=lambda p: os.path.getmtime(p), reverse=True)[:5]
    found, at, plan = None, None, ""
    for path in logs:
        try:
            with open(path, "rb") as f:
                f.seek(max(0, os.path.getsize(path) - 400_000))
                lines = f.read().splitlines()
        except OSError:
            continue
        for line in reversed(lines):
            if b"rate_limits" not in line:
                continue
            try:
                d = json.loads(line)
            except ValueError:
                continue
            p = d.get("payload") or d
            rl = p.get("rate_limits") or (p.get("info") or {}).get("rate_limits")
            if rl:
                found, at = rl, epoch(d.get("timestamp")) or os.path.getmtime(path)
                plan = str(rl.get("plan_type") or "").title()
                break
        if found:
            break
    windows = []
    for key in ("primary", "secondary"):
        w = (found or {}).get(key)
        if not isinstance(w, dict) or w.get("used_percent") is None:
            continue
        mins = w.get("window_minutes") or (300 if key == "primary" else 10080)
        resets = epoch(w.get("resets_at"))
        if resets is None and w.get("resets_in_seconds") is not None and at:
            resets = at + float(w["resets_in_seconds"])
        label = "5-hour" if mins == 300 else "Weekly" if mins == 10080 else f"{round(mins / 60)}-hour"
        windows.append({"label": label, "used": float(w["used_percent"]), "resets": resets, "length": mins * 60})
    return {"id": "codex", "name": "Codex", "icon": "terminal", "plan": plan, "connected": True,
            "updated": at, "windows": windows, "spend": [],
            "note": "" if windows else "Limits appear after your next Codex message."}


# ─────────────────────────── prepaid balances ───────────────────────────
PROVIDERS = {
    "openrouter": ("OpenRouter", "hub"),
    "deepseek": ("DeepSeek", "water"),
    "moonshot": ("Moonshot · Kimi", "dark_mode"),
}


def get_json(url, key):
    req = urllib.request.Request(url, headers={"Authorization": "Bearer " + key, "User-Agent": "NullRoot-Shell"})
    with urllib.request.urlopen(req, timeout=8) as r:
        return json.load(r)


def balance(pid, key):
    name, icon = PROVIDERS[pid]
    out = {"id": pid, "name": name, "icon": icon, "connected": True, "windows": [], "spend": [], "updated": time.time()}
    try:
        if pid == "openrouter":
            d = get_json("https://openrouter.ai/api/v1/credits", key)["data"]
            bought, used = float(d.get("total_credits") or 0), float(d.get("total_usage") or 0)
            out["balance"] = {"amount": bought - used, "currency": "USD", "used": used, "total": bought}
        elif pid == "deepseek":
            d = get_json("https://api.deepseek.com/user/balance", key)
            info = (d.get("balance_infos") or [{}])[0]
            out["balance"] = {"amount": float(info.get("total_balance") or 0), "currency": info.get("currency", "")}
            if not d.get("is_available", True):
                out["note"] = "Balance too low to make requests."
        elif pid == "moonshot":
            d = get_json("https://api.moonshot.ai/v1/users/me/balance", key)["data"]
            out["balance"] = {"amount": float(d.get("available_balance") or 0), "currency": "USD"}
    except Exception as e:  # show the problem on the card, keep the rest working
        code = getattr(e, "code", None)
        out["note"] = "Key rejected — check it in Settings." if code in (401, 403) else f"Couldn't reach {name} ({code or type(e).__name__})."
    return out


def state():
    keys = load(KEYS, {})
    providers = [p for p in (claude(), codex()) if p]
    providers += [balance(pid, k) for pid, k in keys.items() if pid in PROVIDERS and k]
    print(json.dumps({"at": time.time(), "providers": providers, "keys": sorted(k for k, v in keys.items() if v),
                      "available": [{"id": k, "name": v[0]} for k, v in PROVIDERS.items()]}))


def setkey(pid):
    key = os.environ.get("NR_KEY", "").strip()
    keys = load(KEYS, {})
    if key:
        keys[pid] = key
    else:
        keys.pop(pid, None)
    save(KEYS, keys, private=True)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "state"
    if cmd == "state":
        state()
    elif cmd == "hook":
        hook()
    elif cmd == "connect-claude":
        connect_claude()
    elif cmd == "disconnect-claude":
        disconnect_claude()
    elif cmd == "setkey" and len(sys.argv) > 2:
        setkey(sys.argv[2])
    elif cmd == "delkey" and len(sys.argv) > 2:
        os.environ["NR_KEY"] = ""
        setkey(sys.argv[2])
    else:
        print(__doc__)
        sys.exit(1)
