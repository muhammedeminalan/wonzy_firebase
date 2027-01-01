// Claude Code PostToolUse hook: formats the Dart file that was just written.
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';

const input = JSON.parse(readFileSync(0, 'utf8') || '{}');
const file = input.tool_input?.file_path ?? '';
if (file.endsWith('.dart') && !/\.g\.dart$|\/\.refs\//.test(file)) {
  const result = spawnSync('dart', ['format', file], { encoding: 'utf8' });
  if (result.status) {
    process.stderr.write(result.stderr || result.stdout);
    process.exit(2);
  }
}
