// Rebuilds test/corpus from the pinned exsurge golden cases and fixtures.
//
// Most cases are plain GABC rendered with exsurge's default settings: no
// strategy, width, pagination, drop cap, edits, zoom or other rendering
// option.  Headers inside the GABC source (before %%) are fine.
//
// The cases that need only the options the port has (see below) are kept too:
// the NABC cases (with their NABC font, alignment and visibility) and the
// "*-optimal" cases (line breaking chosen for the whole score, plus the width,
// drop cap, staff height and context settings they use).  Cases that need an
// option the port doesn't have are still skipped, with the reason.
//
// It writes test/corpus/<name>.gabc, and two option indexes:
//   test/corpus/options.lua  -- for test/svg_spec.lua
//   test/corpus/options.tsv  -- for tools/ref/refresh.sh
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
// the case table can be read without loading the test harness.  The NABC fonts
// become name-only sentinels: setupContext() only stores them.
const source = fs
    .readFileSync(casesFile, "utf8")
    .replace(/^import type .*$/gm, "")
    .replace(
        /^import \{ nabcFonts \} from "\.\/nabcFonts";$/m,
        'const nabcFonts = { gregall: { name: "gregall" }, gresgmodern: { name: "gresgmodern" }, grelaon: { name: "grelaon" } };'
    );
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

// the options the port implements (see exsurge/init.moon and tools/ref/svg.mjs)
const supportedOptions = new Set([
    "width", "useDropCap", "relayoutWidths", "outputs",
    "nabcFont", "nabcAlignment", "nabcVisibility", "lineBreaking",
    "dropCapLines", "translationCentering", "eolCustos",
    "minSyllablesLastLine", "minNotesLastLine", "staffHeight", "hyphenThird"
]);

// The context fields and methods that a setupContext() may use.
const contextFields = new Set([
    "nabcFonts", "nabcAlignment", "nabcVisibility", "lineBreaking",
    "dropCapLines", "translationCentering", "eolCustos",
    "minSyllablesLastLine", "minNotesLastLine", "staffHeight",
    "hyphenUpdated", "hyphenWidth", "minLyricWordSpacing",
    "setStaffHeight", "updateHyphenWidth"
]);

/**
 * Runs a case's setupContext() against a recording context and turns what it
 * set into the options that svg.mjs and render_svg() take.  Returns null if it
 * uses something the port doesn't implement.
 */
function optionsFromCase(testCase) {
    const options = {};
    if (testCase.width !== undefined) options.width = testCase.width;
    if (testCase.useDropCap) options.useDropCap = true;
    if (testCase.relayoutWidths) options.relayoutWidths = testCase.relayoutWidths;

    // options that change what is rendered in ways the port doesn't implement
    for (const key of ["strategy", "setupScore", "afterLayout", "edits", "async", "paginate", "zoom"]) {
        if (testCase[key] !== undefined && testCase[key] !== false) return null;
    }

    if (testCase.setupContext) {
        const ctxt = {
            // recorded as a call, not as a value
            setStaffHeight(height, multiplier) {
                this.staffHeight = [height, multiplier];
            },
            updateHyphenWidth() {
                this.hyphenUpdated = true;
                // the real value doesn't matter: it only feeds the ratio
                this.hyphenWidth = 1;
            }
        };
        try {
            testCase.setupContext(ctxt, {});
        } catch (error) {
            return null;
        }
        for (const key of Object.keys(ctxt)) {
            if (!contextFields.has(key)) return null;
        }
        if (ctxt.nabcFonts) {
            if (!Array.isArray(ctxt.nabcFonts) || ctxt.nabcFonts.length !== 1) return null;
            const font = ctxt.nabcFonts[0];
            if (!font || typeof font.name !== "string") return null;
            options.nabcFont = font.name;
        }
        for (const key of [
            "nabcAlignment", "nabcVisibility", "lineBreaking", "dropCapLines",
            "translationCentering", "eolCustos", "minSyllablesLastLine", "minNotesLastLine", "staffHeight"
        ]) {
            if (ctxt[key] !== undefined) options[key] = ctxt[key];
        }
        if (ctxt.hyphenUpdated) {
            // updateHyphenWidth() then minLyricWordSpacing = hyphenWidth / 3
            options.hyphenThird = true;
        } else if (ctxt.minLyricWordSpacing !== undefined) {
            return null;
        }
    }

    for (const key of Object.keys(options)) {
        if (!supportedOptions.has(key)) return null;
    }
    return options;
}

const files = new Map();
const options = new Map();
for (const testCase of [...featureCases, ...settingCases]) {
    const allOptions = Object.keys(testCase).filter((key) => key !== "name" && key !== "gabc");
    const isNabc = /nabc/i.test(testCase.name) || /nabc/i.test(testCase.gabc);
    const isOptimal = testCase.name.endsWith("-optimal");
    if (!isNabc && !isOptimal) {
        // the cases that were already in the corpus: plain GABC, default rendering
        if (allOptions.length) {
            skip(allOptions.filter((key) => optionKeys.has(key)).sort().join("+") || allOptions.sort().join("+"));
            continue;
        }
        const name = slug(testCase.name);
        if (!name || files.has(name)) throw new Error(`duplicate or empty corpus name: ${testCase.name}`);
        files.set(name, testCase.gabc.endsWith("\n") ? testCase.gabc : testCase.gabc + "\n");
        continue;
    }

    const caseOptions = optionsFromCase(testCase);
    if (!caseOptions) {
        skip(isNabc ? "nabc-options" : "optimal-options");
        continue;
    }
    const name = slug(testCase.name);
    if (!name || files.has(name)) throw new Error(`duplicate or empty corpus name: ${testCase.name}`);
    files.set(name, testCase.gabc.endsWith("\n") ? testCase.gabc : testCase.gabc + "\n");
    options.set(name, caseOptions);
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

// options indexes: every kept case has a row, with the corpus's default width
// of 400 and no other option when it needs none
const defaultWidth = (name) => (options.get(name)?.width ?? 400);
const luaQuote = (value) => {
    if (typeof value === "number") return String(value);
    if (typeof value === "boolean") return value ? "true" : "false";
    if (Array.isArray(value)) return `{ ${value.map(luaQuote).join(", ")} }`;
    return JSON.stringify(value);
};
const luaKey = (key) => (/^[A-Za-z_][A-Za-z0-9_]*$/.test(key) ? key : `[${JSON.stringify(key)}]`);
const luaLines = ["-- generated by tools/ref/extract-corpus.mjs: the options of each corpus case", "return {"];
const tsvLines = ["# name\twidth\toptions"];
for (const name of [...files.keys()].sort((a, b) => a.localeCompare(b))) {
    const caseOptions = options.get(name) || {};
    luaLines.push(`  [${JSON.stringify(name)}] = {`);
    luaLines.push(`    width = ${defaultWidth(name)},`);
    for (const key of Object.keys(caseOptions).sort()) {
        if (key === "width") continue;
        luaLines.push(`    ${luaKey(key)} = ${luaQuote(caseOptions[key])},`);
    }
    luaLines.push("  },");
    tsvLines.push(`${name}\t${defaultWidth(name)}\t${JSON.stringify(caseOptions)}`);
}
luaLines.push("}", "");
fs.writeFileSync(path.join(corpus, "options.lua"), luaLines.join("\n"));
fs.writeFileSync(path.join(corpus, "options.tsv"), tsvLines.join("\n") + "\n");

console.log(`kept ${files.size} cases in ${corpus} (${options.size} with options)`);
for (const [reason, count] of [...skipped].sort(([a], [b]) => a.localeCompare(b))) {
    console.log(`skipped ${count}: ${reason}`);
}
