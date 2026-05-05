# Starlink Status

Native macOS menu bar app for monitoring a Starlink Mini through the local dish API.

![Starlink Status menu bar popover](starlink-status.png)

## Features

- Live local Starlink status via `192.168.100.1:9200`
- Menu bar satellite icon with health color
- Latency, packet loss, speed, availability, obstruction, outage, and alignment
- Compact sparklines for connection trends
- Warning notifications
- Start at login
- Dutch and English labels
- Normal, large, and extra large text sizes

## Build

```bash
./scripts/build_app_bundle.sh
open -n "build/Starlink Status.app"
```

## Release

```bash
CONFIGURATION=release ./scripts/build_app_bundle.sh
ditto -c -k --sequesterRsrc --keepParent "build/Starlink Status.app" "build/Starlink Status.zip"
```
