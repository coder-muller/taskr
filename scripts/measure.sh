#!/bin/bash
#
# Taskr performance measurements. Builds the app, runs it against two seeded datasets and
# prints a markdown table. Only macOS tools: bash, swiftc, python3, ps, footprint, du.
#
#   scripts/measure.sh [--runs N] [--skip-build] [--app PATH]
#
# --app measures an already built Taskr.app instead of building one (for A/B comparisons,
# e.g. a copy of the baseline build). The benchmark still compiles the current Sources.
#
# Datasets (deterministic, generated into build/measure/seed-*):
#   small  5 lists x 20 tasks
#   large  50 lists x 1,000 tasks (50k), ~5% done, 300 tasks with 1-3 small PNG attachments
#
# What is measured:
#   Binary / bundle size   stat and du of the built app.
#   Cold launch            exec to the first normal-level window of the process existing
#                          (CGWindowList polled every 1 ms). Median and min of N runs after one
#                          discarded warm-up; the min is the steadier figure on a busy
#                          machine. The process is cold, the file cache is not (purging
#                          needs sudo).
#   Memory                 phys_footprint (`footprint`) after 5 s idle (and a quiet second).
#   Idle CPU               CPU seconds used over 10 s idle, as a percentage of one core.
#   Load / encode / write  a standalone benchmark built from Models.swift, Persistence.swift
#                          and main.swift (nothing is added to the app). Median of N runs.
#                          Load is file read + decode. Write is an atomic write to a temp dir.
#   Search                 the palette's own matching (Sources/Search/TodoSearch.swift),
#                          per query, median of 20 runs. "none" scans every task, "rare" has
#                          one match near the end, "common" stops at the 50-hit cap.
#
# Safety: the app under test is a copy with bundle id com.guilherme.taskr.bench, so its data
# and defaults never touch the real app. Both are removed on exit. Only processes this script
# started (by pid) are ever killed.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$ROOT/build/measure"
BENCH_ID="com.guilherme.taskr.bench"
BENCH_APP="$WORK/Taskr.app"
BENCH_EXE="$BENCH_APP/Contents/MacOS/Taskr"
DATA_DIR="$HOME/Library/Application Support/$BENCH_ID"
RUNS=7
SOURCE_APP="$ROOT/build/Taskr.app"
SKIP_BUILD=0
# Same flags as build.sh, for the standalone benchmark.
SWIFT_FLAGS=(-Osize -wmo -swift-version 6 -default-isolation MainActor -target arm64-apple-macos26.0)

while [[ $# -gt 0 ]]; do
    case "$1" in
        --runs) RUNS="$2"; shift 2 ;;
        --skip-build) SKIP_BUILD=1; shift ;;
        --app) SOURCE_APP="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"; SKIP_BUILD=1; shift 2 ;;
        *) echo "usage: $0 [--runs N] [--skip-build] [--app PATH]" >&2; exit 2 ;;
    esac
done

mkdir -p "$WORK"
PIDS=()

cleanup() {
    local pid
    for pid in ${PIDS[@]+"${PIDS[@]}"}; do kill -9 "$pid" 2>/dev/null || true; done
    # A launch that timed out never reported its pid; the path only matches the bench copy.
    pkill -9 -f "$BENCH_EXE" 2>/dev/null || true
    rm -rf "$DATA_DIR" \
        "$HOME/Library/Caches/$BENCH_ID" \
        "$HOME/Library/HTTPStorages/$BENCH_ID" \
        "$HOME/Library/Saved Application State/$BENCH_ID.savedState"
    defaults delete "$BENCH_ID" >/dev/null 2>&1 || true
    rm -f "$HOME/Library/Preferences/$BENCH_ID.plist"
}
trap cleanup EXIT

median() { sort -n | awk '{ v[NR] = $1 } END { if (NR) printf "%.2f", (NR % 2) ? v[(NR + 1) / 2] : (v[NR / 2] + v[NR / 2 + 1]) / 2 }'; }

# --- Build the app and its benchmark copy ---------------------------------------------------

if [[ $SKIP_BUILD -eq 0 ]]; then "$ROOT/build.sh" build >/dev/null; fi
BINARY_BYTES=$(stat -f%z "$SOURCE_APP/Contents/MacOS/Taskr")
BUNDLE_KB=$(du -sk "$SOURCE_APP" | awk '{ print $1 }')

rm -rf "$BENCH_APP"
ditto "$SOURCE_APP" "$BENCH_APP"
plutil -replace CFBundleIdentifier -string "$BENCH_ID" "$BENCH_APP/Contents/Info.plist"
codesign --force --sign - "$BENCH_APP" >/dev/null 2>&1
defaults write "$BENCH_ID" hasSeenOnboarding -bool true

# --- Helpers written to the work dir --------------------------------------------------------

cat > "$WORK/seed.py" <<'PY'
import json, random, struct, sys, uuid, zlib
from datetime import datetime, timedelta, timezone
from pathlib import Path

out, lists_n, tasks_n, attach_tasks = Path(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4])
rng = random.Random(42)
verbs = ["Review", "Write", "Call", "Fix", "Plan", "Buy", "Email", "Book", "Clean", "Read", "Draft", "Test",
         "Pay", "Update", "Send", "Order", "Schedule", "Sort", "Cancel", "Renew"]
nouns = ["budget", "report", "dentist", "garage", "café", "invoice", "résumé", "groceries", "flight", "slides",
         "backlog", "taxes", "passport", "birthday", "server", "notes", "contract", "bike", "garden", "keys"]

def uid():
    return str(uuid.UUID(int=rng.getrandbits(128), version=4)).upper()

def png(seed):
    r = random.Random(seed)
    w = h = 48
    raw = b"".join(b"\x00" + bytes(((x * 5 + seed) % 256, (y * 5 + seed * 3) % 256, r.randrange(256))[i] for x in range(w) for i in range(3)) for y in range(h))
    def chunk(tag, body):
        return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b"")

pngs = [png(i) for i in range(8)]
(out / "Attachments").mkdir(parents=True, exist_ok=True)
now = datetime(2026, 12, 1, tzinfo=timezone.utc)
colors = ["blue", "purple", "pink", "red", "orange", "yellow", "green", "teal", "gray"]
symbols = ["list.bullet", "checklist", "star.fill", "heart.fill", "house.fill", "briefcase.fill"]
lists = []
for li in range(lists_n):
    todos = []
    for ti in range(tasks_n):
        todo = {"id": uid(), "title": f"{rng.choice(verbs)} {rng.choice(nouns)} {li}-{ti}", "attachments": []}
        if rng.random() < 0.05:
            todo["completedAt"] = (now - timedelta(seconds=rng.randrange(60 * 86400))).strftime("%Y-%m-%dT%H:%M:%SZ")
        todos.append(todo)
    lists.append({"id": uid(), "name": f"List {li + 1}", "color": colors[li % len(colors)],
                  "symbol": symbols[li % len(symbols)], "todos": todos})
# A single rare title near the end, for the "rare" search query.
lists[-1]["todos"][-2]["title"] = "Feed the zebra"
# Spread the attachment tasks evenly over the lists.
flat = [(li, ti) for li in range(lists_n) for ti in range(tasks_n)]
for li, ti in rng.sample(flat, attach_tasks):
    for _ in range(rng.randint(1, 3)):
        name = f"{uid()}.png"
        (out / "Attachments" / name).write_bytes(rng.choice(pngs))
        lists[li]["todos"][ti]["attachments"].append({"id": uid(), "fileName": name, "kind": "image"})
doc = json.dumps({"version": 1, "lists": lists}, indent=2, sort_keys=True, separators=(",", " : "), ensure_ascii=False)
(out / "data.json").write_text(doc, encoding="utf-8")
PY

cat > "$WORK/launch.swift" <<'SWIFT'
// Usage: launch <executable>. Starts it, waits for its first on-screen window and prints
// "<milliseconds> <pid>". (optionAll, not onScreenOnly: the on-screen flag is never set while
// the display is asleep or locked, which would make unattended runs impossible.) The app keeps running; the caller kills it.
import CoreGraphics
import Foundation

let process = Process()
process.executableURL = URL(fileURLWithPath: CommandLine.arguments[1])
process.standardInput = FileHandle.nullDevice
process.standardOutput = FileHandle.nullDevice
process.standardError = FileHandle.nullDevice
let start = DispatchTime.now().uptimeNanoseconds
try process.run()
let pid = process.processIdentifier

while DispatchTime.now().uptimeNanoseconds - start < 30_000_000_000 {
    let windows = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
    for window in windows where (window[kCGWindowOwnerPID as String] as? Int32) == pid
        && (window[kCGWindowLayer as String] as? Int) == 0
        && (window[kCGWindowAlpha as String] as? Double ?? 0) > 0 {
        let bounds = window[kCGWindowBounds as String] as? [String: Double] ?? [:]
        if (bounds["Width"] ?? 0) > 300 {
            let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6
            print(String(format: "%.1f %d", ms, pid))
            exit(0)
        }
    }
    usleep(1000)
}
FileHandle.standardError.write(Data("no window within 30 s\n".utf8))
exit(1)
SWIFT

cat > "$WORK/main.swift" <<'SWIFT'
// Usage: bench <data.json> <runs>. Prints "key value" lines (milliseconds unless noted).
import Foundation

let path = CommandLine.arguments[1]
let runs = Int(CommandLine.arguments[2]) ?? 5
let url = URL(fileURLWithPath: path)
let clock = ContinuousClock()

func median(_ runs: Int, _ body: () throws -> Void) rethrows -> Double {
    var samples: [Double] = []
    for _ in 0..<runs {
        let start = clock.now
        try body()
        let d = start.duration(to: clock.now)
        samples.append(Double(d.components.seconds) * 1000 + Double(d.components.attoseconds) / 1e15)
    }
    samples.sort()
    return samples[samples.count / 2]
}

func report(_ key: String, _ value: Double) { print("\(key) \(String(format: "%.3f", value))") }

var lists: [TodoList] = []
report("load_ms", try median(runs) { lists = try Persistence.decode(Data(contentsOf: url)) })
var encoded = Data()
report("encode_ms", try median(runs) { encoded = try Persistence.encode(lists) })
print("json_bytes \(encoded.count)")
let temp = FileManager.default.temporaryDirectory.appending(path: "taskr-bench-\(getpid()).json")
report("write_ms", try median(runs) { try encoded.write(to: temp, options: .atomic) })
try? FileManager.default.removeItem(at: temp)

print("tasks \(lists.reduce(0) { $0 + $1.todos.count })")
var hits = 0
for (key, needle) in [("search_none_ms", "qzxv"), ("search_rare_ms", "zebra"), ("search_common_ms", "re")] {
    report(key, median(20) { hits = TodoSearch.hits(for: needle, in: lists, scope: .all, currentListID: nil).count })
    print("\(key)_hits \(hits)")
}
SWIFT

xcrun swiftc "${SWIFT_FLAGS[@]}" "$WORK/launch.swift" -o "$WORK/launch"
xcrun swiftc "${SWIFT_FLAGS[@]}" \
    "$ROOT/Sources/Model/Models.swift" "$ROOT/Sources/Shared/Theme.swift" \
    "$ROOT/Sources/Store/Persistence.swift" "$ROOT/Sources/Search/TodoSearch.swift" \
    "$WORK/main.swift" -o "$WORK/bench"

# --- Per-dataset measurements ---------------------------------------------------------------

put() { printf '%s\n' "$3" > "$WORK/$1.$2"; }
get() { cat "$WORK/$1.$2"; }

install_data() {
    rm -rf "$DATA_DIR"
    mkdir -p "$DATA_DIR"
    cp -R "$WORK/seed-$1/." "$DATA_DIR/"
}

cpu_seconds() {
    ps -o cputime= -p "$1" | awk '{ n = split($1, p, ":"); s = 0; for (i = 1; i <= n; i++) s = s * 60 + p[i]; print s }'
}

for ds in small large; do
    rm -rf "$WORK/seed-$ds"
    mkdir -p "$WORK/seed-$ds"
    if [[ $ds == small ]]; then python3 -I "$WORK/seed.py" "$WORK/seed-$ds" 5 20 3
    else python3 -I "$WORK/seed.py" "$WORK/seed-$ds" 50 1000 300; fi

    echo "==> $ds: persistence and search" >&2
    "$WORK/bench" "$WORK/seed-$ds/data.json" "$RUNS" > "$WORK/$ds.bench"

    echo "==> $ds: launch ($RUNS runs + warm-up)" >&2
    times=""
    for i in $(seq 0 "$RUNS"); do
        install_data "$ds"
        read -r ms pid < <("$WORK/launch" "$BENCH_EXE")
        PIDS+=("$pid")
        kill -9 "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
        [[ $i -gt 0 ]] && times+="$ms"$'\n'
    done
    echo "    launch samples (ms): $(printf '%s' "$times" | tr '\n' ' ')" >&2
    put "$ds" launch "$(printf '%s' "$times" | median) ($(printf '%s' "$times" | sort -n | head -1))"

    echo "==> $ds: memory and idle CPU" >&2
    install_data "$ds"
    read -r _ pid < <("$WORK/launch" "$BENCH_EXE")
    PIDS+=("$pid")
    sleep 5
    # Startup can outlast 5 s on a busy machine; wait (up to 30 s) for a quiet second.
    for _ in $(seq 30); do
        a=$(cpu_seconds "$pid"); sleep 1; b=$(cpu_seconds "$pid")
        awk -v a="$a" -v b="$b" 'BEGIN { exit !(b - a < 0.03) }' && break
    done
    put "$ds" footprint "$(footprint -p "$pid" -f bytes 2>/dev/null | awk '/Footprint: [0-9]+ B/ { for (i = 1; i < NF; i++) if ($i == "Footprint:") { printf "%.1f", $(i + 1) / 1048576; exit } }')"
    before=$(cpu_seconds "$pid")
    sleep 10
    after=$(cpu_seconds "$pid")
    put "$ds" cpu "$(awk -v a="$before" -v b="$after" 'BEGIN { printf "%.2f", (b - a) / 10 * 100 }')"
    kill -9 "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
done

# --- Report ---------------------------------------------------------------------------------

bench() { awk -v k="$2" '$1 == k { print $2 }' "$WORK/$1.bench"; }

report="$(
    echo "| App | Value |"
    echo "| --- | ---: |"
    printf '| Binary size | %s bytes (%s KB) |\n' "$BINARY_BYTES" "$(( (BINARY_BYTES + 512) / 1024 ))"
    printf '| App bundle size | %s KB |\n' "$BUNDLE_KB"
    echo
    echo "| Metric (median of $RUNS) | Small (100 tasks) | Large (50,000 tasks) |"
    echo "| --- | ---: | ---: |"
    row() { printf '| %s | %s | %s |\n' "$1" "$2" "$3"; }
    row "Cold launch to first window, median (min) (ms)" "$(get small launch)" "$(get large launch)"
    row "Memory footprint after 5 s idle (MB)" "$(get small footprint)" "$(get large footprint)"
    row "Idle CPU over 10 s (% of one core)" "$(get small cpu)" "$(get large cpu)"
    row "data.json encoded (KB)" "$(( $(bench small json_bytes) / 1024 ))" "$(( $(bench large json_bytes) / 1024 ))"
    row "Load: read + decode (ms)" "$(bench small load_ms)" "$(bench large load_ms)"
    row "Encode (ms)" "$(bench small encode_ms)" "$(bench large encode_ms)"
    row "Atomic write (ms)" "$(bench small write_ms)" "$(bench large write_ms)"
    row "Search, no match, full scan (ms/query)" "$(bench small search_none_ms)" "$(bench large search_none_ms)"
    row "Search, one rare match (ms/query)" "$(bench small search_rare_ms)" "$(bench large search_rare_ms)"
    row "Search, common 2 letters, 50 hits (ms/query)" "$(bench small search_common_ms)" "$(bench large search_common_ms)"
)"
printf '%s\n' "$report" | tee "$WORK/results.md"
