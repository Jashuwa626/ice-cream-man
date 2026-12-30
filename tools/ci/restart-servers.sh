#!/usr/bin/env bash
# Tells the servers that still run the old version that an update is out, right after
# a publish.
#
#   bash tools/ci/restart-servers.sh <staging|production>
#
# Roblox stops sending players to those servers and closes them after the time below.
# Until then a match may end, and whoever is in the lobby is asked to come back through
# OPN Hub (UpdateNoticeServerService). Servers on the new version are left alone.
#
# HUB_API_KEY is an Open Cloud key with "universe" Write on this game. Without it, or
# when this fails, the game is published the same and old servers just stay up.
set -uo pipefail

# The longest Roblox allows. A server its players have left closes sooner by itself.
MINUTES=60

environment="${1:-}"
if [ "$environment" != "staging" ] && [ "$environment" != "production" ]; then
	echo "usage: restart-servers.sh <staging|production>"
	exit 2
fi
if [ -z "${HUB_API_KEY:-}" ]; then
	echo "::notice::No HUB_API_KEY, so players in old servers aren't told (tools/ci/README.md)."
	exit 0
fi

universe=$(jq -r ".universes.$environment // empty" places.json)
if [ -z "$universe" ]; then
	echo "places.json has no $environment universe yet, so there is nothing to restart."
	exit 0
fi
# The key goes in through a pipe, where no process list shows it.
status=$(printf 'header = "x-api-key: %s"\n' "$(printf '%s' "$HUB_API_KEY" | tr -d '[:space:]')" |
	curl --config - --silent --show-error --output /dev/null --write-out '%{http_code}' \
		--retry 3 --max-time 20 --request POST \
		"https://apis.roblox.com/cloud/v2/universes/$universe:restartServers" \
		--header "content-type: application/json" \
		--data "{\"closeAllVersions\":false,\"bleedOffServers\":true,\"bleedOffDurationMinutes\":$MINUTES}")
case "$status" in
	2*) echo "Players in old servers are told about the update. Those servers close within $MINUTES minutes." ;;
	*) echo "::warning::Roblox didn't restart the old servers (HTTP $status), so their players aren't told." ;;
esac
exit 0
