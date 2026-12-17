#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
test "$(aws sts get-caller-identity --query Account --output text)" = 873655192088
repo=$(gh api repos/BhanuVardhan24/framefeed-app)
jq -e '.private and .default_branch=="main"' <<< "$repo" >/dev/null
file=ownership.auto.tfvars
if [[ ! -e "$file" ]]; then
  terraform init -input=false
  states=$(terraform state pull)
  if [[ -n "$states" ]]; then
    own=$(jq -er '.outputs.provider_owned.value | tostring' <<< "$states")
    if [[ "$own" == true ]]; then shared=false; else shared=true; fi
  else
    arn=$(aws iam list-open-id-connect-providers --output json | jq -r '.OpenIDConnectProviderList[].Arn | select(endswith("/token.actions.githubusercontent.com"))')
    shared=false
    if [[ -n "$arn" ]]; then
      aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$arn" | jq -e '.ClientIDList | index("sts.amazonaws.com") != null' >/dev/null
      shared=true
    fi
  fi
  printf 'existing_provider = %s\nowner_id = %s\nrepo_id = %s\n' "$shared" "$(jq .owner.id <<< "$repo")" "$(jq .id <<< "$repo")" > "$file"
fi
terraform init -input=false
terraform fmt
terraform validate
terraform plan -out=github.tfplan
