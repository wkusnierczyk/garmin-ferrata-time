#!/usr/bin/env bash
# Refuses the Google Play upload unless the repository is set up as companion/android/release.md
# says (#242): the `play` environment, which Google's condition names, has a required reviewer and
# admits v* tags alone; and an active tag ruleset covers v* tags for creation, update and deletion.
#
# A guard against a missing or loosened setting, not the gate itself: it runs from the tagged
# commit's own workflow, which whoever pushes the tag also writes. The gate is GitHub's: a job that
# names an environment with a required reviewer waits for the approval before it starts. But GitHub
# creates an environment a workflow names that does not exist, unprotected, and runs the job at
# once; this check is what stops an upload then.
#
# Usage: check-play-environment.sh <owner/repo> <environment>
# Reads the repository's settings with gh (GH_TOKEN; read access is enough). Prints what it found,
# and every setting that is missing, with a ::error:: line each.
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "usage: $0 <owner/repo> <environment>" >&2
  exit 2
fi
repo=$1 environment=$2
problems=0
problem() { echo "::error::$1 (companion/android/release.md, One-time setup)"; problems=$((problems + 1)); }

if ! env_json=$(gh api "repos/$repo/environments/$environment" 2>&1); then
  echo "$env_json"
  problem "Could not read the environment $environment"
  exit 1
fi
reviewers=$(jq '[.protection_rules[]? | select(.type == "required_reviewers") | .reviewers[]?] | length' <<<"$env_json")
custom=$(jq -r '.deployment_branch_policy.custom_branch_policies // false' <<<"$env_json")
protected=$(jq -r '.deployment_branch_policy.protected_branches // false' <<<"$env_json")
echo "Environment $environment: $reviewers required reviewer(s); custom deployment rules $custom; protected branches $protected"
[ "$reviewers" -gt 0 ] || problem "The environment $environment has no required reviewer"
if [ "$custom" != true ] || [ "$protected" != false ]; then
  problem "The environment $environment does not admit v* tags alone (deployment branches and tags: selected, a tag rule v*)"
else
  policies=$(gh api "repos/$repo/environments/$environment/deployment-branch-policies" \
    --jq '[.branch_policies[] | .type + " " + .name] | sort | join(", ")')
  echo "Deployment rules: $policies"
  [ "$policies" = "tag v*" ] || problem "The environment $environment admits $policies, not the tag rule v* alone"
fi

# Each active tag ruleset's details; the rules it enforces on refs/tags/v*, together.
covered=$(
  for id in $(gh api "repos/$repo/rulesets" --jq '.[] | select(.target == "tag" and .enforcement == "active") | .id'); do
    gh api "repos/$repo/rulesets/$id" \
      --jq 'select(.conditions.ref_name.include | index("refs/tags/v*")) | .rules[].type'
  done | sort -u | tr '\n' ' '
)
echo "Tag rules on refs/tags/v*: ${covered:-none}"
for rule in creation update deletion; do
  [[ " $covered" == *" $rule "* ]] || problem "No active tag ruleset restricts $rule of v* tags"
done

if [ "$problems" -gt 0 ]; then
  exit 1
fi
echo "The $environment environment and the v* tag rulesets are set up."
