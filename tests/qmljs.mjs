// Loads a QML `.pragma library` JS file into node: strips pragmas/imports, returns its top-level functions.
import { readFileSync } from "node:fs";

export function loadQmlJs(path) {
  const src = readFileSync(new URL(path, import.meta.url), "utf8")
    .split("\n")
    .filter(l => !/^\s*\.(pragma|import)\b/.test(l))
    .join("\n");
  const names = [...src.matchAll(/^function\s+([A-Za-z_]\w*)/gm)].map(m => m[1]);
  return new Function(`${src}\nreturn { ${names.join(", ")} };`)();
}

let failed = 0;
export function eq(name, got, want) {
  const ok = JSON.stringify(got) === JSON.stringify(want);
  if (!ok) failed++;
  console.log(
    `${ok ? "ok  " : "FAIL"} ${name}${ok ? "" : `: got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`}`,
  );
}
export function done(file) {
  if (failed) {
    console.log(`${file}: ${failed} failed`);
    process.exit(1);
  }
  console.log(`${file}: all passed`);
}
