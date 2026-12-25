#!/bin/bash
# Pictures of every screen on a simulator, with made-up data.
#   ./screens.sh <ar|en> <dark|light> <app> "<screens>"      a name ending in + shows the end of the page
set -u; L=$1; T=$2; APP=$3; ID=app.hadeed.ios; O=shots/$L-$T; mkdir -p "$O"
xcrun simctl install booted "$APP"; xcrun simctl privacy booted grant all $ID 2>/dev/null
xcrun simctl status_bar booted override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
xcrun simctl ui booted appearance "$T"
for s in $4; do
  b=0; n=${s%+}; [ "$n" != "$s" ] && b=1
  SIMCTL_CHILD_HADEED_DEMO=1 SIMCTL_CHILD_HADEED_SCREEN=$n SIMCTL_CHILD_HADEED_BOTTOM=$b SIMCTL_CHILD_HADEED_LANG=$L SIMCTL_CHILD_HADEED_THEME=$T SIMCTL_CHILD_HADEED_FREEZE=1 \
    xcrun simctl launch --terminate-running-process booted $ID >/dev/null || echo "::error::$s did not start"
  sleep "${WAIT:-4}"; xcrun simctl io booted screenshot --type=png "$O/$s.png" >/dev/null 2>&1
  xcrun simctl spawn booted launchctl list | grep -q $ID || echo "::error::$L $T $s crashed"
done
