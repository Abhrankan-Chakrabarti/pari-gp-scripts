#!/bin/bash
# Title:        Dirichlet L-function Zeros
# Description:  Computes non-trivial zeros of a Dirichlet L-function
#               for a given modulus and character index.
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

printf "This program computes zeros of a Dirichlet L-function.\n\n"

# Accept arguments or prompt
if [[ -n "$1" ]]; then
    modulus=$1
else
    printf "Enter modulus (q): "
    read modulus
fi

if [[ -n "$2" ]]; then
    chi=$2
else
    printf "Enter character index (chi): "
    read chi
fi

if [[ -n "$3" ]]; then
    n1=$3
else
    printf "Enter lower bound (n1): "
    read n1
fi

if [[ -n "$4" ]]; then
    n2=$4
else
    printf "Enter upper bound (n2): "
    read n2
fi

if [[ -n "$5" ]]; then
    p=$5
else
    printf "Enter precision: "
    read p
fi

outfile=$6

# Validate input
if ! [[ "$modulus" =~ ^[0-9]+$ && "$chi" =~ ^[0-9]+$ && "$n1" =~ ^[0-9]+$ && "$n2" =~ ^[0-9]+$ && "$p" =~ ^[0-9]+$ ]]; then
    echo "Error: All inputs must be whole numbers (0 or greater)."
    exit 1
fi

if (( modulus < 1 )); then
    echo "Error: modulus must be at least 1."
    exit 1
fi

if (( p < 1 )); then
    echo "Error: precision must be at least 1."
    exit 1
fi

# gp searches the height interval [n1, n2], which must be non-empty
if (( n1 >= n2 )); then
    echo "Error: n1 must be < n2."
    exit 1
fi

# gp builds the character as Mod(chi, modulus), which requires gcd(chi, modulus) = 1.
# Without this check gp raises an error, carries on with an unassigned L, and would report
# the zeros of a different function (the Riemann zeta function) as if they were the answer.
g_a=$chi
g_b=$modulus
while (( g_b != 0 )); do
    g_t=$(( g_a % g_b ))
    g_a=$g_b
    g_b=$g_t
done
if (( g_a != 1 )); then
    echo "Error: chi ($chi) must be coprime to the modulus ($modulus); their gcd is $g_a."
    exit 1
fi

# FIX: Calculate starting index offset if appending to an existing file
start_idx=0
if [[ -n "$outfile" && -f "$outfile" ]]; then
    # Get the first column of the last line
    last_idx=$(tail -n 1 "$outfile" | awk '{print $1}')
    # Verify it is a valid number (ignores header line)
    if [[ "$last_idx" =~ ^[0-9]+$ ]]; then
        start_idx=$last_idx
    fi
fi

# Run Pari/GP
# FIX: Added $start_idx to the print loop index
GP_SCRIPT="
\\p $p
{
L = lfuncreate(Mod($chi, $modulus));
v = lfunzeros(L, [$n1, $n2]);
if(\"$outfile\" != \"\", print(\"DATA_START\"); for(i=1, #v, print(i + $start_idx, \"\\t\", v[i])); print(\"DATA_END\"), for(i=1, #v, printf(\"%3d: 0.5 +/- %s*I\n\", i, v[i])));
print(\"GP_DONE\");
}
"

# A gp error aborts the whole { } block above, so GP_DONE is only printed when everything worked.
gp_out=$(mktemp)
trap 'rm -f "$gp_out"' EXIT
if ! run_gp_checked "$GP_SCRIPT" "$gp_out" GP_DONE; then
    echo "Error: gp did not finish successfully." >&2
    head -n 20 "$gp_out" >&2
    exit 1
fi

if [[ -n "$outfile" ]]; then
    test -e "$outfile" || echo -e "index\timaginary_part" > "$outfile"
    sed -n '/DATA_START/,/DATA_END/p' "$gp_out" | grep -v DATA_START | grep -v DATA_END >> "$outfile"
    echo "Exported result to $outfile"
else
    grep -v '^GP_DONE' "$gp_out"
fi
