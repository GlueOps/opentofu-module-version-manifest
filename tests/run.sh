#!/bin/sh
# Container-side half of scripts/test.sh. Works on a copy so the bind mount
# stays read-only and nothing root-owned lands in the checkout.
set -eu

export GIT_AUTHOR_NAME=fixture GIT_AUTHOR_EMAIL=fixture@example.com
export GIT_COMMITTER_NAME=fixture GIT_COMMITTER_EMAIL=fixture@example.com

cp -r /src /w && cd /w
find . -name .terraform -prune -exec rm -rf {} +
sh tests/setup-fixtures.sh

echo "==> fmt"
tofu fmt -check -diff -recursive

echo "==> validate"
tofu init -backend=false -input=false >/dev/null
tofu validate

echo "==> test"
cd /w/tests/fixture
tofu init -input=false -lockfile=readonly >/dev/null
tofu test

echo "==> test: data directory moved by TF_DATA_DIR"
cd /w/tests/fixture-datadir
export TF_DATA_DIR=/tmp/terraform-data-dir
tofu init -input=false >/dev/null
tofu test

echo "==> test: only a dependency change may dirty the plan"
git init -q -b main .
git add main.tf
git commit -q -m init
tofu apply -input=false -auto-approve >/dev/null
git commit -q --allow-empty -m empty
git checkout -q --detach
echo "# comment" >> main.tf
tofu plan -input=false -detailed-exitcode >/tmp/plan.txt || { cat /tmp/plan.txt; exit 1; }
unset TF_DATA_DIR

echo "==> test: registry and archive sources"
cd /w/tests/fixture-registry
tofu init -input=false >/dev/null
tofu test

echo "==> validate examples/complete"
cd /w/examples/complete
tofu init -backend=false -input=false >/dev/null
tofu validate
