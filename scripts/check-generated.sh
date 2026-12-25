#!/bin/sh
# Check that committed generated modules are what their definitions generate.
#
#   sh check-generated.sh GENERATOR_MODULE FILE...
#
# Run it in the package that holds the generator. A generator writes unformatted
# source and the committed files are formatted, so this formats the generated
# side and then compares. The committed files are put back in every case.
set -eu
generator=$1
shift

saved=$(mktemp -d)
restore() {
  number=0
  for file in "$@"; do
    number=$((number + 1))
    if [ -f "$saved/$number" ]; then cp "$saved/$number" "$file"; fi
  done
  rm -rf "$saved"
}
trap 'restore "$@"' EXIT
trap 'exit 1' HUP INT TERM

number=0
for file in "$@"; do
  number=$((number + 1))
  cp "$file" "$saved/$number"
  # A file that the generator does not write keeps this line and fails.
  echo "// The generator did not write this file." >>"$file"
done

gleam run -m "$generator"
gleam format "$@"

number=0
stale=0
for file in "$@"; do
  number=$((number + 1))
  if ! diff -u "$saved/$number" "$file"; then
    echo "$file is not what $generator generates" >&2
    stale=1
  fi
done
exit "$stale"
