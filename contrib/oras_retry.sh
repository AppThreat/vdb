#!/usr/bin/env bash
# Run an oras command against a registry, retrying transient failures.
#
# GHCR intermittently drops multi-GB transfers (503, connection reset,
# REFUSED_STREAM) and sometimes rejects a manifest because it cannot see a
# blob it has just accepted ("manifest blob unknown"). oras does not recover
# from these, and without a retry one of them discards a build that took hours.
#
# Running the whole command again is safe and cheap: a push skips the blobs
# that are already in the registry, and a pull overwrites partial files.
#
# HTTP/2 is turned off for oras because REFUSED_STREAM is an HTTP/2 error that
# the Go client cannot retry once it has started to send a blob.
#
# Do not use this for commands that read stdin, such as
# `oras login --password-stdin`: a second attempt would find stdin empty.
#
# Usage: oras_retry.sh <oras arguments...>
set -euo pipefail

attempts="${ORAS_ATTEMPTS:-5}"
delay="${ORAS_RETRY_DELAY:-15}"

export GODEBUG="${GODEBUG:+$GODEBUG,}http2client=0"

for attempt in $(seq 1 "$attempts"); do
  rc=0
  oras "$@" || rc=$?
  if (( rc == 0 )); then
    exit 0
  fi
  if (( attempt < attempts )); then
    echo "oras_retry: 'oras $1' attempt $attempt/$attempts failed; sleeping ${delay}s" >&2
    sleep "$delay"
    delay=$(( delay * 2 ))
  fi
done

echo "::error::oras_retry: 'oras $1' failed after $attempts attempts" >&2
exit "$rc"
