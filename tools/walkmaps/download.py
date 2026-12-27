"""download.py GAP list...: fetches the files of the lists from wago.tools into f/, one every GAP seconds; waits when the site asks for it."""

import sys, os, time, urllib.request, urllib.error, threading, queue

q = queue.Queue()
F = "f/"
n = [0, 0]
hold = [0.0]
lock = threading.Lock()
GAP = float(sys.argv[1])
last = [0.0]
for l in sys.argv[2:]:
    for i in dict.fromkeys(open(l).read().split()):
        if not (os.path.exists(F + i) and os.path.getsize(F + i)):
            q.put((i, 0))
print("to get", q.qsize(), flush=True)


def go():
    while True:
        try:
            i, k = q.get_nowait()
        except queue.Empty:
            return
        with lock:
            t = max(last[0] + GAP, hold[0])
            last[0] = max(t, time.time())
        time.sleep(max(0, t - time.time()))
        try:
            d = urllib.request.urlopen(
                urllib.request.Request(
                    f"https://wago.tools/api/casc/{i}?version=1.60.1.71619", headers={"User-Agent": "Mozilla/5.0 (addon data build)"}
                ),
                timeout=90,
            ).read()
            open(F + i + ".p", "wb").write(d)
            os.replace(F + i + ".p", F + i)
            n[0] += 1
            if n[0] % 500 == 0:
                print(n[0], int(time.time()), flush=True)
        except urllib.error.HTTPError as e:
            if e.code == 429:
                w = int(e.headers.get("Retry-After") or 30)
                hold[0] = max(hold[0], time.time() + w + 1)
                n[1] += 1
                q.put((i, k))
                if n[1] % 20 == 1:
                    print("asked to wait", w, flush=True)
            elif k < 2:
                q.put((i, k + 1))
            else:
                print("gone", i, e.code, flush=True)
        except Exception as e:
            if k < 4:
                q.put((i, k + 1))
            else:
                print("gone", i, e, flush=True)


T = [threading.Thread(target=go) for _ in range(4)]
[t.start() for t in T]
[t.join() for t in T]
print("DONE", n, flush=True)
