// Rendering safety check for docs/team-room.html.
//
// The room is a public GitHub issue, so any GitHub account can post a comment
// into it, and that comment is rendered on the owner's phone. This proves two
// things about the shipped page:
//   1. no comment text ever becomes an executable link, and
//   2. no comment text is ever parsed as HTML - the page builds nodes and sets
//      textContent, so `<img onerror=...>` is shown as characters.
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

// A DOM small enough to run the page's own renderer: elements, text nodes,
// attributes, appendChild, firstChild, removeChild and textContent.
function makeDom() {
  function Node(tag) {
    this.tagName = tag;
    this.childNodes = [];
    this.attrs = Object.create(null);
    this._text = null;
  }
  Node.prototype.appendChild = function (child) {
    this.childNodes.push(child);
    child.parentNode = this;
    return child;
  };
  Node.prototype.removeChild = function (child) {
    const at = this.childNodes.indexOf(child);
    if (at !== -1) this.childNodes.splice(at, 1);
    return child;
  };
  Node.prototype.setAttribute = function (name, value) {
    this.attrs[name] = String(value);
  };
  Object.defineProperty(Node.prototype, "firstChild", {
    get() {
      return this.childNodes.length ? this.childNodes[0] : null;
    },
  });
  Object.defineProperty(Node.prototype, "textContent", {
    get() {
      if (this.tagName === "#text") return this._text;
      if (this.childNodes.length === 0) return this._text === null ? "" : this._text;
      return this.childNodes.map((c) => c.textContent).join("");
    },
    set(value) {
      this.childNodes = [];
      this._text = String(value);
    },
  });

  return {
    createElement: (tag) => new Node(String(tag).toUpperCase()),
    createTextNode: (text) => {
      const n = new Node("#text");
      n._text = String(text);
      return n;
    },
  };
}

function escapeText(s) {
  return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}
function escapeAttr(s) {
  return escapeText(s).replace(/"/g, "&quot;");
}
function serialize(node) {
  if (node.tagName === "#text") return escapeText(node.textContent);
  const tag = node.tagName.toLowerCase();
  const attrs = Object.keys(node.attrs)
    .map((k) => ` ${k}="${escapeAttr(node.attrs[k])}"`)
    .join("");
  return `<${tag}${attrs}>${node.childNodes.map(serialize).join("")}</${tag}>`;
}

// Pull the page's own rendering functions out of the file so the test exercises
// the shipped code, not a copy of it.
const start = html.indexOf("  // --- link safety");
const end = html.indexOf("  function clear(node){");
if (start === -1 || end === -1 || end <= start) {
  console.error("FAIL: could not find the renderer in docs/team-room.html");
  process.exit(1);
}
const source = html.slice(start, end);
const api = new Function("document", source + "\nreturn { renderInto: renderInto, safeHref: safeHref, document: document };")(makeDom());

function render(markdown) {
  const box = api.document.createElement("div");
  api.renderInto(box, markdown);
  return { html: serialize(box), text: box.textContent };
}

let failures = 0;
function check(name, ok, detail) {
  if (ok) console.log(`PASS  ${name}`);
  else {
    failures++;
    console.log(`FAIL  ${name}`);
    if (detail) console.log(`      ${detail}`);
  }
}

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
  const out = render(markdown);
  check(
    `hostile link stays text: ${name}`,
    !out.html.includes("<a ") && !/href="\s*(javascript|data|vbscript|file):/i.test(out.html),
    `rendered: ${out.html.slice(0, 160)}`
  );
  // and the reader sees the literal markdown, not a link
  check(
    `hostile link shows as written: ${name}`,
    out.text === markdown.replace(/\n/g, " "),  // a soft line break inside a paragraph becomes a space
    `text was: ${JSON.stringify(out.text).slice(0, 120)}`
  );
}

const good = render("[room](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3)");
check(
  "https link still renders as an anchor",
  good.html.includes('<a href="https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3"') &&
    good.html.includes('rel="noopener noreferrer"') &&
    good.html.includes('target="_blank"'),
  `rendered: ${good.html.slice(0, 220)}`
);

const upper = render("[x](HTTPS://example.com/a?b=1&c=2)");
check(
  "uppercase scheme allowed, query escaped in the attribute",
  upper.html.includes('href="HTTPS://example.com/a?b=1&amp;c=2"'),
  `rendered: ${upper.html.slice(0, 220)}`
);

const rawHtml = render('<img src=x onerror="alert(1)"> <script>alert(2)</script>');
check(
  "raw HTML is shown as text, never parsed",
  !rawHtml.html.includes("<img") && !rawHtml.html.includes("<script") &&
    rawHtml.html.includes("&lt;img") && rawHtml.text.includes("<img src=x"),
  `rendered: ${rawHtml.html.slice(0, 200)}`
);

const labelBreak = render('[" onmouseover="alert(1)](https://example.com)');
check(
  "a quote in the label cannot add an attribute",
  !/href="[^"]*"\s+onmouseover/.test(labelBreak.html),
  `rendered: ${labelBreak.html.slice(0, 220)}`
);

for (const [name, markdown] of [
  ["empty url", "[x]()"],
  ["bare word", "[x](notaurl)"],
  ["scheme only", "[x](https://)"],
]) {
  const out = render(markdown);
  check(`malformed link stays text: ${name}`, !out.html.includes("<a "), `rendered: ${out.html.slice(0, 160)}`);
}

// The renderer still produces the same shapes the page styles.
const shapes = render("# H1\n## H2\n- a\n  - b\n\n1. one\n\n| a | b |\n|---|---|\n| 1 | 2 |\n\n```\ncode\n```\n\nplain **bold** and *em* and `code`");
for (const tag of ["<h1", "<h2", "<ul", "<li", "<ol", "<table", "<th", "<td", "<pre", "<code", "<strong", "<em", "<p"]) {
  check(`still renders ${tag}>`, shapes.html.includes(tag), `rendered: ${shapes.html.slice(0, 260)}`);
}

console.log(
  failures === 0
    ? `\nALL ${hostile.length * 2 + 8} CHECKS PASSED: no comment text becomes an executable link or markup in docs/team-room.html`
    : `\n${failures} CHECK(S) FAILED`
);
process.exit(failures === 0 ? 0 : 1);
