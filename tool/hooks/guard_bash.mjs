// Claude Code PreToolUse hook: blocks commands that bypass the git flow or publish.
// Exit code 2 blocks the command and returns the message to Claude.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';

const input = JSON.parse(readFileSync(0, 'utf8') || '{}');
const raw = input.tool_input?.command ?? '';
// Quoted text (commit messages, PR bodies) must not trigger the patterns.
const command = raw.replace(/"(?:\\.|[^"\\])*"|'[^']*'/g, '""');

const block = (reason) => {
  process.stderr.write(`Blocked: ${reason}\n`);
  process.exit(2);
};

const git = (...args) => {
  try {
    return execFileSync('git', args, {
      cwd: input.cwd ?? process.cwd(),
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
    }).trim();
  } catch {
    return null;
  }
};

for (const part of command.split(/&&|\|\||[;|\n]/).map((text) => text.trim())) {
  if (/\bpub\s+publish\b/.test(part) && !/--dry-run\b|\s-n\b/.test(part)) {
    block('publishing is done by the owner or by a tag. Use --dry-run. See the wf-release skill.');
  }
  if (!/\bgit\b/.test(part)) continue;

  if (/\s--no-verify\b/.test(part) || /\bcommit\b.*\s-[a-z]*n[a-z]*\b/.test(part)) {
    block('hooks must not be skipped.');
  }
  if (/\bpush\b/.test(part) && /\s(--force(-with-lease)?|-f)\b/.test(part)) {
    block('force push rewrites public history.');
  }
  if (/\breset\b.*--hard\b/.test(part)) {
    block('reset --hard discards work. Ask the owner.');
  }
  const remoteMainExists = () => git('rev-parse', '--verify', '--quiet', 'refs/remotes/origin/main') !== null;
  if (/\bpush\b/.test(part) && !/\s--tags?\b/.test(part)) {
    const namesMain = /\s(\S+:)?main$|\s(\S+:)?main\s/.test(part);
    const bare = /\bpush(\s+(-u|--set-upstream))?(\s+origin)?(\s+HEAD)?$/.test(part);
    const onMain = git('symbolic-ref', '--short', 'HEAD') === 'main';
    if ((namesMain || (bare && onMain)) && remoteMainExists()) {
      block('main changes only through a pull request.');
    }
  }
}
