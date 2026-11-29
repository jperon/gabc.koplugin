// Generates exsurge/glyphs.lua, a pure Lua data table of exsurge's Glyphs.
//
// Every field of the Glyph type (paths, bounds, origin, align) is exported.
// svgSrc is the SVG fragment exsurge's Drawing.svgFragmentForGlyph() makes
// from the paths, kept in the table so a Lua port can emit glyph definitions
// without reimplementing QuickSvg first. Functions such as porrectusSwash()
// are deliberately NOT exported: they will be ported by hand.
//
// Usage: NODE_NO_WARNINGS=1 node tools/ref/gen-glyphs.mjs

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const esm = path.join(root, "tmp", "exsurge", "dist", "esm");
const load = async (name) => import(pathToFileURL(path.join(esm, name)).href);
const [{ Glyphs }, Drawing] = await Promise.all([
    load("Exsurge.Glyphs.js"),
    load("Exsurge.Drawing.js")
]);

/** Lua's %q-style quoted string, for printable ASCII and byte escapes. */
function quote(value) {
    let out = '"';
    for (const ch of value) {
        if (ch === "\\") out += "\\\\";
        else if (ch === '"') out += '\\"';
        else if (ch === "\n") out += "\\n";
        else if (ch === "\r") out += "\\r";
        else if (ch === "\t") out += "\\t";
        else if (ch.codePointAt(0) < 32 || ch.codePointAt(0) === 127) {
            out += "\\" + String(ch.codePointAt(0)).padStart(3, "0");
        } else out += ch;
    }
    return out + '"';
}
const number = (value) => {
    if (!Number.isFinite(value)) throw new Error(`non-finite glyph number: ${value}`);
    return String(value);
};

const lines = [
    "-- généré par tools/ref/gen-glyphs.mjs depuis exsurge 40a2f01 — MIT, voir LICENSE",
    "-- Données seules : les fonctions (porrectusSwash…) sont à porter à la main.",
    "return {"
];
for (const name of Object.keys(Glyphs).sort()) {
    const glyph = Glyphs[name];
    lines.push(`  [${quote(name)}] = {`);
    lines.push(`    svgSrc = ${quote(Drawing.QuickSvg.svgFragmentForGlyph(glyph))},`);
    lines.push("    paths = {");
    for (const glyphPath of glyph.paths) {
        lines.push(`      { type = ${quote(glyphPath.type)}, data = ${quote(glyphPath.data)} },`);
    }
    lines.push("    },");
    lines.push(
        `    bounds = { x = ${number(glyph.bounds.x)}, y = ${number(glyph.bounds.y)}, ` +
            `width = ${number(glyph.bounds.width)}, height = ${number(glyph.bounds.height)} },`
    );
    lines.push(`    origin = { x = ${number(glyph.origin.x)}, y = ${number(glyph.origin.y)} },`);
    if (glyph.align !== undefined) lines.push(`    align = ${quote(glyph.align)},`);
    lines.push("  },");
}
lines.push("}");

const target = path.join(root, "exsurge", "glyphs.lua");
fs.mkdirSync(path.dirname(target), { recursive: true });
fs.writeFileSync(target, lines.join("\n") + "\n");
console.log(`wrote ${Object.keys(Glyphs).length} glyphs to ${target}`);
