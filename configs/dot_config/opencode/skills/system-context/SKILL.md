---
name: system-context
description: Machine hardware specs, Homebrew package operations, and Ghostty terminal configuration. Load for machine capability questions, brew package management, or ghostty config changes.
---

# System Context

## Hardware

MacBook Pro M4 Pro, 48GB RAM.

## Homebrew

macOS package manager. Packages live in categorized Brewfiles in the dotfiles repo — see the `dotfiles-context` skill for the add/install workflow.

| Purpose             | Command                 |
| ------------------- | ----------------------- |
| Search packages     | `brew search <package>` |
| List installed      | `brew list`             |
| Package information | `brew info <package>`   |

## Ghostty

Config source: `~/dotfiles/configs/dot_config/ghostty/` (deployed to `~/.config/ghostty/` via `just dot apply`).

Documentation: https://ghostty.org/docs
