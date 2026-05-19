#!/bin/bash
# Wrapper around the upstream /usr/bin/start-container.orig.
# Starts dbus and avahi-daemon, then hands off to the original entrypoint.
set -u

# dbus needs /run/dbus and a machine-id. /var/lib/dbus exists in the
# upstream image, only the runtime dir and a fresh daemon are needed.
mkdir -p /run/dbus /var/run/dbus
if [ ! -s /var/lib/dbus/machine-id ]; then
    dbus-uuidgen > /var/lib/dbus/machine-id
fi
# wipe stale pid if a volume cached it from a previous container run
rm -f /run/dbus/pid
dbus-daemon --system --fork --nopidfile --print-address 2>/dev/null \
    || dbus-daemon --system --fork

# avahi wants its own runtime dir, also wipes stale state.
mkdir -p /var/run/avahi-daemon
chown avahi:avahi /var/run/avahi-daemon 2>/dev/null || true
rm -f /var/run/avahi-daemon/pid

# rlimits inside containers behave oddly, --no-rlimits avoids spurious
# EPERM during startup. -D detaches.
avahi-daemon -D --no-rlimits 2>&1 | sed 's/^/[avahi] /'

# Give the daemon a moment to settle before LMS starts spawning helpers
# that try to publish on it.
sleep 1

exec /usr/bin/start-container.orig "$@"
