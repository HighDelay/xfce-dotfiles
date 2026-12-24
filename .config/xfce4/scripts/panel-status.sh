#!/usr/bin/env bash
# Output for the Generic Monitor panel plugins.
#   panel-status.sh stats   IP, CPU, temperature and free disk space
#   panel-status.sh power   power menu button
#   panel-status.sh mode    button that switches between dark and light

# Colours, replaced by the current palette when colors.sh made one
red=E84565 green=6BAE8E yellow=E8A86D cyan=5AA5B5 dim=8A8494 bright=E84565
palette="$HOME/.local/state/xfce-dotfiles/colors/current.palette"
if [[ -r $palette ]]; then
    while read -r name value; do
        case $name in
            red|green|yellow|cyan|dim|bright) [[ $value =~ ^[0-9A-Fa-f]{6}$ ]] && declare "$name=$value" ;;
        esac
    done < "$palette"
fi

if [[ ${1:-stats} == power ]]; then
    printf '<txt><span color="#%s"> 󰐥 </span></txt>\n' "$bright"
    printf '<txtclick>"%s/.config/rofi/powermenu/powermenu.sh"</txtclick>\n' "$HOME"
    printf '<tool>Power menu</tool>\n'
    exit
fi

if [[ ${1:-stats} == mode ]]; then
    icon=󰖔 next=light
    if grep -qx 'mode light' "$HOME/.local/state/xfce-dotfiles/colors/settings" 2>/dev/null; then icon=󰖙 next=dark; fi
    printf '<txt><span color="#%s"> %s </span></txt>\n' "$yellow" "$icon"
    printf '<txtclick>"%s/.config/xfce4/scripts/colors.sh" toggle</txtclick>\n' "$HOME"
    printf '<tool>Switch to %s mode</tool>\n' "$next"
    exit
fi

# CPU usage since the previous run
state="${XDG_RUNTIME_DIR:-/tmp}/xfce-panel-cpu.$UID"
read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat
total=$((user + nice + system + idle + iowait + irq + softirq + steal))
idle=$((idle + iowait))
last_total=0 last_idle=0
[[ -r $state ]] && read -r last_total last_idle < "$state"
printf '%s %s\n' "$total" "$idle" > "$state"
delta=$((total - last_total))
cpu=0
(( delta > 0 )) && cpu=$((100 * (delta - (idle - last_idle)) / delta))

# CPU temperature: prefer the CPU's own sensor, else the first thermal zone
temp=
for hwmon in /sys/class/hwmon/hwmon*; do
    case $(cat "$hwmon/name" 2>/dev/null) in
        coretemp|k10temp|zenpower) temp=$(cat "$hwmon/temp1_input" 2>/dev/null); break ;;
    esac
done
[[ -n $temp ]] || temp=$(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null)

ip=$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p')
disk=$(df -h --output=avail / | tail -n 1 | tr -d ' ')

out=
if [[ -n $ip ]]; then
    out+="<span color=\"#$cyan\">󰈁 $ip</span>  "
else
    out+="<span color=\"#$red\">󰈂 Off</span>  "
fi
out+="<span color=\"#$green\">󰻠 $cpu%</span>  "
if [[ -n $temp ]]; then
    temp=$((temp / 1000))
    color="#$yellow"
    (( temp >= 80 )) && color="#$red"
    out+="<span color=\"$color\">󰔏 $temp°</span>  "
fi
out+="<span color=\"#$dim\">󰋊 $disk</span>"

printf '<txt>%s</txt>\n' "$out"
printf '<txtclick>kitty --single-instance btop</txtclick>\n'
printf '<tool>CPU %s%%, %s free on /\nClick to open btop</tool>\n' "$cpu" "$disk"
