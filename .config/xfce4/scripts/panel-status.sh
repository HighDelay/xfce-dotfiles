#!/usr/bin/env bash
# Output for the Generic Monitor panel plugins.
#   panel-status.sh stats   IP, CPU, temperature and free disk space
#   panel-status.sh power   power menu button

if [[ ${1:-stats} == power ]]; then
    printf '<txt><span color="#E84565"> 󰐥 </span></txt>\n'
    printf '<txtclick>"%s/.config/rofi/powermenu/powermenu.sh"</txtclick>\n' "$HOME"
    printf '<tool>Power menu</tool>\n'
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
    out+="<span color=\"#5AA5B5\">󰈁 $ip</span>  "
else
    out+="<span color=\"#E84565\">󰈂 Off</span>  "
fi
out+="<span color=\"#6BAE8E\">󰻠 $cpu%</span>  "
if [[ -n $temp ]]; then
    temp=$((temp / 1000))
    color='#E8A86D'
    (( temp >= 80 )) && color='#E84565'
    out+="<span color=\"$color\">󰔏 $temp°</span>  "
fi
out+="<span color=\"#8A8494\">󰋊 $disk</span>"

printf '<txt>%s</txt>\n' "$out"
printf '<txtclick>kitty --single-instance btop</txtclick>\n'
printf '<tool>CPU %s%%, %s free on /\nClick to open btop</tool>\n' "$cpu" "$disk"
