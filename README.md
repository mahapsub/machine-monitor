# Machine Monitor

A native macOS menu-bar utility for keeping an eye on the machine at a glance.

## Current status

The first working slice provides:

- A menu-bar-only macOS app powered by AppKit and SwiftUI.
- Live CPU usage with user/system breakdown.
- Best-effort live GPU utilization from macOS graphics-driver statistics.
- Memory usage and total installed memory.
- CPU, GPU, and memory history sparklines.
- Processor, architecture, physical/logical core counts, uptime, OS version, and load average.
- An icon-only status-bar indicator for CPU and memory usage with live pie-chart indicators.

Metrics are sampled locally through macOS system APIs and are not sent anywhere.

## Requirements

- macOS 13 or newer
- Swift 6 or Xcode with Swift Package Manager support

## Build and test

~~~sh
swift build
swift test

# Build a local .app bundle
sh Scripts/build-app.sh
~~~

To open the package in Xcode, open Package.swift.

The local app bundle is written to .build/MachineMonitor.app. You can launch it with Finder or:

~~~sh
open .build/MachineMonitor.app
~~~

## Next milestones

1. Add optional battery and disk summaries.
2. Add a configurable refresh interval.
3. Add launch-at-login support.
