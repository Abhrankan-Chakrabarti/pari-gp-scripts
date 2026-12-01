#!/bin/bash
# Title:        Jacobi Symbol
# Description:  Computes the Jacobi symbol (a/n) for a given a across all odd
#               integers n up to N, or for a fixed pair (a, n).
# Dependencies: pari-gp (Computer Algebra System)

# Check for Pari/GP
if command -v gp &> /dev/null; then
    GP_CMD="gp"
elif command -v gp.exe &> /dev/null; then
    GP_CMD="gp.exe"
else
    echo "Error: Pari/GP is not installed. See README for install instructions."
    exit 1
fi

# Run a gp program and capture everything it prints (carriage returns removed) in a file.
# gp exits 0 even when a statement fails, so success requires all of: gp exited 0, it printed
# no error report, and the program reached its end marker.
#   run_gp_checked <program> <output file> <end marker> [extra gp options...]
run_gp_checked() {
    local program=$1 out=$2 marker=$3
    shift 3
    (set -o pipefail; printf '%s\n' "$program" | "$GP_CMD" -q "$@" 2>&1 | tr -d '\r' > "$out") || return 1
    grep -q "^$marker" "$out" && ! grep -qE '\*\*\* +(at top-level|in function|user error)' "$out"
}

printf "This program computes the Jacobi symbol (a/n).\n\n"

# Accept arguments or prompt
if [[ -n "$1" ]]; then
    a=$1
else
    printf "Enter a: "
    read a
fi

if [[ -n "$2" ]]; then
    N=$2
else
    printf "Enter N (upper bound for odd n): "
    read N
fi

outfile=$3

# Validate input
if ! [[ "$a" =~ ^-?[0-9]+$ ]]; then
    echo "Error: a must be an integer."
    exit 1
fi

if ! [[ "$N" =~ ^[0-9]+$ ]] || (( N < 1 )); then
    echo "Error: N must be a positive integer."
    exit 1
fi

# Run Pari/GP
if [[ -n "$outfile" ]]; then
    # TSV export mode — tagged stream pipeline
    GP_SCRIPT="{
        my(a=$a, N=$N, j);
        gettime();
        print(\"DATA_START\");
        forstep(n=1, N, 2,
            j = kronecker(a, n);
            print(n, \"\t\", j)
        );
        print(\"DATA_END\");
        printf(\"Calculation Time: %.3f s\n\", gettime()/1000.0);
    }"

    gp_out=$(mktemp)
    trap 'rm -f "$gp_out"' EXIT
    if ! run_gp_checked "$GP_SCRIPT" "$gp_out" DATA_END; then
        echo "Error: gp did not finish successfully; nothing was written to $outfile." >&2
        grep -v '^DATA' "$gp_out" | head -n 20 >&2
        exit 1
    fi
    test -e "$outfile" || echo -e "n\tjacobi($a,n)" > "$outfile"
    sed -n '/DATA_START/,/DATA_END/p' "$gp_out" | grep -v DATA_START | grep -v DATA_END >> "$outfile"
    grep -v "^DATA" "$gp_out" >&2
    echo "Successfully exported values to $outfile" >&2
else
    # Terminal display mode
    printf "n     (%d/n)\n" "$a"
    echo "------------"

    GP_SCRIPT="{
        my(a=$a, N=$N, j);
        gettime();
        forstep(n=1, N, 2,
            j = kronecker(a, n);
            printf(\"%d\t%d\n\", n, j)
        );
        printf(\"Calculation Time: %.3f s\n\", gettime()/1000.0);
    }"

    echo "$GP_SCRIPT" | "$GP_CMD" -q
fi

