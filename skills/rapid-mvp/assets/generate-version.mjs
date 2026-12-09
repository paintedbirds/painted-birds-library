// Copyright 2026 Painted Birds
// SPDX-License-Identifier: Apache-2.0
import { execSync } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";

const iso = new Date().toISOString();

const readGit = (command) => {
  try {
    return execSync(command, { stdio: ["ignore", "pipe", "ignore"] })
      .toString()
      .trim();
  } catch {
    return "";
  }
};

const commit = readGit("git rev-parse --short HEAD");
const branch = readGit("git rev-parse --abbrev-ref HEAD");
const buildId = process.env.COMMIT_REF || process.env.DEPLOY_ID || commit || iso;

const payload = {
  buildId,
  branch,
  commit,
  builtAt: iso
};

mkdirSync("public", { recursive: true });
mkdirSync("src/lib", { recursive: true });

writeFileSync("public/version.json", `${JSON.stringify(payload, null, 2)}\n`);
writeFileSync(
  "src/lib/build-info.ts",
  `export const BUILD_ID = ${JSON.stringify(buildId)};\n` +
    `export const BUILD_COMMIT = ${JSON.stringify(commit)};\n` +
    `export const BUILD_BRANCH = ${JSON.stringify(branch)};\n` +
    `export const BUILD_DATE = ${JSON.stringify(iso)};\n`
);

console.log(`Generated build version ${buildId}`);

