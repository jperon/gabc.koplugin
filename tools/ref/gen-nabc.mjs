// Generates exsurge/nabc/<font>.lua from the NABC fonts that exsurge ships
// (dist/esm/nabc/*.js, converted from Gregorio's fonts).
//
// The glyph data is under the SIL Open Font License 1.1, not exsurge's MIT
// license: each generated file starts with the OFL notice and the copyright of
// the font it came from.  See LICENSE-OFL.txt and README.md.
//
// Usage: NODE_NO_WARNINGS=1 node tools/ref/gen-nabc.mjs

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const esm = path.join(root, "tmp", "exsurge", "dist", "esm", "nabc");
const target = path.join(root, "exsurge", "nabc");

const fonts = [
    {
        name: "gregall",
        copyright: "Copyright (C) 2014-2026 Jakub Jelinek <jakub@redhat.com>"
    },
    {
        name: "gresgmodern",
        copyright:
            "(c) 2011 Association Saint-Benoit, Notre-Dame de Bellaigue, FR 63330 VIRLET\n" +
            "  (c) 2014-2026 Jakub Jelinek <jakub@redhat.com>"
    },
    {
        name: "grelaon",
        copyright: "Copyright (C) 2016-2026 Jakub Jelinek <jakub@redhat.com>"
    }
];

/** Lua long-bracket quoted string, choosing a level that the data doesn't contain. */
function quote(value) {
    let level = 0;
    while (value.includes("]" + "=".repeat(level) + "]")) level++;
    const open = "[" + "=".repeat(level) + "[";
    const close = "]" + "=".repeat(level) + "]";
    return open + "\n" + value + close;
}

/** A short single-quoted Lua string for a glyph name (names are printable ASCII). */
function shortQuote(value) {
    let out = "'";
    for (const ch of value) {
        if (ch === "\\") out += "\\\\";
        else if (ch === "'") out += "\\'";
        else if (ch === "\n") out += "\\n";
        else if (ch === "\r") out += "\\r";
        else if (ch === "\t") out += "\\t";
        else if (ch.codePointAt(0) < 32 || ch.codePointAt(0) === 127) {
            out += "\\" + String(ch.codePointAt(0)).padStart(3, "0");
        } else out += ch;
    }
    return out + "'";
}

fs.mkdirSync(target, { recursive: true });
for (const { name, copyright } of fonts) {
    const module = await import(pathToFileURL(path.join(esm, `${name}.js`)).href + `?v=${Date.now()}`);
    const font = module[name];
    if (!font || font.name !== name) throw new Error(`cannot load ${name} from ${esm}`);

    const lines = [
        `-- généré par tools/ref/gen-nabc.mjs depuis exsurge 40a2f01`,
        `-- Données de glyphes NABC sous SIL Open Font License 1.1 : voir LICENSE-OFL.txt.`,
        `-- ${copyright.replace(/\n/g, "\n--   ")}`,
        "return {",
        `  name = ${shortQuote(name)},`,
        `  unitsPerEm = ${font.unitsPerEm},`,
        "  glyphs = {"
    ];
    for (const glyphName of Object.keys(font.glyphs).sort()) {
        const glyph = font.glyphs[glyphName];
        const [width, height, depth, data] = glyph;
        for (const value of [width, height, depth]) {
            if (!Number.isFinite(value)) throw new Error(`non-finite ${name} glyph number: ${glyphName}`);
        }
        lines.push(
            `    [${shortQuote(glyphName)}] = { ${width}, ${height}, ${depth}, ${quote(data)} },`
        );
    }
    lines.push("  },", "}", "");

    const file = path.join(target, `${name}.lua`);
    fs.writeFileSync(file, lines.join("\n"));
    console.log(`wrote ${Object.keys(font.glyphs).length} glyphs to ${file}`);
}
