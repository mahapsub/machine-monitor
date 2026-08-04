# Machine Monitor

## What this is

An experimental native macOS menu-bar utility that visualizes live CPU, memory, and machine information from the menu bar.

## Commands

- Build: swift build
- Test: swift test
- Open: open Package.swift in Xcode

## Architecture

- MenuBarManagerCore: machine-metric sampling plus the original testable configuration models.
- MenuBarManager: AppKit lifecycle, NSStatusItem, NSPopover, and SwiftUI views.

## Gotchas

- CPU, GPU, and memory metrics are sampled on the main app's one-second refresh loop.
- Keep the popover lightweight: it should remain useful as a fast glance, not become a full system dashboard.
