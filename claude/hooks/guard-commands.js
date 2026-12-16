#!/usr/bin/env node
// PreToolUse guard for Claude Code (Bash and PowerShell tools).
// Returns deny (class X) or ask (class S) for risky shell commands, as defined in .claude/rules/guardrails.md.
// Permission rules in .claude/settings.json are prefix matches; this hook also catches flags placed before the verb,
// e.g. "kubectl -n qa delete pod x". Test it with: node .claude/hooks/guard-commands.test.js
'use strict';

// Class X in .claude/rules/guardrails.md: never run from chat.
const DENY = [
  [/\bterraform\b.*\b(apply|destroy|import|taint|untaint|force-unlock|state\s+(rm|mv|push|replace-provider))\b/, 'Terraform state changes run only in CI after a reviewed plan.'],
  [/\bgit\b.*\bpush\b.*(\s--force\b|\s-f\b|\s--force-with-lease\b|\s\+\S)/, 'Force push is never allowed from chat.'],
  [/\bdocker\s+(push|login)\b|\bdocker\s+buildx\s+build\b.*--push\b/, 'Images reach ECR only through CI.'],
  [/\baws\b.*\b(iam\s+create-access-key|secretsmanager\s+get-secret-value|ecr\s+batch-delete-image)\b/, 'Secrets and image deletion are out of scope for chat.'],
  [/\b(rm\s+-[a-zA-Z]*[rf]\b|Remove-Item\b.*-Recurse|del\s+\/s\b|rmdir\s+\/s\b)/, 'Recursive delete is not allowed from chat.'],
];

// Class S in .claude/rules/guardrails.md: shared change, needs an explicit "yes" for this exact action.
const ASK = [
  /\bkubectl\b.*\b(apply|create|delete|edit|patch|replace|scale|drain|cordon|uncordon|taint|label|annotate|exec|cp|port-forward)\b/,
  /\bkubectl\b.*\brollout\s+(restart|undo|pause|resume)\b/,
  /\bhelm\b.*\b(install|upgrade|uninstall|delete|rollback|push|repo\s+add)\b/,
  /\baws\b.*\s(create|delete|put|update|modify|attach|detach|remove|terminate|start|stop|reboot|run|register|deregister|tag|untag|set|enable|disable|restore|invoke|associate|disassociate|authorize|revoke)-[a-z-]+/,
  /\baws\b.*\bs3\s+(cp|mv|rm|sync)\b/,
  /\bargocd\b.*\b(app\s+(sync|delete|set|rollback|terminate-op|patch)|proj\s+(create|delete|set)|repo\s+(add|rm)|cluster\s+(add|rm))\b/,
  /\bgit\s+(-C\s+\S+\s+)?(push|commit|merge|rebase|reset|clean|tag|branch\s+-[dD]|checkout\s+--|restore)\b/,
  /\bgh\b.*\b(pr\s+(create|merge|close|review|comment|edit)|run\s+(rerun|cancel|delete)|workflow\s+(run|enable|disable)|release\s+(create|delete)|secret|variable|repo\s+(create|delete|edit))\b/,
  /\baz\b.*\b(pipelines\s+(run|create|delete|update)|repos\s+pr\s+(create|update|set-vote))\b/,
  /\bdocker\s+(rm|rmi|system\s+prune|image\s+(prune|rm)|container\s+(prune|rm)|volume\s+(prune|rm))\b/,
  /\b(curl|Invoke-RestMethod|Invoke-WebRequest|irm|iwr)\b.*\s(-X\s*|--request\s+|-Method\s+)(POST|PUT|PATCH|DELETE)\b/i,
];

function decide(command) {
  for (const [re, why] of DENY) {
    if (re.test(command)) return { permissionDecision: 'deny', permissionDecisionReason: `Guardrail (class X): ${why}` };
  }
  if (ASK.some((re) => re.test(command))) {
    return {
      permissionDecision: 'ask',
      permissionDecisionReason: 'Guardrail (class S): shared change - post the CONFIRM block and run only after an explicit "yes".',
    };
  }
  return null;
}

if (require.main === module) {
  let raw = '';
  process.stdin.setEncoding('utf8');
  process.stdin.on('data', (c) => (raw += c));
  process.stdin.on('end', () => {
    let command = '';
    try {
      command = String((JSON.parse(raw).tool_input || {}).command || '');
    } catch {
      process.exit(0);
    }
    const d = decide(command);
    if (d) process.stdout.write(JSON.stringify({ hookSpecificOutput: { hookEventName: 'PreToolUse', ...d } }));
    process.exit(0);
  });
}

module.exports = { decide };
