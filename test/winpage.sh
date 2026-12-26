#!/bin/sh
# winpage.sh DIR SERVER STEPS [NAME=VALUE ...] drives a page in Microsoft
# Edge on the Windows that M9_WINVM names, as browser.mjs drives one in
# Chromium here, and prints what the page printed.
#
# DIR holds SERVER (a program's server half built by build-windows.sh,
# CurveServer.exe) and the page build-web.sh made, in DIR/page.  DIR goes
# to C:\m9try\NAME, SERVER is started there on `page' with the NAME=VALUE
# pairs and a token of this run in its environment, and Edge is started
# headless with its DevTools port open to that machine only.  An ssh
# tunnel brings the port here, and browser.mjs drives Edge through it
# (M9_CDP).  Both programs are stopped by their ids at the end.
set -e
DIR=$1; SERVER=$2; STEPS=$3; shift 3
HOST=${M9_WINVM:?names the Windows machine, an ssh host}
NAME=$(basename "$DIR"); ID=$$-$(date +%s)
R='C:\m9try\'$NAME
cd "$(dirname "$0")/.."
fail () { echo "winpage: FAIL: $1" >&2; [ ! -f "${2:-}" ] || head -30 "$2" >&2; exit 1; }
[ -f "$DIR/$SERVER" ] || fail "no $DIR/$SERVER"
[ -f "$DIR/page/index.html" ] || fail "no page in $DIR/page"
on () { ssh -o BatchMode=yes -o ConnectTimeout=10 "$HOST" "$@"; }
P=$((9300 + $$ % 600))                      # the same port on both sides:
                                            # Edge names it in its addresses
T=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
{
  printf '$ErrorActionPreference = "Stop"\r\n'
  printf 'Set-Location "%s"\r\n' "$R"
  printf '$env:M9SERVE_TOKEN = "%s"\r\n' "$T"
  for kv in "$@"; do printf '$env:%s = "%s"\r\n' "${kv%%=*}" "${kv#*=}"; done
  printf '$s = Start-Process -FilePath ".\\%s" -ArgumentList "page" -RedirectStandardOutput "serve-%s.txt" -RedirectStandardError "serve-%s.err" -NoNewWindow -PassThru\r\n' "$SERVER" "$ID" "$ID"
  printf '$e = Start-Process -FilePath "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe" -ArgumentList "--headless=new","--remote-debugging-port=%s","--user-data-dir=%s\\edge-%s","--no-first-run","about:blank" -PassThru\r\n' "$P" "$R" "$ID"
  printf 'Write-Output ("started " + $s.Id + " " + $e.Id)\r\n'
  printf 'while (-not (Test-Path "stop-%s")) { if ($s.HasExited) { Write-Output "the server ended"; break }; Start-Sleep -Milliseconds 200 }\r\n' "$ID"
  printf 'taskkill /PID $e.Id /T /F | Out-Null\r\n'
  printf 'if (-not $s.HasExited) { Stop-Process -Id $s.Id -Force }\r\n'
  printf 'Write-Output "stopped"\r\n'
} > "$DIR/run.ps1"
on "New-Item -ItemType Directory -Force '$R' | Out-Null" > /dev/null || fail "$HOST does not answer"
scp -q -o BatchMode=yes -r "$DIR/." "$HOST:C:/m9try/$NAME/" || fail "copying $DIR to $HOST"

L=$(mktemp -d)
ssh -o BatchMode=yes -o ExitOnForwardFailure=yes -L "$P:127.0.0.1:$P" "$HOST" \
  "powershell -NoProfile -ExecutionPolicy Bypass -File $R\\run.ps1" > "$L/ssh.out" 2> "$L/ssh.err" & SP=$!
stop () {
  on "New-Item -Force '$R\\stop-$ID' | Out-Null" > /dev/null 2>&1 || :
  i=0; while kill -0 $SP 2>/dev/null && [ $i -lt 50 ]; do sleep 0.2; i=$((i+1)); done
  kill $SP 2>/dev/null || :
}
trap stop EXIT
i=0; until grep -q '^started' "$L/ssh.out" 2>/dev/null; do
  i=$((i+1)); kill -0 $SP 2>/dev/null && [ $i -lt 150 ] || fail "the server and Edge did not start on $HOST" "$L/ssh.err"; sleep 0.2
done
# the server's second line is the page's address with the token
i=0; until URL=$(on "Get-Content -ErrorAction Ignore '$R\\serve-$ID.txt'" | tr -d '\r' | sed -n 2p) && [ -n "$URL" ]; do
  i=$((i+1)); [ $i -lt 50 ] || { on "Get-Content -ErrorAction Ignore '$R\\serve-$ID.err'" >&2 || :; fail "the server wrote no address"; }
  sleep 0.3
done
i=0; until curl -s -o /dev/null "http://127.0.0.1:$P/json/version"; do
  i=$((i+1)); [ $i -lt 100 ] || fail "Edge's DevTools port does not answer" "$L/ssh.err"; sleep 0.2
done
echo "winpage: $SERVER serves $URL on $HOST, Edge $(curl -s "http://127.0.0.1:$P/json/version" | sed -n 's/.*"Browser": *"Edg\/\([^"]*\)".*/\1/p')" >&2
M9_CDP=http://127.0.0.1:$P node test/browser.mjs "$URL" "$STEPS"
