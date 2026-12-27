# Conformance

`run.sh` checks that `src/table.rt` is made from the HTML Standard's `entities.json`, and runs ampersnake on every name of that
file and on html5lib-tests' cases of character references. It fails if a file, the table or a result differs. It needs an
installed Rattle toolchain 0.27.376.

| File | Cases run | From |
|---|---|---|
| `whatwg/entities.json` | all 2,231 names | [whatwg/html-build](https://github.com/whatwg/html-build), `entities/out/entities.json` at `283a3531a61106d07d9a7d9fb3e6f3b9bfd33d70` |
| `html5lib/entities.test` | all 80 | [html5lib-tests](https://github.com/html5lib/html5lib-tests), `tokenizer/` at `c5495c539ca8a79c3c5107f5f14010bcff9a35d5` |
| `html5lib/namedEntities.test` | all 4,210 | The same |
| `html5lib/numericEntities.test` | all 336 | The same |
| `html5lib/test1.test` | 21 of 69 | The same |
| `html5lib/test2.test` | 9 of 46 | The same |
| `html5lib/test4.test` | 23 of 85 | The same |

- Each name is looked up, matched a character at a time, and read in text and in an attribute.
- Of the last three files, the cases run are those with a `&`, each in text or in an attribute's value. The others test the rest
  of a tokenizer.
- The parse errors that the cases name are not compared: ampersnake reports none.

`SHA256SUMS` pins each file. None of this folder is part of the can. `whatwg/LICENSE` and `html5lib/LICENSE` hold the terms of
the files beside them.

`json/` reads JSON for the two programs here, and `table/` writes `src/table.rt`: `run.sh --table` does so when the Standard's
file changes.
