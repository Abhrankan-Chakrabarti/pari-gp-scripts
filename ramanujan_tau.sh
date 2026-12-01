#!/bin/bash
# Title:        Ramanujan's Tau Function Explorer (Cross-Platform)
# Description:  Computes tau(n), the coefficients of the modular discriminant
#               Delta(q), for n = 1 to N, with live progress reporting.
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

printf "This program computes Ramanujan's tau function τ(n) for n = 1 to N.\n\n"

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
#   PROGRESS:i:N                -- periodic progress ping
#   TAU:n:value                 -- tau(n) (only emitted if export_flag or N<=1000)
#   DONE:N:zero_found:max_abs:max_n:time -- final summary
GP_SCRIPT="{
    my(N = $N, interval = $INTERVAL, export_flag = $EXPORT_FLAG);
    my(zero_found = 0, max_abs = 0, max_n = 0, t);
    gettime();

    for(n = 1, N,
        t = ramanujantau(n);
        if(t == 0, zero_found = 1);
        if(abs(t) > max_abs, max_abs = abs(t); max_n = n);

        if(export_flag || N <= 1000,
            printf(\"TAU:%d:%d\n\", n, t);
        );

        if(n % interval == 0 && n != N,
            printf(\"PROGRESS:%d:%d\n\", n, N);
        );
    );

    printf(\"DONE:%d:%d:%d:%d:%.3f\n\", N, zero_found, max_abs, max_n, gettime()/1000.0);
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
        echo -e "n\ttau_n" > "$outfile"
    fi
fi

if [[ -z "$outfile" && "$N" -le 1000 ]]; then
    echo -e "n\ttau_n"
fi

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
        TAU)
            if [[ -n "$outfile" ]]; then
                printf "%s\t%s\n" "$a" "$b" >> "$outfile"
            else
                printf "%s\t%s\n" "$a" "$b"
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
            printf "Values computed:  %s\n" "$a"
            if [[ "$b" == "1" ]]; then
                printf "Zero found:       YES — Lehmer's conjecture would be FALSE!\n"
            else
                printf "Zero found:       no (consistent with Lehmer's conjecture)\n"
            fi
            printf "Max |τ(n)|:       %s (at n = %s)\n" "$c" "$d"
            printf "Time elapsed:     %s s\n" "$e"
            if [[ -n "$outfile" ]]; then
                printf "Exported %s values to %s\n" "$a" "$outfile"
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
