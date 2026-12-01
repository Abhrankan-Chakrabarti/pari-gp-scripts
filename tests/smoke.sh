#!/bin/bash
# Smoke and regression tests for the scripts in this repository.   Run with:  make test
#
# They use the real gp for known values and input validation, and small stand-ins for gp to
# check what the scripts do when gp fails, prints carriage returns, or is only reachable as
# gp.exe. Expected values were checked independently (mpmath, sympy, plain Python).

cd "$(dirname "$0")/.." || exit 1
ROOT=$PWD

if command -v gp &> /dev/null; then
    REAL_GP=$(command -v gp)
elif command -v gp.exe &> /dev/null; then
    REAL_GP=$(command -v gp.exe)
else
    echo "Error: Pari/GP is needed to run the tests."
    exit 1
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
pass=0
fail=0

ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; [[ -n "$2" ]] && printf '        %s\n' "$2"; }
section() { printf '\n%s\n' "$1"; }

# nominal_args <script>: small, valid arguments; "@" stands for an export file
nominal_args() {
    case $1 in
        carmichael|euler_totient|liouville|mobius|von_mangoldt) echo "30 @" ;;
        euler_pi) echo "10 @" ;;
        jacobi) echo "3 30 @" ;;
        gilbreath) echo "10 1" ;;
        goldbach) echo "20 1" ;;
        dirichlet_zeros) echo "5 2 0 20 15 @" ;;
        riemann_zeros) echo "14 30 15" ;;
        chebyshev_bias|sophie_germain|twin_primes) echo "1000 @" ;;
        collatz) echo "100 @" ;;
        partition_function|ramanujan_tau) echo "20 @" ;;
        prime_gaps) echo "1000" ;;
    esac
}
SCRIPTS="carmichael chebyshev_bias collatz dirichlet_zeros euler_pi euler_totient gilbreath goldbach jacobi liouville mobius partition_function prime_gaps ramanujan_tau riemann_zeros sophie_germain twin_primes von_mangoldt"

# row <file> <first column>: the matching row of a TSV
row() { awk -F'\t' -v k="$2" '$1 == k { print; exit }' "$1"; }
# near <a> <b>: numbers equal to within 1e-9
near() { awk -v a="$1" -v b="$2" 'BEGIN { d = a - b; if (d < 0) d = -d; exit !(d < 1e-9) }'; }
expect_row() {   # description, file, key, expected row (tabs written as \t)
    local got want
    got=$(row "$2" "$3"); want=$(printf '%b' "$4")
    if [[ "$got" == "$want" ]]; then ok "$1"; else bad "$1" "expected [$want] got [$got]"; fi
}

# ---------------------------------------------------------------------------------------
section "1. Syntax"
for s in $SCRIPTS; do
    if bash -n "$s.sh" 2>/dev/null; then ok "$s.sh parses"; else bad "$s.sh parses"; fi
done

# ---------------------------------------------------------------------------------------
section "2. Known values (checked against mpmath / sympy / plain Python)"
z=$(bash ./riemann_zeros.sh 14 30 15 2>&1 | awk '/\+\/-/ { gsub(/\*I/, "", $4); print $4 }')
set -- $z
if near "$1" 14.134725141734693 && near "$2" 21.022039638771555 && near "$3" 25.010857580145688; then
    ok "first three zeros of the Riemann zeta function"; else bad "first three zeros of the Riemann zeta function" "got: $z"; fi
d=$(bash ./dirichlet_zeros.sh 5 2 0 20 15 2>&1 | awk '/\+\/-/ { gsub(/\*I/, "", $4); print $4; exit }')
if near "$d" 6.18357819545085; then ok "first zero of the mod 5 character with chi(2) = i"; else bad "first zero of the mod 5 character with chi(2) = i" "got: $d"; fi
a=$(bash ./dirichlet_zeros.sh 5 2 0 25 15 2>&1 | grep -v realprecision); b=$(bash ./dirichlet_zeros.sh 5 7 0 25 15 2>&1 | grep -v realprecision)
if [[ -n "$a" && "$a" == "$b" ]]; then ok "chi = 7 and chi = 2 (mod 5) are the same character"; else bad "chi = 7 and chi = 2 (mod 5) are the same character"; fi

bash ./collatz.sh 30 "$TMP/collatz.tsv" >/dev/null 2>&1;            expect_row "Collatz: 27 takes 111 steps, peaking at 9232" "$TMP/collatz.tsv" 27 '27\t111\t9232'
bash ./ramanujan_tau.sh 10 "$TMP/tau.tsv" >/dev/null 2>&1
expect_row "Ramanujan tau(2) = -24"  "$TMP/tau.tsv" 2 '2\t-24'
expect_row "Ramanujan tau(5) = 4830" "$TMP/tau.tsv" 5 '5\t4830'
bash ./partition_function.sh 20 "$TMP/part.tsv" >/dev/null 2>&1;     expect_row "p(20) = 627" "$TMP/part.tsv" 20 '20\t627'
bash ./twin_primes.sh 100 "$TMP/twin.tsv" >/dev/null 2>&1
if [[ "$(sed -n 2,4p "$TMP/twin.tsv" | tr '\t\n' ' ')" == "3 5 5 7 11 13 " ]]; then ok "first twin prime pairs"; else bad "first twin prime pairs"; fi
bash ./sophie_germain.sh 100 "$TMP/sg.tsv" >/dev/null 2>&1
if [[ "$(sed -n 2,4p "$TMP/sg.tsv" | tr '\t\n' ' ')" == "2 5 3 7 5 11 " ]]; then ok "first Sophie Germain primes"; else bad "first Sophie Germain primes"; fi
bash ./carmichael.sh 30 "$TMP/carm.tsv" >/dev/null 2>&1;              expect_row "lambda(15) = 4, phi(15) = 8" "$TMP/carm.tsv" 15 '15\t4\t8'
bash ./euler_totient.sh 30 "$TMP/phi.tsv" >/dev/null 2>&1;           expect_row "phi(30) = 8" "$TMP/phi.tsv" 30 '30\t8'
bash ./liouville.sh 30 "$TMP/liou.tsv" >/dev/null 2>&1;               expect_row "Liouville lambda(30) = -1, L(30) = -4" "$TMP/liou.tsv" 30 '30\t-1\t-4'
bash ./mobius.sh 30 "$TMP/mob.tsv" >/dev/null 2>&1;                   expect_row "mu(30) = -1" "$TMP/mob.tsv" 30 '30\t-1'
bash ./jacobi.sh 3 30 "$TMP/jac.tsv" >/dev/null 2>&1
expect_row "Jacobi (3/15) = 0" "$TMP/jac.tsv" 15 '15\t0'
expect_row "Jacobi (3/11) = 1" "$TMP/jac.tsv" 11 '11\t1'

# ---------------------------------------------------------------------------------------
section "3. Invalid input is rejected before gp is involved"
rejects() {   # description, expected message fragment, command...
    local d=$1 frag=$2 out rc; shift 2
    out=$("$@" 2>&1 < /dev/null); rc=$?
    if (( rc != 0 )) && [[ "$out" == *"$frag"* ]]; then ok "$d"; else bad "$d" "exit $rc, output: $(echo "$out" | tail -1)"; fi
}
rejects "dirichlet: chi not coprime to the modulus (8, 2)" "their gcd is" bash ./dirichlet_zeros.sh 8 2 0 20 15
rejects "dirichlet: chi = 0 with modulus 5"                "their gcd is" bash ./dirichlet_zeros.sh 5 0 0 20 15
rejects "dirichlet: modulus 0"                             "at least 1"     bash ./dirichlet_zeros.sh 0 1 0 20 15
rejects "dirichlet: precision 0"                           "precision"      bash ./dirichlet_zeros.sh 5 2 0 20 0
rejects "dirichlet: n1 equal to n2"                        "n1 must be <"   bash ./dirichlet_zeros.sh 5 2 7 7 15
rejects "dirichlet: n1 greater than n2"                    "n1 must be <"   bash ./dirichlet_zeros.sh 5 2 9 3 15
rejects "dirichlet: not a number"                          "whole numbers"  bash ./dirichlet_zeros.sh 5 x 0 20 15
rejects "riemann: n1 equal to n2"                          "n1 must be <"   bash ./riemann_zeros.sh 10 10 15
rejects "riemann: n1 greater than n2"                      "n1 must be <"   bash ./riemann_zeros.sh 30 14 15
rejects "riemann: precision 0"                             "precision"      bash ./riemann_zeros.sh 0 30 0
rejects "riemann: not a number"                            "whole numbers"  bash ./riemann_zeros.sh x 30 15
out=$(bash ./dirichlet_zeros.sh 1 0 0 30 15 2>&1) && ok "dirichlet: modulus 1 (the zeta function) is accepted" || bad "dirichlet: modulus 1 (the zeta function) is accepted"
out=$(bash ./riemann_zeros.sh 0 30 15 2>&1) && ok "riemann: a lower height of 0 is accepted" || bad "riemann: a lower height of 0 is accepted"

# ---------------------------------------------------------------------------------------
section "4. When gp fails, so do the scripts (and no dataset or success message is left behind)"
mkdir -p "$TMP/crash" "$TMP/gperr" "$TMP/stops" "$TMP/errmark"
printf '#!/bin/bash\ncat > /dev/null\necho "  *** simulated gp crash" >&2\nexit 3\n' > "$TMP/crash/gp"
printf '#!/bin/bash\ncat > /dev/null\necho "  ***   at top-level: L=lfuncreate(Mod(2,8))"\necho "  ***   lfuncreate: elements not coprime in znconreylog:"\nexit 0\n' > "$TMP/gperr/gp"
printf '#!/bin/bash\ncat > /dev/null\nexit 0\n' > "$TMP/stops/gp"
printf '#!/bin/bash\ncat > /dev/null\necho "  ***   at top-level: oops"\necho DATA_START\necho DATA_END\necho GP_DONE\necho "METRIC_LOG: Calculation Time: 0.0 s"\nexit 0\n' > "$TMP/errmark/gp"
chmod +x "$TMP/crash/gp" "$TMP/gperr/gp" "$TMP/stops/gp" "$TMP/errmark/gp"
for kind in crash gperr stops errmark; do
    label="gp crashes (exit 3)"
    [[ $kind == gperr ]] && label="gp reports an error but exits 0"
    [[ $kind == stops ]] && label="gp stops silently before finishing (exit 0)"
    [[ $kind == errmark ]] && label="gp reports an error yet still prints the end marker"
    for s in $SCRIPTS; do
        # gilbreath and goldbach only stream gp's output; with no output at all there is nothing to detect
        [[ $kind == stops && ( $s == gilbreath || $s == goldbach ) ]] && continue
        # the streaming scripts judge completion by gp's DONE line, which this stand-in does not imitate
        case $s in chebyshev_bias|collatz|partition_function|prime_gaps|ramanujan_tau|sophie_germain|twin_primes) [[ $kind == errmark ]] && continue ;; esac
        out_file="$TMP/fail_${kind}_$s.tsv"; rm -f "$out_file"
        args=$(nominal_args "$s"); args=${args//@/$out_file}
        res=$(PATH="$TMP/$kind:$PATH" bash "./$s.sh" $args 2>&1 < /dev/null); rc=$?
        claimed=0; echo "$res" | grep -qiE 'successfully exported|^exported ' && claimed=1
        if (( rc != 0 && claimed == 0 )) && [[ ! -e "$out_file" ]]; then ok "$s: $label"; else bad "$s: $label" "exit $rc, claimed success: $claimed, file left: $([[ -e $out_file ]] && echo yes || echo no)"; fi
    done
done

# ---------------------------------------------------------------------------------------
section "5. A gp that prints Windows line endings must not leak them into datasets"
mkdir -p "$TMP/crlf"
printf '#!/bin/bash\n"%s" "$@" | awk '"'"'{ printf "%%s\\r\\n", $0 }'"'"'\n' "$REAL_GP" > "$TMP/crlf/gp"; chmod +x "$TMP/crlf/gp"
for s in $SCRIPTS; do
    args=$(nominal_args "$s"); [[ "$args" == *"@"* ]] || continue
    out_file="$TMP/crlf_$s.tsv"; rm -f "$out_file"; args=${args//@/$out_file}
    PATH="$TMP/crlf:$PATH" bash "./$s.sh" $args > /dev/null 2>&1 < /dev/null
    if [[ -s "$out_file" && "$(tr -cd '\r' < "$out_file" | wc -c | tr -d ' ')" == 0 ]]; then ok "$s: exported TSV has no carriage returns"; else bad "$s: exported TSV has no carriage returns"; fi
done

# ---------------------------------------------------------------------------------------
section "6. gp reachable only as gp.exe"
SHIM="$TMP/shim"; mkdir -p "$SHIM"
for t in bash env sed grep tr tee mktemp awk seq cat head tail rm sort uniq wc cut date sleep expr basename dirname readlink ls mv cp mkdir touch tput stty xargs; do
    p=$(command -v "$t" 2> /dev/null) && [[ -x "$p" ]] && ln -sf "$p" "$SHIM/$t"
done
printf '#!/bin/bash\nexec "%s" "$@"\n' "$REAL_GP" > "$SHIM/gp.exe"; chmod +x "$SHIM/gp.exe"
for s in $SCRIPTS; do
    args=$(nominal_args "$s"); args=${args// @/}
    if env PATH="$SHIM" bash "./$s.sh" $args > /dev/null 2>&1 < /dev/null; then ok "$s runs with only gp.exe on the PATH"; else bad "$s runs with only gp.exe on the PATH"; fi
done

# ---------------------------------------------------------------------------------------
section "7. Progress bar"
for s in chebyshev_bias collatz partition_function prime_gaps ramanujan_tau sophie_germain twin_primes; do
    if bash -c "$(sed -n '/^draw_bar()/,/^}/p' "$s.sh"); draw_bar 0 0 100" 2> /dev/null | tr '\r' '\n' | grep -q '\[-' ; then ok "$s: an empty bar at 0% has no '#'"; else bad "$s: an empty bar at 0% has no '#'"; fi
done

printf '\n%d passed, %d failed\n' "$pass" "$fail"
(( fail == 0 ))
