#!/usr/bin/env nu -n

def main [] {
  use ../core/icons.nu *
  let script = [
    ($env.CONFIG_DIR)/plugins/network.nu
    $env.name
    $env.animation_type
    $env.animation_speed
    $env.color
    $env.color_off
  ] | str join " "
  sketchybar ...[
    --add
    item
    $env.name
    $env.side
    --set
    $env.name
    icon=(icons widget network_wifi_off)
    icon.font=($env.icon_font)
    icon.color=($env.color)
    label.padding_right=0
    label.padding_left=0
    script=($script)
    click_script=($script)
    update_freq=($env.update_freq)
    --subscribe
    $env.name
    system_woke
  ]
}
