#!/usr/bin/env python3
"""Hides DS LevelSmith (on hold since 2026-12-31) on this repository's GitHub releases, with the gh command:

- deletes the 26 LevelSmith-DSForever zips nobody needs;
- keeps the 12 that DS Forever installs or that players may have taken as an update: without them an install there fails;
- marks 1.19.0 to 1.22.0 as pre-releases, so DS Forever stops offering them as updates (installs by version still work);
- takes DS Forever out of the old release notes.

Without --apply it only prints what it would do. Running it again does only what is left. The desktop zips are never touched.
"""
import json, os, re, subprocess, sys

REPO = os.environ.get("GITHUB_REPOSITORY", "tsnider92/LevelSmith")
REMOVE = set("""1.19.0-beta1 1.18.0 1.16.0 1.15.0 1.14.2 1.14.1 1.14.0 1.12.0 1.11.0 1.10.0 1.9.0 1.8.0 1.7.0 1.6.1 1.6.0 1.5.0 1.3.1
1.3.0 1.2.0 1.1.0 1.0.0 0.9.9 0.9.8 0.9.6 0.9.5 0.9.4""".split())
PRERELEASE = {"1.19.0", "1.20.0", "1.21.0", "1.21.1", "1.21.2", "1.22.0"}
ABOUT_DS = re.compile(r"DS Forever|DS LevelSmith|DSForever|DS-Forever|\bAYN\b|\bThor\b|Polestar")
# lines about both editions keep their desktop half
REWRITE = [
    (", especially on handhelds like the AYN Thor", ""),
    (", or DS Forever's Settings > Add-ons on the AYN Thor", ""),
    (" (the AYN Thor): put", ": put"),
    (", such as LevelSmith: DS Forever,", ""),
    (" DS LevelSmith, the edition for DS Forever, gets a guide window for the Thor's top screen.", ""),
    ("LevelSmith now comes in two editions made from one guide: this one for desktop, and one for DS Forever on the AYN Thor. "
     "Nothing changes on desktop. Recipes, routes and trainers are shared, so a fix reaches both.", "Nothing changes on desktop."),
]


def gh(*args, body=None):
    r = subprocess.run(["gh", "api", *args, *(["--input", "-"] if body else [])], input=json.dumps(body) if body else None,
                       capture_output=True, text=True, encoding="utf-8")
    if r.returncode:
        sys.exit("gh api %s: %s" % (" ".join(args), r.stderr.strip()))
    return json.loads(r.stdout) if r.stdout.strip() else None


def clean(notes):
    old = notes.replace("\r\n", "\n").split("\n")
    new, skip = [], False
    for line in old:
        if line.startswith("# "):
            skip = line.strip() == "# DS Forever"
        if skip:
            continue
        for a, b in REWRITE:
            line = line.replace(a, b)
        if not ABOUT_DS.search(line):
            new.append(line)
    return notes if new == old else "\n".join(new).rstrip() + "\n"


def main():
    apply = "--apply" in sys.argv[1:]
    releases, page = [], 1
    while True:
        got = gh("repos/%s/releases?per_page=100&page=%d" % (REPO, page))
        releases += got
        if len(got) < 100:
            break
        page += 1
    zips = notes = flags = 0
    for r in releases:
        tag, change = r["tag_name"], {}
        text = clean(r["body"] or "")
        if text != (r["body"] or ""):
            change["body"] = text
            notes += 1
        if tag in PRERELEASE and not r["prerelease"]:
            change["prerelease"] = True
            flags += 1
        if change:
            print(tag + ": " + ", ".join({"body": "notes", "prerelease": "pre-release"}[k] for k in change))
            if apply:
                gh("-X", "PATCH", "repos/%s/releases/%d" % (REPO, r["id"]), body=change)
        for a in r["assets"]:
            if tag in REMOVE and a["name"] == "LevelSmith-DSForever-%s.zip" % tag:
                print("%s: remove %s" % (tag, a["name"]))
                zips += 1
                if apply:
                    gh("-X", "DELETE", "repos/%s/releases/assets/%d" % (REPO, a["id"]))
    print("%s: %d zips removed, %d releases no longer offered as updates, %d release notes changed"
          % ("Done" if apply else "Would be done", zips, flags, notes))


if __name__ == "__main__":
    main()
