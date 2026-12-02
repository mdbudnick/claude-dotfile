#!/usr/bin/env node
// SessionStart hook — tell the session where its log file lives and how to append to it.
// stdout from this hook is appended to the model's context.

import { readFileSync, realpathSync } from 'node:fs';
import { homedir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

// realpath: this file is reached through the ~/.claude/hooks symlink.
const repoRoot = path.resolve(path.dirname(realpathSync(fileURLToPath(import.meta.url))), '..');
const appendScript = path.join(repoRoot, 'skills', 'session-log', 'append-session-log.mjs');

const shellQuote = (value) => `'${value.replaceAll("'", "'\\''")}'`;

let input;
try {
  input = JSON.parse(readFileSync(0, 'utf8'));
} catch {
  process.exit(0);
}

const { session_id: sessionId, cwd } = input ?? {};
if (typeof sessionId !== 'string' || !/^[\w-]+$/.test(sessionId)) process.exit(0);
if (typeof cwd !== 'string' || !path.isAbsolute(cwd)) process.exit(0);

const fromHome = path.relative(homedir(), cwd);
const insideHome =
  fromHome !== '..' && !fromHome.startsWith(`..${path.sep}`) && !path.isAbsolute(fromHome);
const mirroredDir = insideHome ? fromHome : path.join('_outside-home', cwd);
const logPath = path.join(repoRoot, 'sessions', mirroredDir, `${sessionId}.md`);

process.stdout.write(`<session_log>
Session log: ${logPath}
After each finished chunk of work, you MUST append ONE brief line:
node ${shellQuote(appendScript)} ${shellQuote(logPath)} 'what was done'
Main session only. Subagents never write to it. Rules: session-log skill.
</session_log>`);
