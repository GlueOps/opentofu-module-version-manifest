#!/bin/sh
# Builds the git repository the fixture's module sources point at, and records
# the commits the tests expect. Runs inside the test container.
set -eu

export GIT_AUTHOR_NAME=fixture GIT_AUTHOR_EMAIL=fixture@example.com
export GIT_COMMITTER_NAME=fixture GIT_COMMITTER_EMAIL=fixture@example.com

rm -rf /fx && mkdir -p /fx/work/sub && cd /fx/work
git init -q -b main .

commit() {
  echo "output \"rev\" { value = \"$1\" }" > main.tf
  cp main.tf sub/main.tf
  git add -A && git commit -q -m "$1"
}

commit one && git tag v1.0.0
v1=$(git rev-parse HEAD)
commit two && git tag -a v2.0.0 -m v2.0.0
v2=$(git rev-parse HEAD)
commit three
main=$(git rev-parse HEAD)

git clone -q --bare /fx/work /fx/mod.git
printf '{"v1":"%s","v2":"%s","main":"%s"}\n' "$v1" "$v2" "$main" > /fx/expected.json
