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
// Usage: node tools/ref/svg.mjs <in.gabc> <width> <out.svg> [options]
//
// Width is the line-breaking width in SVG units; 400 is used for the corpus.
// options is a JSON object (or @path to a JSON file) with the same settings as
// golden's RenderOptions, for the cases that need them:
//
//   useDropCap, relayoutWidths,
//   nabcFont ("gregall", "gresgmodern" or "grelaon"),
//   lineBreaking ("optimal"),
//   nabcAlignment, nabcVisibility,
//   dropCapLines, translationCentering, eolCustos,
//   minSyllablesLastLine, minNotesLastLine,
//   staffHeight: [height, glyphMultiplier],
//   hyphenThird: true  (updateHyphenWidth(), then minLyricWordSpacing = it / 3)

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const [input, widthArg, output, optionsArg] = process.argv.slice(2);
if (!input || !widthArg || !output) {
    console.error("usage: svg.mjs <in.gabc> <width> <out.svg> [options]");
    process.exit(2);
}
const width = Number(widthArg);
if (!Number.isFinite(width)) {
    console.error(`invalid width: ${widthArg}`);
    process.exit(2);
}

let options = {};
if (optionsArg) {
    const text = optionsArg.startsWith("@")
        ? fs.readFileSync(optionsArg.slice(1), "utf8")
        : optionsArg;
    try {
        options = JSON.parse(text);
    } catch (error) {
        console.error(`invalid options: ${error.message}`);
        process.exit(2);
    }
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

if (options.nabcFont) {
    const nabcEsm = path.join(esm, "nabc", `${options.nabcFont}.js`);
    const { [options.nabcFont]: nabcFont } = await import(pathToFileURL(nabcEsm).href);
    ctxt.nabcFonts = [nabcFont];
}
if (options.nabcAlignment !== undefined) ctxt.nabcAlignment = options.nabcAlignment;
if (options.nabcVisibility !== undefined) ctxt.nabcVisibility = options.nabcVisibility;
if (options.lineBreaking !== undefined) ctxt.lineBreaking = options.lineBreaking;
if (options.dropCapLines !== undefined) ctxt.dropCapLines = options.dropCapLines;
if (options.translationCentering !== undefined) ctxt.translationCentering = options.translationCentering;
if (options.eolCustos !== undefined) ctxt.eolCustos = options.eolCustos;
if (options.minSyllablesLastLine !== undefined) ctxt.minSyllablesLastLine = options.minSyllablesLastLine;
if (options.minNotesLastLine !== undefined) ctxt.minNotesLastLine = options.minNotesLastLine;
if (options.staffHeight) ctxt.setStaffHeight(options.staffHeight[0], options.staffHeight[1]);
if (options.hyphenThird) {
    ctxt.updateHyphenWidth();
    ctxt.minLyricWordSpacing = ctxt.hyphenWidth / 3;
}

const source = fs.readFileSync(input, "utf8");
const score = new Chant.ChantScore(ctxt, Gabc.createMappingsFromSource(ctxt, source), !!options.useDropCap);
score.performLayout(ctxt);
score.layoutChantLines(ctxt, width);
for (const relayoutWidth of options.relayoutWidths || []) {
    score.performLayout(ctxt);
    score.layoutChantLines(ctxt, relayoutWidth);
}
const svg = score.createSvg(ctxt);

fs.mkdirSync(path.dirname(path.resolve(output)), { recursive: true });
fs.writeFileSync(output, String(svg));
