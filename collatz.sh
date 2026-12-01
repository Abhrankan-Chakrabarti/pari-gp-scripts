#!/bin/bash
# Title:        Collatz Conjecture Trajectory Explorer (Cross-Platform)
# Description:  Computes Collatz ("3n+1") trajectory statistics — step count
#               and peak value — for n = 1 to N, with live progress reporting.
# Dependencies: pari-gp (Linux/macOS/Termux) or gp.exe (Windows)

# Cross-platform detector: find gp or gp.exe anywhere in the system PATH
if command -v gp &> /dev/null; then
    GP_CMD="gp"
elif command -v gp.exe &> /dev/null; then
    GP_CMD="gp.exe"
else
    echo "Error: Pari/GP (gp or gp.exe) is not installed or not in your PATH."
    exit 1
fi

printf "This program computes Collatz (3n+1) trajectory statistics for n = 1 to N.\n\n"

if [[ -n "$1" ]]; then
    N=$1
else
    printf "Enter N (upper bound): "
    read N
fi

outfile=$2

if ! [[ "$N" =~ ^[0-9]+$ ]] || (( N < 1 )); then
    echo "Error: Input must be a positive integer."
    exit 1
fi

INTERVAL=$(( N / 100 ))
(( INTERVAL < 1000 )) && INTERVAL=1000
(( INTERVAL > N ))    && INTERVAL=N

EXPORT_FLAG=$([[ -n "$outfile" ]] && echo 1 || echo 0)

# All tagged output goes to stdout on one stream:
#   PROGRESS:i:N                       -- periodic progress ping
#   TRAJ:n:steps:peak                  -- per-n stats (only if export_flag or N<=1000)
#   DONE:N:record_n:record_steps:global_peak:global_peak_n:time -- final summary
GP_SCRIPT="{
    my(N = $N, interval = $INTERVAL, export_flag = $EXPORT_FLAG);
    my(record_n = 1, record_steps = 0, global_peak = 1, global_peak_n = 1);
    my(n, steps, peak);
    gettime();

    for(start = 1, N,
        n = start; steps = 0; peak = start;
        while(n != 1,
            if(n % 2 == 0, n = n/2, n = 3*n + 1);
            if(n > peak, peak = n);
            steps++;
        );

        if(steps > record_steps, record_steps = steps; record_n = start);
        if(peak > global_peak, global_peak = peak; global_peak_n = start);

        if(export_flag || N <= 1000,
            printf(\"TRAJ:%d:%d:%d\n\", start, steps, peak);
        );

        if(start % interval == 0 && start != N,
            printf(\"PROGRESS:%d:%d\n\", start, N);
        );
    );

    printf(\"DONE:%d:%d:%d:%d:%d:%.3f\n\", N, record_n, record_steps, global_peak, global_peak_n, gettime()/1000.0);
}"

draw_bar() {
    local pct=$1 cur=$2 total=$3
    local filled=$(( pct * 40 / 100 ))
    local empty=$(( 40 - filled ))
    local bar space
    bar=""
    if (( filled > 0 )); then
        bar=$(printf '%0.s#' $(seq 1 "$filled"))
    fi
    space=$( (( empty > 0 )) && printf '%0.s-' $(seq 1 $empty) 2>/dev/null || true)
    printf "\r  [%s%s] %d%% (%d / %d)" "$bar" "$space" "$pct" "$cur" "$total"
}

if [[ -n "$outfile" ]]; then
    if [[ ! -e "$outfile" ]]; then
        outfile_is_new=1
        echo -e "n\tsteps\tpeak_value" > "$outfile"
    fi
fi

if [[ -z "$outfile" && "$N" -le 1000 ]]; then
    echo -e "n\tsteps\tpeak_value"
fi

# gp exits 0 even when a statement fails, so completion is proven by the DONE line instead.
done_marker=$(mktemp)
rm -f "$done_marker"
trap 'rm -f "$done_marker"' EXIT

echo "$GP_SCRIPT" | "$GP_CMD" -q | while IFS=: read -r tag a b c d e f; do
    tag="${tag//$'\r'/}"; a="${a//$'\r'/}"; b="${b//$'\r'/}"; c="${c//$'\r'/}"; d="${d//$'\r'/}"; e="${e//$'\r'/}"; f="${f//$'\r'/}"
    case "$tag" in
        PROGRESS)
            draw_bar "$(( a * 100 / b ))" "$a" "$b"
            ;;
        TRAJ)
            if [[ -n "$outfile" ]]; then
                printf "%s\t%s\t%s\n" "$a" "$b" "$c" >> "$outfile"
            else
                printf "%s\t%s\t%s\n" "$a" "$b" "$c"
            fi
            ;;
        DONE)
            : > "$done_marker"
            if (( a > 1000 )); then
                draw_bar 100 "$a" "$a"
                printf "\n\n"
            else
                printf "\n"
            fi
            printf "Values computed:      %s (n = 1 to %s)\n" "$a" "$a"
            printf "Longest trajectory:   n = %s (%s steps)\n" "$b" "$c"
            printf "Highest peak value:   %s (reached from n = %s)\n" "$d" "$e"
            printf "Time elapsed:         %s s\n" "$f"
            if [[ -n "$outfile" ]]; then
                printf "Exported %s trajectories to %s\n" "$a" "$outfile"
            fi
            ;;
    esac
done

if [[ ! -e "$done_marker" ]]; then
    echo >&2
    echo "Error: gp did not finish its computation; the output above is incomplete." >&2
    if [[ -n "$outfile" ]]; then
        if [[ "${outfile_is_new:-0}" == 1 ]]; then
            rm -f "$outfile"
            echo "Removed the incomplete $outfile." >&2
        else
            echo "Rows from this failed run may have been appended to $outfile." >&2
        fi
    fi
    exit 1
fi
