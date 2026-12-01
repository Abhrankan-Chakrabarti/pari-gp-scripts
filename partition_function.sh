#!/bin/bash
# Title:        Partition Function Explorer (Cross-Platform)
# Description:  Computes p(n), the number of integer partitions, for n = 0
#               to N, and verifies Ramanujan's congruences.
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

printf "This program computes the partition function p(n) for n = 0 to N.\n\n"

if [[ -n "$1" ]]; then
    N=$1
else
    printf "Enter N (upper bound): "
    read N
fi

outfile=$2

if ! [[ "$N" =~ ^[0-9]+$ ]]; then
    echo "Error: Input must be a non-negative integer."
    exit 1
fi

INTERVAL=$(( (N + 1) / 100 ))
(( INTERVAL < 1000 )) && INTERVAL=1000
(( INTERVAL > N + 1 )) && INTERVAL=$(( N + 1 ))
EXPORT_FLAG=$([[ -n "$outfile" ]] && echo 1 || echo 0)

# All tagged output goes to stdout on one stream:
#   PROGRESS:i:total             -- periodic progress ping
#   PART:n:value                 -- p(n) (only emitted if export_flag or N<=1000)
#   DONE:N:cong5:cong7:cong11:time -- final summary (Ramanujan congruence checks)
GP_SCRIPT="{
    my(N = $N, interval = $INTERVAL, export_flag = $EXPORT_FLAG);
    my(total = N + 1, done_ct = 0);
    my(cong5_ok = 1, cong7_ok = 1, cong11_ok = 1);
    my(p);
    gettime();

    for(n = 0, N,
        p = numbpart(n);
        done_ct++;

        \\\\ Ramanujan's congruences (checked where n is of the right form)
        if(n % 5 == 4 && p % 5 != 0, cong5_ok = 0);
        if(n % 7 == 5 && p % 7 != 0, cong7_ok = 0);
        if(n % 11 == 6 && p % 11 != 0, cong11_ok = 0);

        if(export_flag || N <= 1000,
            printf(\"PART:%d:%d\n\", n, p);
        );

        if(done_ct % interval == 0 && done_ct != total,
            printf(\"PROGRESS:%d:%d\n\", done_ct, total);
        );
    );

    printf(\"DONE:%d:%d:%d:%d:%.3f\n\", N, cong5_ok, cong7_ok, cong11_ok, gettime()/1000.0);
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
        echo -e "n\tp_n" > "$outfile"
    fi
fi

if [[ -z "$outfile" && "$N" -le 1000 ]]; then
    echo -e "n\tp_n"
fi

TOTAL=$(( N + 1 ))

# gp exits 0 even when a statement fails, so completion is proven by the DONE line instead.
done_marker=$(mktemp)
rm -f "$done_marker"
trap 'rm -f "$done_marker"' EXIT

echo "$GP_SCRIPT" | "$GP_CMD" -q | while IFS=: read -r tag a b c d e; do
    tag="${tag//$'\r'/}"; a="${a//$'\r'/}"; b="${b//$'\r'/}"; c="${c//$'\r'/}"; d="${d//$'\r'/}"; e="${e//$'\r'/}"
    case "$tag" in
        PROGRESS)
            draw_bar "$(( a * 100 / b ))" "$a" "$b"
            ;;
        PART)
            if [[ -n "$outfile" ]]; then
                printf "%s\t%s\n" "$a" "$b" >> "$outfile"
            else
                printf "%s\t%s\n" "$a" "$b"
            fi
            ;;
        DONE)
            : > "$done_marker"
            if (( TOTAL > 1000 )); then
                draw_bar 100 "$TOTAL" "$TOTAL"
                printf "\n\n"
            else
                printf "\n"
            fi
            printf "Values computed:        %s (n = 0 to %s)\n" "$TOTAL" "$a"
            [[ "$b" == "1" ]] && printf "p(5n+4) ≡ 0 (mod 5):    holds ✓\n"  || printf "p(5n+4) ≡ 0 (mod 5):    VIOLATED!\n"
            [[ "$c" == "1" ]] && printf "p(7n+5) ≡ 0 (mod 7):    holds ✓\n"  || printf "p(7n+5) ≡ 0 (mod 7):    VIOLATED!\n"
            [[ "$d" == "1" ]] && printf "p(11n+6) ≡ 0 (mod 11):  holds ✓\n" || printf "p(11n+6) ≡ 0 (mod 11):  VIOLATED!\n"
            printf "Time elapsed:           %s s\n" "$e"
            if [[ -n "$outfile" ]]; then
                printf "Exported %s values to %s\n" "$TOTAL" "$outfile"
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
