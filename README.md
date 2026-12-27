# ampersnake

Escapes text for HTML, and reads the character references in HTML text back as the HTML Standard says, for programs that write
or read HTML.

```rattle
use ampersnake::{escape_attribute, escape_text, unescape_text};

/// A link to `address` that shows `label`, whatever characters they have.
fn link(address: &str, label: &str) -> String {
    let mut html = String::new();
    html.push_str("<a href=\"");
    html.push_str(&escape_attribute(address));
    html.push_str("\">");
    html.push_str(&escape_text(label));
    html.push_str("</a>");
    html
}

// link("/?a=1&b=2", "1 < 2") is <a href="/?a=1&amp;b=2">1 &lt; 2</a>.
// unescape_text("caf&eacute; &#x1F40D; &notit;") is "café 🐍 ¬it;".
```

## Interface

```rattle
pub fn escape_text(text: &str) -> String;
pub fn escape_attribute(value: &str) -> String;
pub fn text_escape(c: char) -> Option<&'static str>;
pub fn attribute_escape(c: char) -> Option<&'static str>;

pub fn unescape_text(text: &str) -> String;
pub fn unescape_attribute(value: &str) -> String;

pub const LONGEST_NAME: usize = 32;

pub fn named(name: &str) -> Option<Characters>;
pub fn numbered(number: u32) -> char;

pub struct Characters { /* private */ }     // Clone, Copy, Debug, PartialEq, Eq
impl Characters {
    pub fn first(self) -> char;
    pub fn second(self) -> Option<char>;
}

pub struct NameMatcher { /* private */ }    // Clone, Copy, Debug
impl NameMatcher {
    pub fn new() -> NameMatcher;
    pub fn push(&mut self, c: char) -> bool;
    pub fn longest(&self) -> Option<Match>;
}

pub struct Match { /* private */ }          // Clone, Copy, Debug, PartialEq, Eq
impl Match {
    pub fn length(self) -> usize;
    pub fn characters(self) -> Characters;
    pub fn ends_with_semicolon(self) -> bool;
}
```

## What each does

### Escaping

| | `&` | `<` | `>` | no-break space | `"` | `'` |
|---|---|---|---|---|---|---|
| `escape_text`, `text_escape` | `&amp;` | `&lt;` | `&gt;` | `&nbsp;` | | |
| `escape_attribute` | `&amp;` | `&lt;` | `&gt;` | `&nbsp;` | `&quot;` | `&#39;` |
| `attribute_escape` | `&amp;` | `&lt;` | `&gt;` | `&nbsp;` | `&quot;` | |

- `escape_text` is for an element's text, and `escape_attribute` for an attribute's value between double or single quotes.
- `text_escape` and `attribute_escape` give the reference for one character, or None if it stays as it is. They are the
  Standard's "escaping a string", for a program that has to write what its serialization writes, or whose text is no `&str`.
  `attribute_escape` leaves `'`, since the Standard always writes double quotes. That is its only difference from
  `escape_attribute`.

### Reading back

- `unescape_text` reads an element's text, and `unescape_attribute` an attribute's value without its quotes. Both read named,
  decimal and hexadecimal references, with a semicolon or without where the Standard allows it, and take the longest name that
  fits: `&notit;` is `¬it;`, and `&notin;` is `∉`. A `&` that begins no reference stays.
- They differ in one rule: in an attribute, a name without its semicolon is no reference if a letter, a digit or `=` follows. So
  `?a=1&copy=2` stays as it is there, and is `?a=1©=2` in text.
- `named` gives what one name stands for, one character or two. The name is without its `&` and with its semicolon: `amp;` and
  `amp` are both names, and `hearts` is none, since only `hearts;` is.
- `numbered` gives what a number stands for: U+FFFD for 0, a surrogate and a number beyond U+10FFFF, and windows-1252's character
  for 0x80 to 0x9F, so that `&#128;` is `€`.
- `NameMatcher` is for a tokenizer. `push` takes the characters after a `&` one at a time, and says whether a longer name is
  still possible; `longest` gives the longest so far. Input that ends in the middle of a name can go on later. After
  `LONGEST_NAME` characters it never asks for more, which bounds a loop.

There are no errors: the Standard gives every text a meaning. It also calls some references parse errors, and ampersnake does
not report those.

## Limits

None on length. The time is linear: at each `&`, at most 32 characters are looked at for a name, and a number is read once. The four
functions that return a `String` allocate it and nothing else; the others allocate nothing.

## What is proved

`rack build` checks these claims, with Rattle toolchain 0.27.376.

| | Claim |
|---|---|
| Every function and method | **Total**: it ends and never panics, for every input. That does not cover running out of memory or stack. |
| Every index, sum and conversion in them | **In bounds.** |
| Every function and method | Does nothing beside giving its result but **allocate** (`specs/Allows.antt`): no file, clock or device. A crate that proves such a limit of itself can call them. |

**Only tested:** every result. No proof says that a reference is read as the Standard says, that escaped text reads back, or how
long a function takes. The tests are, in the repository's `conformance/`:

- Each of the 2,231 names of the Standard's table, looked up, matched, and read in text and in an attribute. `src/table.rt` is
  compared with what a program there makes from the Standard's file.
- html5lib-tests' 4,679 cases of character references in text or in an attribute.

In `src/tests.rt` are examples of each rule.

Rattle is experimental research software: a proof is checked by that toolchain, under the assumptions that the
toolchain's proof report states. A program built with proofs off has only the tests.

## Standard

The [HTML Standard](https://html.spec.whatwg.org/)'s tokenizer, from its character reference state on, "escaping a string", and
its named character references: `entities.json` of whatwg/html-build at `283a3531a61106d07d9a7d9fb3e6f3b9bfd33d70`, SHA-256
`d741d877ac77c4194c4ad526b5b4a19aef8dfe411ab840a466891cdbb9f362e6`. `escape_attribute` differs from it in `'`, as the table above
shows.

## What it does not do

- **Escaping makes text safe only where a parser reads references.** In a `script` or `style` element it does not, and in an
  attribute without quotes a space still ends the value.
- **It does not judge an address or a script.** `javascript:` in an `href`, or anything in an `onclick`, is as dangerous
  escaped as not.
- It does not remove or read tags: `unescape_text("<b>&lt;")` is `<b><`. Text that was unescaped has to be escaped before it is
  written into HTML again.
- It takes text as it is: normalizing line ends and replacing null characters is left to the parser before it.
- It does not know XML's own entities, where a document can declare more.

## Licence

Apache-2.0. The table of names is made from the HTML Standard, whose parts in source code are under the BSD 3-Clause License:
`NOTICE` holds it. The repository's `conformance/` holds the Standard's file and html5lib-tests' cases (MIT), with their
licences. They are no part of this can.
