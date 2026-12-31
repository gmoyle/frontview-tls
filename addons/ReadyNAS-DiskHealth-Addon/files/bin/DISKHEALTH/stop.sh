#!/bin/bash
# Turning the page off stops any test that is running, and nothing else.
PATH=/sbin:/bin:/usr/sbin:/usr/bin
for d in hdc hde hdg hdi; do
  [ -b /dev/$d ] || continue
  # Status 240 to 249 means a self-test is running
  smartctl -n standby -c /dev/$d 2>/dev/null | grep -q '^Self-test execution status: *( *24[0-9])' && smartctl -X /dev/$d >/dev/null 2>&1
done
exit 0
