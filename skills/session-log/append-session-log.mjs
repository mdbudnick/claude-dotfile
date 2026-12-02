#!/usr/bin/env node
// Usage: append-session-log.mjs <log-path> <text>

import { appendFileSync, mkdirSync, realpathSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

// realpath: this file is reached through the ~/.claude/skills symlink.
const sessionsRoot = path.resolve(
  path.dirname(realpathSync(fileURLToPath(import.meta.url))),
  '..',
  '..',
  'sessions',
);

const fail = (message) => {
  process.stderr.write(`${message}\n`);
  process.exit(1);
};

const [logPathArg, ...textParts] = process.argv.slice(2);
if (!logPathArg) fail('Usage: append-session-log.mjs <log-path> <text>');

const logPath = path.resolve(logPathArg);
const fromRoot = path.relative(sessionsRoot, logPath);
const insideRoot =
  fromRoot !== '' &&
  fromRoot !== '..' &&
  !fromRoot.startsWith(`..${path.sep}`) &&
  !path.isAbsolute(fromRoot);
if (!insideRoot || !logPath.endsWith('.md')) {
  fail(`Refusing to write outside ${sessionsRoot}: ${logPath}`);
}

const text = textParts.join(' ').replace(/\s+/g, ' ').trim();
if (!text) fail('Nothing to append: text is empty');

// sv-SE formats local time as "YYYY-MM-DD HH:mm:ss".
const stamp = new Date().toLocaleString('sv-SE').slice(0, 16);

mkdirSync(path.dirname(logPath), { recursive: true });
appendFileSync(logPath, `- ${stamp} ${text}\n`);
