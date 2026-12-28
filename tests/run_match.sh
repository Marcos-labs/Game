#!/bin/sh
# Full match with N headless players against a local relay.  usage: tests/run_match.sh [players]
N=${1:-3}; D=$(mktemp -d); G=${GODOT:-godot}; URL=ws://127.0.0.1:8799/ws
cd "$(dirname "$0")/.." || exit 1
python3 server/relay.py --port 8799 >"$D/relay.log" 2>&1 & RELAY=$!
sleep 1
stdbuf -oL $G --headless res://tests/coop_bot.tscn -- host $URL "$D/code" $N >>"$D/host.log" 2>&1 & H=$!
PIDS=$H; i=1
while [ $i -lt $N ]; do
  stdbuf -oL $G --headless res://tests/coop_bot.tscn -- join $URL "$D/code" $N >>"$D/join$i.log" 2>&1 & PIDS="$PIDS $!"; i=$((i+1))
done
wait $PIDS
curl -s http://127.0.0.1:8799/health; echo; kill $RELAY
echo "logs in $D"
grep -hE "^t=|BOT|SCRIPT ERROR" "$D"/*.log
