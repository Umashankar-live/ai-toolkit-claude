#!/usr/bin/env node
// Regression test for guard-commands.js. Run: node .claude/hooks/guard-commands.test.js  (exit 0 = all pass)
'use strict';
const { decide } = require('./guard-commands.js');

const cases = {
  'kubectl get pods -A': null,
  'kubectl -n qa delete pod x': 'ask',
  'kubectl rollout restart deploy/api -n qa': 'ask',
  'terraform plan': null,
  'terraform apply -auto-approve': 'deny',
  'terraform -chdir=infra/terraform/envs/dev destroy': 'deny',
  'git status': null,
  'git push origin feat/x': 'ask',
  'git push --force origin main': 'deny',
  'docker build -t x .': null,
  'docker run --rm -p 8080:8080 x': null,
  'docker push 1.dkr.ecr.us-east-1.amazonaws.com/x:1': 'deny',
  'docker buildx build --platform linux/amd64 --push .': 'deny',
  'aws eks describe-cluster --name x': null,
  'aws ec2 terminate-instances --instance-ids i-1': 'ask',
  'aws secretsmanager get-secret-value --secret-id x': 'deny',
  'helm template deploy/helm/app': null,
  'helm upgrade --install x .': 'ask',
  'argocd app get x': null,
  'argocd app sync x': 'ask',
  'rm -rf build': 'deny',
  'Remove-Item .\\x -Recurse -Force': 'deny',
  'curl -fsS localhost:8080/healthz': null,
  'curl -X POST https://x': 'ask',
  'Invoke-RestMethod -Method Post https://x': 'ask',
  'gh run view 1 --log': null,
  'gh pr create --fill': 'ask',
};

let failed = 0;
for (const [command, expected] of Object.entries(cases)) {
  const d = decide(command);
  const got = d ? d.permissionDecision : null;
  if (got !== expected) {
    failed++;
    console.log(`FAIL  ${command}  expected=${expected}  got=${got}`);
  }
}
console.log(failed ? `${failed} of ${Object.keys(cases).length} failed` : `all ${Object.keys(cases).length} cases pass`);
process.exit(failed ? 1 : 0);
