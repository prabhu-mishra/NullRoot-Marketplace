#!/usr/bin/env python3
"""GitHub for NullRoot: what needs you, through the gh CLI (your login stays with gh).

  github.py state   JSON: { ok, login, reviews[], mine[], issues[], unread, error }

Talks only to GitHub, through `gh api`. Nothing is stored.
"""
import json
import shutil
import subprocess
import sys

QUERY = """
query {
  viewer { login }
  reviews: search(type: ISSUE, first: 20, query: "is:open is:pr review-requested:@me archived:false sort:updated-desc") {
    nodes { ... on PullRequest { number title url updatedAt isDraft repository { nameWithOwner } author { login } } }
  }
  mine: search(type: ISSUE, first: 20, query: "is:open is:pr author:@me archived:false sort:updated-desc") {
    nodes { ... on PullRequest {
      number title url updatedAt isDraft reviewDecision mergeable
      repository { nameWithOwner }
      commits(last: 1) { nodes { commit { statusCheckRollup { state } } } }
    } }
  }
  issues: search(type: ISSUE, first: 20, query: "is:open is:issue assignee:@me archived:false sort:updated-desc") {
    nodes { ... on Issue { number title url updatedAt repository { nameWithOwner } } }
  }
}
"""


def gh(*args):
    r = subprocess.run(["gh", *args], capture_output=True, text=True, timeout=30)
    if r.returncode != 0:
        raise RuntimeError((r.stderr or r.stdout).strip().splitlines()[-1] if (r.stderr or r.stdout).strip() else "gh failed")
    return r.stdout


def state():
    if not shutil.which("gh"):
        return {"ok": False, "error": "nogh"}
    try:
        d = json.loads(gh("api", "graphql", "-f", "query=" + QUERY))["data"]
    except RuntimeError as e:
        msg = str(e)
        return {"ok": False, "error": "login" if "auth login" in msg or "not logged" in msg.lower() else msg}
    except (ValueError, KeyError, subprocess.TimeoutExpired) as e:
        return {"ok": False, "error": str(e) or "no answer from GitHub"}

    def pr(n):
        return {"id": n["url"], "number": n["number"], "title": n["title"], "url": n["url"],
                "repo": n["repository"]["nameWithOwner"], "updated": n["updatedAt"], "draft": n.get("isDraft", False)}

    reviews = [dict(pr(n), author=(n.get("author") or {}).get("login", "")) for n in d["reviews"]["nodes"] if n]
    mine = []
    for n in d["mine"]["nodes"]:
        if not n:
            continue
        c = (n["commits"]["nodes"] or [{}])[0].get("commit", {})
        ci = ((c.get("statusCheckRollup") or {}).get("state") or "").lower()   # success failure pending error expected
        mine.append(dict(pr(n), ci=ci, review=(n.get("reviewDecision") or "").lower(),
                         conflict=n.get("mergeable") == "CONFLICTING"))
    issues = [pr(n) for n in d["issues"]["nodes"] if n]
    try:
        unread = len(json.loads(gh("api", "notifications", "-X", "GET", "-f", "per_page=50")))
    except (RuntimeError, ValueError, subprocess.TimeoutExpired):
        unread = -1     # token without the notifications scope: just don't show it
    return {"ok": True, "login": d["viewer"]["login"], "reviews": reviews, "mine": mine,
            "issues": issues, "unread": unread}


if __name__ == "__main__":
    if sys.argv[1:] == ["state"]:
        print(json.dumps(state()))
    else:
        print(__doc__.strip())
        sys.exit(2)
