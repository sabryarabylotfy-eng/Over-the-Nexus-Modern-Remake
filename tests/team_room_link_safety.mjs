// Link-safety check for docs/team-room.html.
//
// The room is a public GitHub issue, so any GitHub account can post a comment
// into it, and that comment is rendered on the owner's phone. This proves the
// page never turns a comment's markdown into an executable link, and never
// inserts raw HTML as HTML.
//
// Plain Node, no dependencies, not part of the Godot CI:
//     node tests/team_room_link_safety.mjs
//
// Exit code 0 means every case passed.

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const pagePath = path.join(here, "..", "docs", "team-room.html");
const html = fs.readFileSync(pagePath, "utf8");

// Pull the page's own escaping/rendering functions out of the file so the test
// exercises the shipped code, not a copy of it.
const start = html.indexOf("  function esc(s){");
const end = html.indexOf("  function el(");
if (start === -1 || end === -1 || end <= start) {
  console.error("FAIL: could not find the renderer functions in docs/team-room.html");
  process.exit(1);
}
const source = html.slice(start, end);
const api = new Function(source + "\nreturn { esc: esc, md: md, inline: inline };")();

let failures = 0;
function check(name, ok, detail) {
  if (ok) {
    console.log(`PASS  ${name}`);
  } else {
    failures++;
    console.log(`FAIL  ${name}`);
    if (detail) console.log(`      ${detail}`);
  }
}

// A hostile link must never come out as an anchor.
const hostile = [
  ["plain javascript:", "[x](javascript:alert(1))"],
  ["mixed case", "[x](JaVaScRiPt:alert(1))"],
  ["leading space", "[x]( javascript:alert(1))"],
  ["embedded tab", "[x](java\tscript:alert(1))"],
  ["embedded newline", "[x](java\nscript:alert(1))"],
  ["data: html", "[x](data:text/html,<script>alert(1)</script>)"],
  ["vbscript:", "[x](vbscript:msgbox(1))"],
  ["file:", "[x](file:///etc/passwd)"],
  ["entity colon", "[x](javascript&#58;alert(1))"],
  ["entity letter", "[x](&#106;avascript:alert(1))"],
  ["hex entity letter", "[x](&#x6a;avascript:alert(1))"],
  ["named entity colon", "[x](javascript&colon;alert(1))"],
  ["double encoded", "[x](&amp;#106;avascript:alert(1))"],
  ["zero width inside scheme", "[x](java\u200bscript:alert(1))"],
  ["nul byte inside scheme", "[x](java\u0000script:alert(1))"],
  ["quote trying to break the attribute", '[x](https://example.com/"onmouseover="alert(1))'],
  ["angle bracket in url", "[x](https://example.com/<svg/onload=alert(1)>)"],
  ["protocol relative", "[x](//evil.example/x)"],
  ["backslash trick", "[x](https:\\\\evil.example/x)"],
];

for (const [name, markdown] of hostile) {
  const out = api.md(markdown);
  const hasAnchor = out.includes("<a ");
  const hasScriptScheme = /href="\s*(javascript|data|vbscript|file):/i.test(out);
  check(
    `hostile link stays text: ${name}`,
    !hasAnchor && !hasScriptScheme,
    `rendered: ${out.slice(0, 160)}`
  );
}

// A real https link must still work, and its ampersands must be escaped once.
const good = api.md("[room](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3)");
check(
  "https link still renders as an anchor",
  good.includes('<a href="https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3"') &&
    good.includes('rel="noopener noreferrer"'),
  `rendered: ${good.slice(0, 200)}`
);

const upper = api.md("[x](HTTPS://example.com/a?b=1&c=2)");
check(
  "uppercase scheme allowed and query escaped",
  upper.includes('href="HTTPS://example.com/a?b=1&amp;c=2"'),
  `rendered: ${upper.slice(0, 200)}`
);

// Raw HTML in a comment is text, never markup.
const rawHtml = api.md('<img src=x onerror="alert(1)"> <script>alert(2)</script>');
check(
  "raw HTML stays escaped text",
  !rawHtml.includes("<img") && !rawHtml.includes("<script"),
  `rendered: ${rawHtml.slice(0, 200)}`
);

// An attribute cannot be closed from inside a label either.
const labelBreak = api.md('[" onmouseover="alert(1)](https://example.com)');
check(
  "quote in the label cannot break the attribute",
  !/href="[^"]*"\s+onmouseover/.test(labelBreak),
  `rendered: ${labelBreak.slice(0, 200)}`
);

// A malformed or empty URL is not an anchor.
for (const [name, markdown] of [
  ["empty url", "[x]()"],
  ["bare word", "[x](notaurl)"],
  ["scheme only", "[x](https://)"],
]) {
  const out = api.md(markdown);
  check(`malformed link stays text: ${name}`, !out.includes("<a "), `rendered: ${out.slice(0, 160)}`);
}

console.log(
  failures === 0
    ? `\nALL ${hostile.length + 7} CASES PASSED: no hostile link or raw HTML becomes executable in docs/team-room.html`
    : `\n${failures} CASE(S) FAILED`
);
process.exit(failures === 0 ? 0 : 1);
