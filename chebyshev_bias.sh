#!/bin/bash
# Title:        Chebyshev's Bias Explorer (Cross-Platform)
# Description:  Tracks the "prime race" between primes ≡ 3 (mod 4) and
#               primes ≡ 1 (mod 4) among the first n odd primes, with
#               live progress reporting and optional TSV export.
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

printf "This program tracks Chebyshev's bias: the race between primes ≡ 3 (mod 4) and primes ≡ 1 (mod 4).\n\n"

if [[ -n "$1" ]]; then
    n=$1
else
    printf "Enter the number of odd primes to scan (n): "
    read n
fi

outfile=$2

if ! [[ "$n" =~ ^[0-9]+$ ]] || (( n < 1 )); then
    echo "Error: Input must be a positive integer."
    exit 1
fi

INTERVAL=$(( n / 100 ))
(( INTERVAL < 1000 )) && INTERVAL=1000
(( INTERVAL > n ))    && INTERVAL=n

EXPORT_FLAG=$([[ -n "$outfile" ]] && echo 1 || echo 0)

# All tagged output goes to stdout on one stream:
#   PROGRESS:i:n                 -- periodic progress ping
#   COUNT:i:c3:c1:lead           -- running tally (only emitted if export_flag)
#   DONE:n:last:c3:c1:lead_pct:time -- final summary
GP_SCRIPT="{
    my(n = $n, interval = $INTERVAL, export_flag = $EXPORT_FLAG);
    my(p = 2, count3 = 0, count1 = 0);
    gettime();

    for(i = 1, n,
        p = nextprime(p + 1);
        if(p % 4 == 3, count3++, if(p % 4 == 1, count1++));

        if(export_flag,
            printf(\"COUNT:%d:%d:%d:%d\n\", i, count3, count1, count3 - count1);
        );

        if(i % interval == 0 && i != n,
            printf(\"PROGRESS:%d:%d\n\", i, n);
        );
    );

    my(lead_pct = 100.0 * count3 / (count3 + count1));
    printf(\"DONE:%d:%d:%d:%d:%.2f:%.3f\n\", n, p, count3, count1, lead_pct, gettime()/1000.0);
}"

draw_bar() {
    local pct=$1 cur=$2 total=$3
    local filled=$(( pct * 40 / 100 ))
    local empty=$(( 40 - filled ))
    local bar space
    bar=$(printf '%0.s#' $(seq 1 $filled) 2>/dev/null)
    space=$( (( empty > 0 )) && printf '%0.s-' $(seq 1 $empty) 2>/dev/null || true)
    printf "\r  [%s%s] %d%% (%d / %d)" "$bar" "$space" "$pct" "$cur" "$total"
}

if [[ -n "$outfile" ]]; then
    test -e "$outfile" || echo -e "i\tcount_3mod4\tcount_1mod4\tlead" > "$outfile"
fi

echo "$GP_SCRIPT" | "$GP_CMD" -q | while IFS=: read -r tag a b c d e f; do
    tag="${tag//$'\r'/}"; a="${a//$'\r'/}"; b="${b//$'\r'/}"; c="${c//$'\r'/}"; d="${d//$'\r'/}"; e="${e//$'\r'/}"; f="${f//$'\r'/}"
    case "$tag" in
        PROGRESS)
            draw_bar "$(( a * 100 / b ))" "$a" "$b"
            ;;
        COUNT)
            printf "%s\t%s\t%s\t%s\n" "$a" "$b" "$c" "$d" >> "$outfile"
            ;;
        DONE)
            draw_bar 100 "$a" "$a"
            printf "\n\n"
            printf "Total Primes Scanned:      %s\n" "$a"
            printf "Last Prime Reached:        %s\n" "$b"
            printf "Primes ≡ 3 (mod 4):        %s\n" "$c"
            printf "Primes ≡ 1 (mod 4):        %s\n" "$d"
            printf "3-mod-4 lead:               %s%%\n" "$e"
            printf "Time elapsed:               %s s\n" "$f"
            if [[ -n "$outfile" ]]; then
                printf "Exported race data to %s\n" "$outfile"
            fi
            ;;
    esac
done
