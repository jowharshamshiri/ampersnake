#!/bin/bash
# Copyright 2026 The ampersnake contributors
# SPDX-License-Identifier: Apache-2.0

# Shows that ampersnake's tests find defects: breaks one thing in each of many copies of the can, and checks that the test
# named for it fails. The copies are packages of one build, which runs JOBS actions at a time (default 4).
#
#   tools/mutants.sh WORK [NAME...]
#
# WORK, which must not exist, gets the copies and the logs. NAMEs run only those mutants. The tests run with proofs off,
# since no contract speaks of a result and a proof would accept most of these defects.

set -euo pipefail
root=$(dirname "$(dirname "$(realpath "$0")")")
[ $# -ge 1 ] || { echo "usage: $0 WORK [NAME...]" >&2; exit 2; }
[ ! -e "$1" ] || { echo "error: $1 exists" >&2; exit 1; }
mkdir -p "$1"
work=$(realpath "$1")
shift
only=" $* "
names=()
tests=()

# copy NAME: a package with the can's code, whose proofs are off.
copy() {
  mkdir "$work/$1"
  cp -r "$root/src" "$root/specs" "$root/proofs" "$work/$1/"
  sed -E 's/^(rattle_library|rattle_test)\($/&\n    proved = False,/' "$root/BUILD.bazel" > "$work/$1/BUILD.bazel"
}

# mutant NAME TEST FILE OLD NEW: OLD must be in FILE exactly once.
mutant() {
  local name=$1 test=$2 file=$3 old=$4 new=$5 source rest
  source=$(cat "$root/src/$file"; echo .)
  source=${source%.}
  rest=${source#*"$old"}
  [ "$rest" != "$source" ] || { echo "error: $name: $file has no such text" >&2; exit 1; }
  [ "${rest#*"$old"}" = "$rest" ] || { echo "error: $name: $file has that text more than once" >&2; exit 1; }
  grep -F "fn $test()" "$root/src/tests.rt" > /dev/null || { echo "error: $name: there is no test $test" >&2; exit 1; }
  [ "$only" = "  " ] || [[ $only == *" $name "* ]] || return 0
  names+=("$name")
  tests+=("$test")
  copy "$name"
  printf '%s' "${source/"$old"/"$new"}" > "$work/$name/src/$file"
}

cp "$root/MODULE.bazel" "$work/"
copy unbroken

mutant text-less-than text_is_escaped escape.rt '"&lt;"' '"&gt;"'
mutant text-ampersand escaped_text_reads_back escape.rt "'&' => Some(\"&amp;\")," "'&' => None,"
mutant text-greater-than text_is_escaped escape.rt "'>' => Some(\"&gt;\")," ''
mutant text-no-break-space text_is_escaped escape.rt "'\\u{a0}' => Some(\"&nbsp;\")," ''
mutant attribute-double-quote attributes_are_escaped escape.rt "c == '\"'" "c == '\\0'"
mutant attribute-single-quote attributes_are_escaped escape.rt 'Some("&#39;")' 'None'
mutant single-quote-by-the-standard only_the_single_quote_differs_from_the_standard escape.rt \
  '{ Some("&quot;") } else' $'{ Some("&quot;") } else if c == \'\\\'\' { Some("&#39;") } else'
mutant table-one-character every_name_of_the_table_is_found names.rt 'table::FIRST[entry]' 'table::FIRST[0]'
mutant table-second-character some_names_stand_for_two_characters names.rt "{ None } else { Some(second) }" '{ None } else { None }'
mutant table-meaning names_stand_for_characters table.rt "'\\u{2665}', '\\u{2665}'" "'\\u{2666}', '\\u{2666}'"
mutant shortest-name the_longest_name_counts names.rt 'self.high - self.low > 1' 'false'
mutant no-longer-name a_matcher_says_when_no_longer_name_is_possible names.rt 'self.high - self.low > 1' 'true'
mutant ended-matcher a_matcher_says_when_no_longer_name_is_possible names.rt $'            self.low = self.high;\n' ''
mutant match-length a_matcher_says_when_no_longer_name_is_possible names.rt 'length: self.depth,' 'length: 0,'
mutant semicolon-of-a-match an_attribute_keeps_what_looks_like_a_parameter names.rt "byte == b';'" "byte != b';'"
mutant part-of-a-name names_are_whole names.rt 'if found.length == name.len()' 'if found.length <= name.len()'
mutant search-beyond every_name_of_the_table_is_found names.rt 'beyond && at == byte' 'false'
mutant parameter-equals an_attribute_keeps_what_looks_like_a_parameter unescape.rt "next == '=' || " ''
mutant parameter-letter an_attribute_keeps_what_looks_like_a_parameter unescape.rt ' || next.is_ascii_alphanumeric()' ''
mutant parameter-in-text an_attribute_keeps_what_looks_like_a_parameter unescape.rt 'if in_attribute && !found' 'if !found'
mutant second-dropped some_names_stand_for_two_characters unescape.rt 'out.push(second);' ''
mutant passing names_stand_for_characters unescape.rt 'passing = length;' 'passing = 0;'
mutant lone-ampersand other_ampersands_stay unescape.rt "None => out.push('&')," 'None => {}'
mutant capital-x numbers_stand_for_characters unescape.rt "b'x' | b'X'" "b'x'"
mutant number-semicolon numbers_stand_for_characters unescape.rt "c == ';'" "c == '\\0'"
mutant radix numbers_stand_for_characters unescape.rt $'            16\n' $'            17\n'
mutant no-digits other_ampersands_stay unescape.rt 'numbered(number?)' 'numbered(number.unwrap_or(0))'
mutant word-overflow numbers_too_large_for_a_word_are_too_large unescape.rt \
  'before.saturating_mul(radix).saturating_add(digit).min(TOO_LARGE)' 'before.wrapping_mul(radix).wrapping_add(digit)'
mutant windows-1252 some_numbers_stand_for_others unescape.rt "'\\u{20AC}', '\\u{81}'" "'\\u{80}', '\\u{81}'"
mutant last-high-control some_numbers_stand_for_others unescape.rt 'number <= 0x9F' 'number < 0x9F'
mutant null some_numbers_stand_for_others unescape.rt "Some(c) if c != '\\0' => c," 'Some(c) => c,'

[ ${#names[@]} -gt 0 ] || { echo "error: no mutant has such a name" >&2; exit 1; }
status=0
(cd "$work" && "$root/tools/bazel.sh" test --keep_going --jobs="${JOBS:-4}" --test_output=errors //...) > "$work/build.log" 2>&1 || status=$?
(cd "$work" && "$root/tools/bazel.sh" shutdown)
log_of() { echo "$work/bazel-testlogs/$1/ampersnake_test/test.log"; }

# Without a defect every test has to pass, or a failure would say nothing. Bazel's status is 3 when only tests fail.
[ "$status" = 3 ] || { echo "error: the build ended with $status and not with failed tests: see $work/build.log" >&2; exit 1; }
grep -E '^//unbroken:ampersnake_test .*PASSED' "$work/build.log" > /dev/null ||
  { echo "error: the tests do not pass on the code as it is: see $work/build.log" >&2; exit 1; }

missed=0
for i in "${!names[@]}"; do
  name=${names[i]}
  test=${tests[i]}
  if grep -E "$test.*(FAILED|failed)|(FAILED|failed).*$test" "$(log_of "$name")" > /dev/null; then
    echo "found   $name: the test $test fails"
  else
    echo "MISSED  $name: the test $test does not fail: see $(log_of "$name")"
    missed=1
  fi
done
[ $missed = 0 ] || exit 1
echo "every defect was found: ${#names[@]}"
