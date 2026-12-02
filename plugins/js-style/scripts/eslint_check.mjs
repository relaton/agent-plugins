#!/usr/bin/env node
import { existsSync, readFileSync, realpathSync } from "node:fs";
import { isAbsolute, join, relative, sep } from "node:path";
import { spawnSync } from "node:child_process";

const JS_FILE = /\.(js|jsx|ts|tsx|mjs|cjs|mts|cts)$/;

const input = JSON.parse(readFileSync(0, "utf8"));
const file = input.tool_input?.file_path ?? "";
if (!JS_FILE.test(file) || !existsSync(file)) process.exit(0);

const project = process.env.CLAUDE_PROJECT_DIR ?? process.cwd();

function isInsideProject(path) {
  try {
    const pathFromProject = relative(realpathSync(project), realpathSync(path));
    return pathFromProject !== ".." && !pathFromProject.startsWith(`..${sep}`) && !isAbsolute(pathFromProject);
  } catch {
    return false;
  }
}

if (!isInsideProject(file)) process.exit(0);

const eslint = join(project, "node_modules", ".bin", "eslint");
if (!existsSync(eslint)) process.exit(0);

const result = spawnSync(eslint, ["--format", "stylish", file], { cwd: project, encoding: "utf8" });
const output = `${result.stdout}${result.stderr}`;

if (result.status === 1) {
  process.stderr.write(output);
  process.exit(2);
}
if (result.status !== 0) {
  process.stderr.write(`eslint could not run:\n${output}`);
  process.exit(1);
}
