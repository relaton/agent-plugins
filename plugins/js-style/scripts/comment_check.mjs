#!/usr/bin/env node
import { readFileSync, realpathSync, statSync } from "node:fs";
import { basename, dirname, isAbsolute, relative, sep } from "node:path";
import { spawnSync } from "node:child_process";

const JS_FILE = /\.(js|jsx|ts|tsx|mjs|cjs|mts|cts)$/;
const QUOTES = new Set(["'", '"', "`"]);
const ALLOWED_DIRECTIVES = [
  /^\/\/\s*eslint-disable-next-line\s+\S.*\s--\s+\S/,
  /^\/\/\s*@ts-expect-error\s+\S/,
  /^\/\/\s*prettier-ignore\s*$/,
  /^\/\/\/\s*<reference\s.*\/>\s*$/,
];
const EXPORTED_DECLARATION = /^\s*(export\b|module\.exports\b|exports\.)/;
const LICENSE_TERMS = /license|copyright|spdx/i;
const FIX_INSTRUCTIONS = [
  "Rule: Do not add comments. Express intent through names and small functions.",
  "Delete the comment. The allowed exceptions are:",
  "- JSDoc on an exported API.",
  "- `// eslint-disable-next-line <rule> -- <reason>`.",
  "- `// @ts-expect-error <reason>`.",
  "- `// prettier-ignore` and `/// <reference ... />`.",
  "- A license header before the first code line.",
].join("\n");

const input = JSON.parse(readFileSync(0, "utf8"));
const toolInput = input.tool_input ?? {};
const file = toolInput.file_path ?? "";

function isRegularFile(path) {
  try {
    return statSync(path).isFile();
  } catch {
    return false;
  }
}

if (!JS_FILE.test(file) || !isRegularFile(file)) process.exit(0);

const project = process.env.CLAUDE_PROJECT_DIR ?? process.cwd();

function pathFromProject(path) {
  try {
    const projectRelativePath = relative(realpathSync(project), realpathSync(path));
    const isOutside =
      projectRelativePath === ".." || projectRelativePath.startsWith(`..${sep}`) || isAbsolute(projectRelativePath);
    return isOutside ? null : projectRelativePath;
  } catch {
    return null;
  }
}

function committedContent(path) {
  const gitShow = spawnSync("git", ["show", `HEAD:./${basename(path)}`], { cwd: dirname(path), encoding: "utf8" });
  return gitShow.status === 0 ? gitShow.stdout : "";
}

function textChanges() {
  if (input.tool_name === "Write") return [{ before: committedContent(file), after: toolInput.content ?? "" }];
  const edits = Array.isArray(toolInput.edits) ? toolInput.edits : [toolInput];
  return edits
    .filter((edit) => edit !== null && typeof edit === "object")
    .map((edit) => ({ before: edit.old_string ?? "", after: edit.new_string ?? "" }));
}

function closingBraceEnd(source, start) {
  let depth = 1;
  let position = start;
  while (position < source.length && depth > 0) {
    const character = source[position];
    if (QUOTES.has(character)) {
      position = stringEnd(source, position);
      continue;
    }
    if (character === "{") depth += 1;
    if (character === "}") depth -= 1;
    position += 1;
  }
  return position;
}

function stringEnd(source, start) {
  const quote = source[start];
  let position = start + 1;
  while (position < source.length && source[position] !== quote) {
    if (source[position] === "\n" && quote !== "`") return position;
    if (quote === "`" && source.startsWith("${", position)) {
      position = closingBraceEnd(source, position + 2);
      continue;
    }
    position += source[position] === "\\" ? 2 : 1;
  }
  return position + 1;
}

function commentEnd(source, start) {
  if (source[start + 1] === "/") {
    const lineEnd = source.indexOf("\n", start);
    return lineEnd < 0 ? source.length : lineEnd;
  }
  const blockEnd = source.indexOf("*/", start + 2);
  return blockEnd < 0 ? source.length : blockEnd + 2;
}

function isCommentStart(source, position) {
  return source[position] === "/" && (source[position + 1] === "/" || source[position + 1] === "*");
}

function shebangEnd(source) {
  if (!source.startsWith("#!")) return 0;
  const lineEnd = source.indexOf("\n");
  return lineEnd < 0 ? source.length : lineEnd + 1;
}

function sourceComments(source) {
  const comments = [];
  let firstCodeOffset = -1;
  let position = shebangEnd(source);
  while (position < source.length) {
    if (isCommentStart(source, position)) {
      const end = commentEnd(source, position);
      comments.push({ start: position, end, text: source.slice(position, end) });
      position = end;
      continue;
    }
    if (firstCodeOffset < 0 && !/\s/.test(source[position])) firstCodeOffset = position;
    position = QUOTES.has(source[position]) ? stringEnd(source, position) : position + 1;
  }
  return { comments, firstCodeOffset };
}

function isAllowed(comment, source, firstCodeOffset) {
  if (ALLOWED_DIRECTIVES.some((directive) => directive.test(comment.text))) return true;
  if (comment.text.startsWith("/**") && EXPORTED_DECLARATION.test(source.slice(comment.end))) return true;
  const isBeforeCode = firstCodeOffset < 0 || comment.start < firstCodeOffset;
  return isBeforeCode && LICENSE_TERMS.test(comment.text);
}

function commentLines(comment) {
  return comment.text
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter((line) => /\w/.test(line));
}

function isAdded(comment, changes) {
  return commentLines(comment).some((line) =>
    changes.some(({ before, after }) => after.includes(line) && !before.includes(line)),
  );
}

function lineNumber(source, offset) {
  return source.slice(0, offset).split("\n").length;
}

const reportedPath = pathFromProject(file);
if (reportedPath === null) process.exit(0);

const source = readFileSync(file, "utf8");
const changes = textChanges();
const { comments, firstCodeOffset } = sourceComments(source);
const addedComments = comments.filter(
  (comment) => isAdded(comment, changes) && !isAllowed(comment, source, firstCodeOffset),
);
if (addedComments.length === 0) process.exit(0);

const findings = addedComments.map(
  (comment) => `${reportedPath}:${lineNumber(source, comment.start)}: ${comment.text.split(/\r?\n/)[0].trimEnd()}`,
);
process.stderr.write(`The edit adds comments that the rules do not allow:\n${findings.join("\n")}\n${FIX_INSTRUCTIONS}\n`);
process.exit(2);
