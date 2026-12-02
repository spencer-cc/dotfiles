#!/usr/bin/env nu -n

def main [] {
  use ../core/icons.nu *
  let icon = icons app "Tailscale"
  let script = [
    ($env.CONFIG_DIR)/plugins/tailscale.nu
    $env.name
    $env.animation_type
    $env.animation_speed
    $env.high_update_freq
    $env.low_update_freq
  ] | str join " "
  sketchybar ...[
    --add
    item
    $env.name
    $env.side
    --set
    $env.name
    icon=($icon)
    icon.font=($env.icon_font)
    icon.color=($env.color)
    label.padding_right=0
    label.padding_left=0
    script=($script)
    click_script=($script)
    update_freq=($env.low_update_freq)
    --subscribe
    $env.name
    system_woke
  ]
}
