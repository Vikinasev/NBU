#!/bin/bash

# ==============================
# System & Network Monitor Script
# ==============================

# --- Default values ---
LOG_FILE="./sysmon.log"              # текстов лог в текущата папка
HTML_FILE="./sysmon_report.html"     # HTML "интерфейс" в текущата папка
MODE="all"                           # cpu | mem | disk | net | all
INTERVAL=5                           # seconds between checks
COUNT=3                              # how many times to check
EMAIL=""                             # if set, send report via email at the end
HOSTS=("google.com" "github.com")    # hosts for ping in net mode

# ---------- Functions ----------

print_usage() {
  cat <<EOF
Usage: $0 [options]

Options:
  -m, --mode <cpu|mem|disk|net|all>   What to monitor (default: all)
  -i, --interval <seconds>            Interval between checks (default: 5)
  -c, --count <n>                     How many times to run (default: 3)
  -o, --output <file>                 Log file path (default: ./sysmon.log)
  -e, --email <address>               Send report to this email at the end
  -h, --help                          Show this help

Examples:
  $0 -m all -i 10 -c 5 -o ./monitor.log
  $0 --mode net --count 2 --email user@example.com
EOF
}

check_cpu() {
  echo "### CPU STATUS ###"
  # load averages, uptime, users
  uptime
  echo
}

check_mem() {
  echo "### MEMORY STATUS ###"
  if command -v vm_stat >/dev/null 2>&1; then
    # macOS
    vm_stat
  elif command -v free >/dev/null 2>&1; then
    # Linux
    free -m
  else
    echo "No suitable memory command found (vm_stat/free)."
  fi
  echo
}

check_disk() {
  echo "### DISK STATUS ###"
  df -h
  echo
}

check_net() {
  echo "### NETWORK STATUS ###"
  for host in "${HOSTS[@]}"; do
    echo "PING to $host:"
    ping -c 4 "$host"
    echo
  done
}

write_header() {
  {
    echo "=================================================="
    echo "System & Network Report - $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Host: $(hostname)"
    echo "Mode: $MODE | Interval: ${INTERVAL}s | Count: $COUNT"
    echo "Log file: $LOG_FILE"
    echo "=================================================="
    echo
  } >> "$LOG_FILE"
}

generate_html_report() {
  # ---- Мини „парсване“ на последните стойности за дашборда ----

  CPU_LOAD=$(grep "load averages" "$LOG_FILE" | tail -n 1 | sed 's/^.*load averages: //')
  [ -z "$CPU_LOAD" ] && CPU_LOAD="N/A"

  MEM_FREE_PAGES=$(grep "Pages free:" "$LOG_FILE" | tail -n 1 | awk '{print $3}' | tr -d '.')
  [ -z "$MEM_FREE_PAGES" ] && MEM_FREE_PAGES="N/A"

  # Примерно root дяла (ред, който завършва на " /")
  DISK_ROOT_LINE=$(grep " /$" "$LOG_FILE" | tail -n 1)
  DISK_ROOT_USAGE=$(echo "$DISK_ROOT_LINE" | awk '{print $(NF-1)}')
  [ -z "$DISK_ROOT_USAGE" ] && DISK_ROOT_USAGE="N/A"

  # Мрежа – последната статистика за google.com
  PING_GOOGLE_LINE=$(grep "google.com ping statistics" -A1 "$LOG_FILE" | tail -n 1)
  [ -z "$PING_GOOGLE_LINE" ] && PING_GOOGLE_SUM="N/A" || PING_GOOGLE_SUM=$(echo "$PING_GOOGLE_LINE" | sed 's/--- //')

  # ---- HTML изход ----
  {
    echo "<!DOCTYPE html>"
    echo "<html lang=\"en\">"
    echo "<head>"
    echo "  <meta charset=\"UTF-8\">"
    echo "  <title>System & Network Report</title>"
    echo "  <style>"
    echo "    * { box-sizing: border-box; }"
    echo "    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; background:#0f172a; margin:0; padding:24px; color:#e5e7eb; }"
    echo "    .container { max-width: 1100px; margin: 0 auto; }"
    echo "    h1 { font-size:28px; margin:0 0 8px; }"
    echo "    .meta { font-size:13px; color:#9ca3af; margin-bottom:20px; }"
    echo "    .cards { display:flex; flex-wrap:wrap; gap:16px; margin-bottom:24px; }"
    echo "    .card { flex:1 1 200px; background:linear-gradient(135deg,#111827,#020617); border-radius:14px; padding:14px 16px; border:1px solid rgba(148,163,184,.35); box-shadow:0 10px 30px rgba(15,23,42,.6); }"
    echo "    .card h2 { font-size:14px; text-transform:uppercase; letter-spacing:.08em; color:#9ca3af; margin:0 0 6px; }"
    echo "    .card .value { font-size:16px; font-weight:600; color:#e5e7eb; }"
    echo "    .card .sub { font-size:11px; color:#6b7280; margin-top:4px; }"
    echo "    .log-wrapper { background:#020617; border-radius:16px; border:1px solid rgba(55,65,81,.7); padding:16px 18px; }"
    echo "    .log-title { font-size:14px; color:#9ca3af; margin:0 0 8px; display:flex; align-items:center; justify-content:space-between; }"
    echo "    .log-title span { font-size:11px; color:#6b7280; }"
    echo "    pre { margin:0; background:#020617; color:#e5e7eb; padding:0; overflow-x:auto; font-size:11px; line-height:1.45; font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, 'Liberation Mono', 'Courier New', monospace; }"
    echo "    code { font-family: inherit; }"
    echo "    .badge { display:inline-block; padding:2px 6px; border-radius:999px; background:#111827; font-size:11px; color:#9ca3af; border:1px solid #1f2937; }"
    echo "    @media (max-width: 700px) { .cards { flex-direction:column; } }"
    echo "  </style>"
    echo "</head>"
    echo "<body>"
    echo "  <div class=\"container\">"
    echo "    <h1>System & Network Report</h1>"
    echo "    <div class=\"meta\">Generated on: $(date '+%Y-%m-%d %H:%M:%S') – Host: $(hostname)</div>"

    echo "    <div class=\"cards\">"
    echo "      <div class=\"card\">"
    echo "        <h2>CPU Load (1 / 5 / 15 min)</h2>"
    echo "        <div class=\"value\">$CPU_LOAD</div>"
    echo "        <div class=\"sub\">Parsed from last <code>uptime</code> line.</div>"
    echo "      </div>"

    echo "      <div class=\"card\">"
    echo "        <h2>Memory – Free Pages</h2>"
    echo "        <div class=\"value\">$MEM_FREE_PAGES</div>"
    echo "        <div class=\"sub\">From <code>vm_stat</code> &quot;Pages free&quot;.</div>"
    echo "      </div>"

    echo "      <div class=\"card\">"
    echo "        <h2>Root Disk Usage</h2>"
    echo "        <div class=\"value\">$DISK_ROOT_USAGE</div>"
    echo "        <div class=\"sub\">From last <code>df -h</code> line ending with <code>/</code>.</div>"
    echo "      </div>"

    echo "      <div class=\"card\">"
    echo "        <h2>Network – google.com</h2>"
    echo "        <div class=\"value\" style=\"font-size:12px; line-height:1.3;\">$PING_GOOGLE_SUM</div>"
    echo "        <div class=\"sub\">Ping statistics (latency / packet loss).</div>"
    echo "      </div>"
    echo "    </div>"

    echo "    <div class=\"log-wrapper\">"
    echo "      <p class=\"log-title\">Raw log output <span class=\"badge\">$LOG_FILE</span></p>"
    echo "      <pre><code>"
    # Внимавай да не счупиш HTML – в лога няма < >, така че сме ок
    cat "$LOG_FILE"
    echo "      </code></pre>"
    echo "    </div>"

    echo "  </div>"
    echo "</body>"
    echo "</html>"
  } > "$HTML_FILE"

  # Автоматично отваряне в браузър (macOS: open, Linux: xdg-open)
  if command -v open >/dev/null 2>&1; then
    open "$HTML_FILE"
  elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$HTML_FILE"
  else
    echo "HTML report generated at: $HTML_FILE"
  fi
}

send_email() {
  # If no email is set, do nothing
  if [[ -z "$EMAIL" ]]; then
    return
  fi

  if ! command -v mail >/dev/null 2>&1; then
    echo "WARNING: 'mail' command not found. Cannot send email." >> "$LOG_FILE"
    return
  fi

  mail -s "System report from $(hostname)" "$EMAIL" < "$LOG_FILE"
}

# ---------- Parse arguments ----------

while [[ $# -gt 0 ]]; do
  case "$1" in
    -m|--mode)
      MODE="$2"
      shift 2
      ;;
    -i|--interval)
      INTERVAL="$2"
      shift 2
      ;;
    -c|--count)
      COUNT="$2"
      shift 2
      ;;
    -o|--output)
      LOG_FILE="$2"
      shift 2
      ;;
    -e|--email)
      EMAIL="$2"
      shift 2
      ;;
    -h|--help)
      print_usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1"
      print_usage
      exit 1
      ;;
  esac
done

# ---------- Main logic ----------

# Clear previous log
: > "$LOG_FILE"

write_header

for ((i=1; i<=COUNT; i++)); do
  {
    echo "--- RUN $i / $COUNT ---"
    echo "Timestamp: $(date '+%Y-%m-%d %H:%M:%S')"
    echo

    case "$MODE" in
      cpu)
        check_cpu
        ;;
      mem)
        check_mem
        ;;
      disk)
        check_disk
        ;;
      net)
        check_net
        ;;
      all)
        check_cpu
        check_mem
        check_disk
        check_net
        ;;
      *)
        echo "Invalid mode: $MODE"
        ;;
    esac

    echo
  } >> "$LOG_FILE"

  if [[ $i -lt $COUNT ]]; then
    sleep "$INTERVAL"
  fi
done

generate_html_report
send_email

echo "Done. Report saved to: $LOG_FILE"
[[ -n "$EMAIL" ]] && echo "Report sent to: $EMAIL (if 'mail' е конфигуриран)."
echo "HTML report: $HTML_FILE"
