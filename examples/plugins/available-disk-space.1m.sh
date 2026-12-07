#!/bin/sh

# <xbar.title>Available Disk Space</xbar.title>
# <xbar.version>1.0</xbar.version>
# <xbar.author>Sidewing</xbar.author>
# <xbar.desc>Shows available disk space for the root filesystem.</xbar.desc>
# <xbar.dependencies>df</xbar.dependencies>

set -eu

WARN_PCT=10
ERROR_PCT=2.5

if ! command -v df >/dev/null 2>&1; then
    echo "n/a | icon=drive-harddisk-symbolic"
    echo "---"
    echo "df is required | color=red"
    exit 0
fi

line="$(df -hP / | awk 'NR==2 { print $4 "|" $2 "|" $5 }')"

if [ -z "$line" ]; then
    echo "n/a | icon=drive-harddisk-symbolic"
    echo "---"
    echo "Unable to read disk usage | color=red"
    exit 0
fi

avail="$(printf '%s\n' "$line" | awk -F'|' '{print $1}')"
total="$(printf '%s\n' "$line" | awk -F'|' '{print $2}')"
used_pct="$(printf '%s\n' "$line" | awk -F'|' '{print $3}')"

color="$(df -kP / | awk -v w="$WARN_PCT" -v e="$ERROR_PCT" 'NR==2 && ($3 + $4) > 0 { p = $4 / ($3 + $4) * 100; if (p <= e) print " color=error"; else if (p <= w) print " color=warning" }')"

echo "$avail | icon=drive-harddisk-symbolic$color"
echo "---"
echo "Available: $avail"
echo "Total: $total"
echo "Used: $used_pct"
