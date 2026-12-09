// The secrets guard: a PreToolUse hook, registered in .claude/settings.json.
// It blocks every tool call that reads, searches, edits or shows .env.local, the owner's
// secrets file, including terminal commands in Bash and PowerShell.
// Allowed: .env.example, and git check-ignore / git status, which only check that the file is ignored.
// A block exits with code 2 and writes the reason to stderr.
// Docs: https://code.claude.com/docs/en/hooks-guide

import { readFileSync } from "node:fs";

const { tool_name: tool, tool_input: input = {} } = JSON.parse(readFileSync(0, "utf8"));
const command = String(input.command ?? "");

// A git check-ignore or git status on its own only checks that the file is ignored.
if (/^\s*git\s+(check-ignore|status)\b[^;&|`$<>()\n]*$/.test(command)) process.exit(0);

// Only the fields that name a file or hold a command, never the text Claude writes into a file.
const target = [input.file_path, input.notebook_path, input.path, input.glob, command]
  .concat(tool === "Glob" ? input.pattern : [])
  .join("\n")
  .replace(/[\\'"`]/g, "") // ".env"".local" and .env\.local are the same file
  .toLowerCase();

// The name itself, or a wildcard that reaches it: .env.local, .env*, .env.*, .env?local
if (/\.env(\.local|\.?[*?[{])/.test(target)) {
  process.stderr.write(
    `שומר הסודות חסם את ${tool}: הפעולה נוגעת ב-.env.local, קובץ הסודות של המשתמש. אסור לקרוא, לחפש או לשנות אותו.\n`,
  );
  process.exit(2);
}
