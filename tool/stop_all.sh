#!/usr/bin/env bash
exec bash "$(dirname -- "$0")/stop.sh" all "$@"
