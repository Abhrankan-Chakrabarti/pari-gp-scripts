#!/bin/bash
# Riemann Zeta Zero Generator

if command -v gp &> /dev/null; then
    GP_CMD="gp"
elif command -v gp.exe &> /dev/null; then
    GP_CMD="gp.exe"
else
    echo "Error: Pari/GP not installed."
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

# Accept arguments or prompt
n1=${1:-$(read -p "Enter n1 : " val; echo $val)}
n2=${2:-$(read -p "Enter n2 : " val; echo $val)}
p=${3:-$(read -p "Enter precision : " val; echo $val)}

# Validate
if ! [[ "$n1" =~ ^[0-9]+$ && "$n2" =~ ^[0-9]+$ && "$p" =~ ^[0-9]+$ ]]; then
    echo "Error: Inputs must be whole numbers (0 or greater)."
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

# Run Pari/GP. The { } block makes any gp error abort everything after it, and GP_DONE is only
# printed when the whole computation worked.
GP_SCRIPT=$(cat <<EOF
\\p $p
{
L = lfuncreate(1);
v = lfunzeros(L, [$n1, $n2]);
for(i=1, #v, printf("%3d: 0.5 +/- %s*I\\n", i, v[i]));
print("GP_DONE");
}
EOF
)

gp_out=$(mktemp)
trap 'rm -f "$gp_out"' EXIT
if ! run_gp_checked "$GP_SCRIPT" "$gp_out" GP_DONE; then
    echo "Error: gp did not finish successfully." >&2
    head -n 20 "$gp_out" >&2
    exit 1
fi
grep -v '^GP_DONE' "$gp_out"
