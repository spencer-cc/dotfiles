#!/usr/bin/env nu -n

# BackendState is the source of truth: `tailscale status --json` exits 0
# even when stopped. Anything other than "Running" (Stopped, NeedsLogin,
# Starting, ...) counts as down.
def tailscale-up [] {
  ^tailscale status --json
  | complete
  | get -o stdout
  | if $in == null {
    false
  } else {
    ($in | from json | get -o BackendState) == "Running"
  }
}

def main [
  name: string
  animation_type: string
  animation_speed: string
  high_update_freq: string
  low_update_freq: string
] {
  let up = tailscale-up
  if $up {
    sketchybar ...[
      --animate
      $animation_type
      $animation_speed
      --set
      $name
      drawing=on
      update_freq=($high_update_freq)
      --set
      $"spacer.($name)"
      drawing=on
    ]
  } else {
    sketchybar ...[
      --set
      $name
      drawing=off
      update_freq=($low_update_freq)
      --set
      $"spacer.($name)"
      drawing=off
    ]
  }
}
