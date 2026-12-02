#!/usr/bin/env nu -n

# Map hardware ports to devices, e.g. {port: "Wi-Fi", device: "en0"}
def ports [] {
  ^networksetup -listallhardwareports
  | parse -r '(?s)Hardware Port: (?<port>.+?)\nDevice: (?<device>\S+)'
}

def has-ip [device: string] {
  let out = ^ipconfig getifaddr $device | complete
  ($out.exit_code == 0) and (($out.stdout | str trim) != "")
}

def main [
  name: string
  animation_type: string
  animation_speed: string
  color: string
  color_off: string
] {
  use ../core/icons.nu *
  let all = ports

  let wifi_dev = $all | where port == Wi-Fi | get -o device | first | default ""
  let wifi_ip = if $wifi_dev == "" {
    ""
  } else {
    ^ipconfig getifaddr $wifi_dev | complete | get -o stdout | default "" | str trim
  }
  let constrained = if $wifi_dev == "" {
    false
  } else {
    ^ifconfig $wifi_dev | complete | get -o stdout | default "" | str contains 'constrained'
  }

  # Tethering shows up as named hardware ports (iPhone USB, Bluetooth PAN)
  let tether_devs = $all
  | where {|r| ($r.port =~ '(?i)iphone') or ($r.port == 'Bluetooth PAN')}
  | get -o device
  | default []
  let tether_up = $tether_devs | any {|d| has-ip $d}
  let hotspot = $tether_up or $constrained or ($wifi_ip | str starts-with '172.20.10.')

  # Anything with a DHCP lease that is neither wifi nor tether is wired
  let wired = $all
  | where {|r| ($r.device != $wifi_dev) and ($r.device not-in $tether_devs)}
  | get -o device
  | default []
  | any {|d| has-ip $d}

  let state = if $wired {
    {
      icon: (icons widget network_wired)
      color: $color
    }
  } else if $hotspot {
    {
      icon: (icons widget network_hotspot)
      color: $color
    }
  } else if $wifi_ip != "" {
    {
      icon: (icons widget network_wifi_on)
      color: $color
    }
  } else {
    {
      icon: (icons widget network_wifi_off)
      color: $color_off
    }
  }

  sketchybar ...[
    --set
    $name
    icon=($state.icon)
    icon.color=($state.color)
  ]
}
