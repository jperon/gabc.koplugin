// Renders one GABC file to SVG with exsurge under Node, as the test oracle.
//
// THE FAKE FONT IS THE PORT'S CONTRACT. Exsurge measures text through a font
// object, which we replace with a deterministic stand-in so the SVG can be
// compared byte for byte with the MoonScript port without a browser or fonts:
//
//   unitsPerEm = 1000
//   layout(text).advanceWidth = 500 * text.length
//       (text.length is UTF-16 code units: an astral character counts as 2;
//        the Lua port must count the same way)
//   layout(text).bbox = { minX: 0, maxY: 700, height: 900 }
//   ctxt.setFont('Fake', 16, {}, { Regular: font })
//
// Usage: node tools/ref/svg.mjs <in.gabc> <width> <out.svg>
// Width is the line-breaking width in SVG units; 400 is used for the corpus.

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const [input, widthArg, output] = process.argv.slice(2);
if (!input || !widthArg || !output) {
    console.error("usage: svg.mjs <in.gabc> <width> <out.svg>");
    process.exit(2);
}
const width = Number(widthArg);
if (!Number.isFinite(width)) {
    console.error(`invalid width: ${widthArg}`);
    process.exit(2);
}

const esm = path.join(path.dirname(fileURLToPath(import.meta.url)), "..", "..", "tmp", "exsurge", "dist", "esm");
const importEsm = (name) => import(pathToFileURL(path.join(esm, name)).href);
const [Chant, Drawing, { Gabc }] = await Promise.all([
    importEsm("Exsurge.Chant.js"),
    importEsm("Exsurge.Drawing.js"),
    importEsm("Exsurge.Gabc.js")
]);

const font = {
    unitsPerEm: 1000,
    layout: (text) => ({
        advanceWidth: 500 * text.length,
        bbox: { minX: 0, maxY: 700, height: 900 }
    })
};
const ctxt = new Drawing.ChantContext();
ctxt.setFont("Fake", 16, {}, { Regular: font });
const source = fs.readFileSync(input, "utf8");
const score = new Chant.ChantScore(ctxt, Gabc.createMappingsFromSource(ctxt, source), false);
score.performLayout(ctxt);
score.layoutChantLines(ctxt, width);
const svg = score.createSvg(ctxt);

fs.mkdirSync(path.dirname(path.resolve(output)), { recursive: true });
fs.writeFileSync(output, String(svg));
