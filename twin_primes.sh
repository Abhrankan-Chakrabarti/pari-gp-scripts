#!/bin/bash
# Title:        Twin Primes Explorer (Cross-Platform)
# Description:  Finds twin prime pairs (p, p+2) among the first n primes,
#               with live progress reporting and optional TSV export.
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

printf "This program finds twin prime pairs among the first n primes.\n\n"

if [[ -n "$1" ]]; then
    n=$1
else
    printf "Enter the number of primes (n): "
    read n
fi

outfile=$2

if ! [[ "$n" =~ ^[0-9]+$ ]] || (( n < 2 )); then
    echo "Error: Input must be an integer >= 2."
    exit 1
fi

INTERVAL=$(( n / 100 ))
(( INTERVAL < 1000 )) && INTERVAL=1000
(( INTERVAL > n ))    && INTERVAL=n

EXPORT_FLAG=$([[ -n "$outfile" ]] && echo 1 || echo 0)

# All tagged output goes to stdout on one stream:
#   PROGRESS:i:n           -- periodic progress ping
#   PAIR:p:p+2             -- a twin prime pair (only emitted if export_flag)
#   DONE:n:last:count:time -- final summary
GP_SCRIPT="{
    my(n = $n, interval = $INTERVAL, export_flag = $EXPORT_FLAG);
    my(p_prev = 2, p_curr, twin_count = 0);
    gettime();

    for(i = 2, n,
        p_curr = nextprime(p_prev + 1);
        if(p_curr - p_prev == 2,
            twin_count++;
            if(export_flag, printf(\"PAIR:%d:%d\n\", p_prev, p_curr));
        );
        p_prev = p_curr;

        if(i % interval == 0 && i != n,
            printf(\"PROGRESS:%d:%d\n\", i, n);
        );
    );

    printf(\"DONE:%d:%d:%d:%.3f\n\", n, p_prev, twin_count, gettime()/1000.0);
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
        echo -e "p\tp_plus_2" > "$outfile"
    fi
fi

# gp exits 0 even when a statement fails, so completion is proven by the DONE line instead.
done_marker=$(mktemp)
rm -f "$done_marker"
trap 'rm -f "$done_marker"' EXIT

echo "$GP_SCRIPT" | "$GP_CMD" -q | while IFS=: read -r tag a b c d; do
    tag="${tag//$'\r'/}"; a="${a//$'\r'/}"; b="${b//$'\r'/}"; c="${c//$'\r'/}"; d="${d//$'\r'/}"
    case "$tag" in
        PROGRESS)
            draw_bar "$(( a * 100 / b ))" "$a" "$b"
            ;;
        PAIR)
            printf "%s\t%s\n" "$a" "$b" >> "$outfile"
            ;;
        DONE)
            : > "$done_marker"
            draw_bar 100 "$a" "$a"
            printf "\n\n"
            printf "Total Primes Processed: %s\n" "$a"
            printf "Last Prime Reached:     %s\n" "$b"
            printf "Twin pairs found:       %s\n" "$c"
            printf "Time elapsed:           %s s\n" "$d"
            if [[ -n "$outfile" ]]; then
                printf "Exported %s twin pairs to %s\n" "$c" "$outfile"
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
