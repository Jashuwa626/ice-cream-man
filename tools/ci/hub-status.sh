#!/usr/bin/env bash
# Tells OPN Hub that this game is being updated, so the hub locks its portal and
# shows about how long it takes, or that the update is done or failed.
#
#   bash tools/ci/hub-status.sh <staging|production> <start|done|failed>
#
# HUB_API_KEY is an Open Cloud key that may write the hub's memory store
# (memory-store.sorted-map, Write). Without it, or when anything here fails, the
# game publishes the same and its portal just stays open.
set -uo pipefail

# This game's portal id, in the hub's PortalCatalog.
GAME_ID="IceCreamMan"
DEFAULT_SECONDS=60
# Players only hear about an update once it is out, and then have to read that and
# travel to the hub. The portal stays locked this much longer, so they see why.
ARRIVAL_SECONDS=40
# The hub forgets an update by itself after this long, in case "done" never comes.
MAXIMUM_SECONDS=900

environment="${1:-}"
action="${2:-}"
case "$environment" in
	staging) universe=10797531287 workflow=ci.yml ;;
	production) universe=10797530591 workflow=release.yml ;;
	*) action="" ;;
esac
if [ "$action" != "start" ] && [ "$action" != "done" ] && [ "$action" != "failed" ]; then
	echo "usage: hub-status.sh <staging|production> <start|done|failed>"
	exit 2
fi
if [ -z "${HUB_API_KEY:-}" ]; then
	echo "::notice::No HUB_API_KEY, so the hub doesn't show this update (tools/ci/README.md)."
	exit 0
fi

# The average length of the last publishes that worked, in seconds.
estimate() {
	local runs seconds
	runs=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/$workflow/runs?status=success&per_page=30" \
		--jq '[.workflow_runs[] | select(.event != "pull_request") | .id][:5][]' 2>/dev/null)
	seconds=$(for run in $runs; do
		gh api "repos/$GITHUB_REPOSITORY/actions/runs/$run/jobs" --jq "
			.jobs[] | select(.name == \"Publish to $environment\" and .conclusion == \"success\")
			| (.completed_at | fromdateiso8601) - (.started_at | fromdateiso8601)" 2>/dev/null
	done | awk '{ sum += $1; count++ } END { if (count) printf "%d", sum / count }')
	# Too short a guess would only show "almost done".
	if [ -n "$seconds" ] && [ "$seconds" -ge 15 ]; then
		echo "$seconds"
	else
		echo "$DEFAULT_SECONDS"
	fi
}

url="https://apis.roblox.com/cloud/v2/universes/$universe/memory-store/sorted-maps/GameUpdates/items/$GAME_ID"
# The key goes in through a pipe, where no process list shows it.
send() {
	printf 'header = "x-api-key: %s"\n' "$(printf '%s' "$HUB_API_KEY" | tr -d '[:space:]')" |
		curl --config - --silent --show-error --output /dev/null --write-out '%{http_code}' \
			--retry 3 --max-time 20 "$@"
}

# lock <started at> <ends at> <seconds until the hub forgets it>
lock() {
	send --request PATCH "$url?allowMissing=true" \
		--header "content-type: application/json" \
		--data "{\"value\":{\"StartedAt\":$1,\"EndsAt\":$2},\"ttl\":\"$3s\",\"numericSortKey\":$1}"
}

now=$(date +%s)
# Lets "done" keep the start, so the bar in the hub doesn't jump back.
started_file="${RUNNER_TEMP:-/tmp}/hub-update-started"
if [ "$action" = "start" ]; then
	seconds=$(($(estimate) + ARRIVAL_SECONDS))
	echo "$now" > "$started_file"
	status=$(lock "$now" "$((now + seconds))" "$MAXIMUM_SECONDS")
	message="The hub locks the portal for about $seconds seconds."
elif [ "$action" = "done" ]; then
	started=$(cat "$started_file" 2>/dev/null || echo "$now")
	status=$(lock "$started" "$((now + ARRIVAL_SECONDS))" "$ARRIVAL_SECONDS")
	message="The hub opens the portal in $ARRIVAL_SECONDS seconds."
else
	status=$(send --request DELETE "$url")
	message="The hub opens the portal again."
	# Nothing to remove when the lock never got through.
	[ "$status" = "404" ] && status=200
fi
case "$status" in
	2*) echo "$message" ;;
	*) echo "::warning::The hub didn't take this update (HTTP $status), so its portal may be wrong." ;;
esac
exit 0
