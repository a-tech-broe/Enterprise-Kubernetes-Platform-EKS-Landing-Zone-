#!/usr/bin/env bash
# Usage: verify-rollout.sh <cluster> <app> <tag>
# Runs the rollout check on the management host through a restricted SSM document.
set -euo pipefail

cluster=$1 app=$2 tag=$3

instance=$(aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=$cluster-management" Name=instance-state-name,Values=running \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)
if [[ "$instance" == None ]]; then
  echo "No running management host found for $cluster" >&2
  exit 1
fi

command=$(aws ssm send-command --instance-ids "$instance" \
  --document-name "$cluster-verify-rollout" --parameters "app=$app,tag=$tag" \
  --query Command.CommandId --output text)

status=Pending
for _ in $(seq 1 170); do
  sleep 10
  status=$(aws ssm get-command-invocation --command-id "$command" --instance-id "$instance" \
    --query Status --output text 2>/dev/null || echo Pending)
  case "$status" in
    Pending | InProgress | Delayed) ;;
    *) break ;;
  esac
done

aws ssm get-command-invocation --command-id "$command" --instance-id "$instance" \
  --query '[StandardOutputContent, StandardErrorContent]' --output text
echo "Rollout check: $status"
[[ "$status" == Success ]]
