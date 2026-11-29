// Rebuilds test/corpus from the pinned exsurge golden cases and fixtures.
//
// Only cases that are plain GABC rendered with exsurge's default settings are
// kept: no setupContext/setupScore/afterLayout, no strategy, width, pagination,
// drop cap, edits, zoom or other rendering option, and no NABC. Headers inside
// the GABC source (before %%) are fine. GABC headers referring to NABC fonts
// are excluded, as NABC is out of the port's scope.
//
// Usage: node tools/ref/extract-corpus.mjs   (after tools/fetch-exsurge.sh)

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const ref = path.join(root, "tmp", "exsurge");
const casesFile = path.join(ref, "test", "golden", "cases.ts");
const fixtureDir = path.join(ref, "test", "fixtures");
const corpus = path.join(root, "test", "corpus");

if (!fs.existsSync(casesFile)) {
    console.error(`${casesFile} not found: run tools/fetch-exsurge.sh first`);
    process.exit(1);
}

// Node strips TypeScript types from .ts files; the two imports are replaced so
// the case table can be read without loading the test harness or NABC fonts.
const source = fs
    .readFileSync(casesFile, "utf8")
    .replace(/^import type .*$/gm, "")
    .replace(/^import \{ nabcFonts \} from "\.\/nabcFonts";$/m, "const nabcFonts = { gregall: {}, gresgmodern: {}, grelaon: {} };");
const loaded = path.join(root, "tmp", "cases-for-corpus.ts");
fs.writeFileSync(loaded, source);
const { featureCases, settingCases } = await import(pathToFileURL(loaded).href + `?v=${Date.now()}`);

const optionKeys = new Set([
    "outputs", "width", "strategy", "useDropCap", "setupContext", "setupScore", "afterLayout",
    "edits", "async", "paginate", "relayoutWidths", "zoom"
]);
const skipped = new Map();
const skip = (reason) => skipped.set(reason, (skipped.get(reason) || 0) + 1);
const slug = (name) => name.toLowerCase().replace(/[^a-z0-9-]+/g, "-").replace(/^-+|-+$/g, "");

const files = new Map();
for (const testCase of [...featureCases, ...settingCases]) {
    const options = Object.keys(testCase).filter((key) => key !== "name" && key !== "gabc");
    if (options.length) {
        skip(options.filter((key) => optionKeys.has(key)).sort().join("+"));
        continue;
    }
    if (/nabc/i.test(testCase.name) || /nabc/i.test(testCase.gabc)) {
        skip("nabc");
        continue;
    }
    const name = slug(testCase.name);
    if (!name || files.has(name)) throw new Error(`duplicate or empty corpus name: ${testCase.name}`);
    files.set(name, testCase.gabc.endsWith("\n") ? testCase.gabc : testCase.gabc + "\n");
}

if (fs.existsSync(fixtureDir)) {
    for (const name of fs.readdirSync(fixtureDir).filter((name) => name.endsWith(".gabc")).sort()) {
        const target = `fixture-${slug(path.basename(name, ".gabc"))}`;
        files.set(target, fs.readFileSync(path.join(fixtureDir, name), "utf8"));
    }
}

fs.mkdirSync(corpus, { recursive: true });
for (const old of fs.readdirSync(corpus).filter((name) => name.endsWith(".gabc"))) {
    if (!files.has(path.basename(old, ".gabc"))) fs.unlinkSync(path.join(corpus, old));
}
for (const [name, gabc] of [...files].sort(([a], [b]) => a.localeCompare(b))) {
    fs.writeFileSync(path.join(corpus, `${name}.gabc`), gabc);
}

console.log(`kept ${files.size} cases in ${corpus}`);
for (const [reason, count] of [...skipped].sort(([a], [b]) => a.localeCompare(b))) {
    console.log(`skipped ${count}: ${reason}`);
}
