// Checks a commit message file, or a PR title with --title "<text>".
import { readFileSync } from 'node:fs';

const args = process.argv.slice(2);
const isTitle = args[0] === '--title';
const text = isTitle ? (args[1] ?? '') : readFileSync(args[0], 'utf8');
const message = text
  .split('\n')
  .filter((line) => !line.startsWith('#'))
  .join('\n')
  .trim();
const title = message.split('\n')[0];
const errors = [];

const types = 'feat|fix|docs|test|refactor|perf|build|ci|chore|style|revert';
const scopes = 'core|firestore|auth|storage|functions|config|messaging|analytics|database|generator|testing|example|deps|release|firebase';

if (!/^(Merge |Revert ")/.test(title)) {
  if (!new RegExp(`^(${types})(\\((${scopes})\\))?!?: \\S`).test(title)) {
    errors.push(`Use "<type>(<scope>): <text>". Types: ${types}. Scopes: ${scopes}.`);
  }
  if (title.length > 72) errors.push(`Title has ${title.length} characters, the limit is 72.`);
  if (/\.$/.test(title)) errors.push('No period at the end of the title.');
  if (/: [A-Z][a-z]/.test(title)) errors.push('Start the description in lower case.');
  if (/\b(wip|misc|various|update files)\b/i.test(title)) errors.push('Say what changed.');
}
// Names such as "Gümüşhane" are fine in files, not in messages: history stays English.
if (/[çğıöşüÇĞİÖŞÜ]/.test(message)) errors.push('Commit messages are written in English.');

if (errors.length) {
  console.error(`Invalid message: "${title}"\n- ${errors.join('\n- ')}`);
  process.exit(1);
}
