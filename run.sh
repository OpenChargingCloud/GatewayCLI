#!/bin/bash
#
# Start the gateway with whatever was passed here, e.g.
#
#   ./run.sh --any --port 2353
#   CONFIGURATION=Release ./run.sh --any --port 2353
#
# --help lists the switches.
#
# Nothing is collected here any more: every assembly carries the commit it was
# built from and the banner prints them. That is also what makes --no-build
# safe now - a stale binary says so itself, instead of being described by
# hashes read from a working tree it was never built from.

set -e
cd "$(dirname "$0")"

config="${CONFIGURATION:-}"
if [ -z "$config" ]; then
    release_dll="GatewayCLI/bin/Release/net11.0/cloud.charging.open.Gateway.dll"
    debug_dll="GatewayCLI/bin/Debug/net11.0/cloud.charging.open.Gateway.dll"
    if [ -f "$release_dll" ] && [ -f "$debug_dll" ]; then
        if [ "$release_dll" -nt "$debug_dll" ]; then
            config="Release"
        else
            config="Debug"
        fi
    elif [ -f "$release_dll" ]; then
        config="Release"
    elif [ -f "$debug_dll" ]; then
        config="Debug"
    else
        echo "GatewayCLI is not built yet. Run 'dotnet build GatewayCLI.slnx' first." >&2
        exit 1
    fi
fi

exec dotnet run --configuration "$config" --no-build --no-restore --project GatewayCLI -- "$@"
