#!/bin/sh
# Builds the git repository the fixture's module sources point at, and records
# the commits the tests expect. Runs inside the test container.
set -eu

rm -rf /fx && mkdir -p /fx/work/sub && cd /fx/work
git init -q -b main .

commit() {
  echo "output \"rev\" { value = \"$1\" }" > main.tf
  cp main.tf sub/main.tf
  git add -A && git commit -q -m "$1"
}

commit one && git tag v1.0.0
v1=$(git rev-parse HEAD)
v1_file=$(sha256sum main.tf | cut -d" " -f1)
commit two && git tag -a v2.0.0 -m v2.0.0
v2=$(git rev-parse HEAD)
commit three
main=$(git rev-parse HEAD)

git clone -q --bare /fx/work /fx/mod.git

# The module under test as a git source, the way a consumer installs it: only
# then does it live under the data directory.
mkdir /fx/manifest-work && cp /w/*.tf /fx/manifest-work/ && cd /fx/manifest-work
git init -q -b main . && git add -A && git commit -q -m manifest && git tag test
git clone -q --bare /fx/manifest-work /fx/manifest.git
printf '{"v1":"%s","v1_file":"%s","v2":"%s","main":"%s"}\n' "$v1" "$v1_file" "$v2" "$main" > /fx/expected.json
