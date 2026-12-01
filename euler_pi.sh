#!/bin/bash
# Title:        Euler Product Approximation of π
# Description:  Approximates π using Euler's product formula truncated at the first n primes.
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

printf "This program approximates π using Euler's product formula with the first n primes.\n\n"

# Accept arguments
n=$1
outfile=$2

if [[ -z "$n" ]]; then
    printf "Enter the number of primes (n): "
    read n
fi

# Validate input
if ! [[ "$n" =~ ^[0-9]+$ ]] || (( n < 1 )); then
    echo "Error: Input must be a positive integer."
    exit 1
fi

# Run Pari/GP — streams primes via nextprime() instead of allocating a full
# vector, avoiding PARI stack overflows for large n; stack size raised as
# a safety margin regardless
GP_SCRIPT="{
    my(n=$n);
    my(p = 1, product = 1.0);

    gettime();
    for(i=1, n,
        p = nextprime(p + 1);
        product *= 1.0 / (1.0 - 1.0/(p^2))
    );

    my(approx_pi = sqrt(6.0 * product));
    my(err = abs(approx_pi - Pi));

    if(\"$outfile\" != \"\",
        print(\"DATA_START\");
        printf(\"%d\\t%.15g\\t%.15g\\n\", n, approx_pi, err);
        print(\"DATA_END\")
    );

    print(\"Using first \", n, \" primes:\");
    print(\"Approximation of π = \", approx_pi);
    print(\"Actual π = \", Pi);
    printf(\"Error = %.10g\\n\", err);
    printf(\"Time: %.3f s\\n\", gettime()/1000.0);
}"

if [[ -n "$outfile" ]]; then
    gp_out=$(mktemp)
    trap 'rm -f "$gp_out"' EXIT
    if ! run_gp_checked "$GP_SCRIPT" "$gp_out" DATA_END --stacksize 1000000000; then
        echo "Error: gp did not finish successfully; nothing was written to $outfile." >&2
        head -n 20 "$gp_out" >&2
        exit 1
    fi
    test -e "$outfile" || echo -e "n\tapprox_pi\terror" > "$outfile"
    sed -n '/DATA_START/,/DATA_END/p' "$gp_out" | grep -v DATA_START | grep -v DATA_END | sed 's/ \([eE]\)/\1/g' >> "$outfile"
    echo "Exported result to $outfile"
else
    echo "$GP_SCRIPT" | "$GP_CMD" -q --stacksize 1000000000
fi

