# unicode_width — guide for AI agents

Crystal shard that measures the terminal cells (0, 1 or 2 per cluster) that code points and text take.
It uses Unicode 18.0.0 tables, UAX #29 grapheme clusters and kitty's cell-splitting algorithm.
Escape sequences take no cells. It has no dependencies and does no allocation, except for the methods that return a new `String`.

## Install

```yaml
dependencies:
  unicode_width:
    github: asekii-org/unicode_width
    version: ~> 1.0
```

Requires Crystal >= 1.22.0. Run `shards install`.

The `postinstall` script runs `crystal run tools/gen_tables.cr` only when `src/unicode_width/data/tables.bin` is missing.
The shard ships that file, so a normal install runs no generator.
If the generator does run, it reads the vendored `.ucd/` files and needs no network.
It requires `http/client`, so compiling it needs OpenSSL development headers.

## Require

```crystal
require "unicode_width"
```

Everything lives in `module UnicodeWidth`. The tables are embedded at compile time from `tables.bin`.
A missing or corrupt file fails the build with `src/unicode_width/data/tables.bin: not a unicode_width table (run make tables)` or `... truncated (run make tables)`.

## API

`UnicodeWidth::Codepoint` is `Char | Int32 | UInt32`.
Every method takes an optional `policy : Policy = Policy.new` as its last positional argument.
Every method that takes `String` also accepts `Bytes` (UTF-8).

| Call | Returns |
|------|---------|
| `UnicodeWidth.of(codepoint)` | `Int32` cells of one code point alone: 0, 1 or 2. C0 controls and invalid code points give 0 |
| `UnicodeWidth.of(text)` / `of(bytes)` / `of(Enumerable(Char \| Int32 \| UInt32))` | `Int32` total cells. Ill-formed UTF-8 counts as U+FFFD |
| `UnicodeWidth.each_cluster(text) { \|offset, size, width\| }` | Yields byte offset, byte size and width of every cluster; the clusters cover the text without gaps. For `Enumerable` input, offset and size count code points |
| `UnicodeWidth.fit(text, cells)` | `{bytes, width}` of the longest prefix that fits in *cells*, ending on a cluster boundary |
| `UnicodeWidth.truncate(text, cells, tail = "…")` / `truncate(io, ...)` | Text cut to *cells* including *tail*. Open SGR styles and hyperlinks are closed as they would have been. Negative *cells* counts as 0 |
| `UnicodeWidth.pad(text, cells, align = :left)` / `pad(io, ...)` | Text padded with spaces to *cells*. `Align::Left`, `Right` or `Center` (an odd space goes right). Text already wide enough comes back unchanged |
| `UnicodeWidth.offset_at(text, column)` | Byte offset of the cluster covering *column*, or `text.bytesize` past the end |
| `UnicodeWidth.column(text, from: 0, tab: 8)` | Cursor column after drawing one line. Handles tab, CR and BS (not past 0); other controls stay in place |
| `UnicodeWidth.expand_tabs(text, tab: 8, from: 0)` / `expand_tabs(io, ...)` | Text with tabs replaced by spaces |
| `UnicodeWidth.props(codepoint)` | `Props`: `pictographic?`, `invalid?`, `plain?` |
| `UnicodeWidth::UNICODE_VERSION` | `"18.0.0"` |

### Policy

`Policy.new(ambiguous: 1, graphemes: true, escapes: true)` describes the target terminal.

- `ambiguous: 2` gives CJK-terminal widths for East Asian Ambiguous code points. Any value other than 1 or 2 raises `ArgumentError`.
- `graphemes: false` gives terminals without grapheme support (no mode 2027): every code point with a width starts a cell, and variation selectors change nothing.
- `escapes: false` makes ESC a plain C0 control, so the rest of the sequence counts as text.
- `policy.cells(props)` returns the cells of a `Props` under this policy.

### Stream

`Stream` is for text that arrives in chunks split anywhere, including inside UTF-8 sequences and escape sequences.

```crystal
stream = UnicodeWidth::Stream.new(policy)
stream.write(chunk) { |width| }   # yields each finished cluster's width
stream.flush { |width| }          # ends the text; yields the open cluster
cursor = stream.advance(chunk)    # Int32 cursor movement (may be -1 when VS15 shrinks a cluster)
```

A cluster's width is yielded only after the next cluster starts, or at `flush`.
`write` and `advance` also take a single `Codepoint`.

### Placer

`Placer` is for terminal emulators that place code points one at a time.

- `put(codepoint)` (or `put(codepoint, props)`) returns `Placer::Step`:
  - `Start`: opened a cluster.
  - `Join`: joined the open cluster.
  - `Skip`: discarded an invalid code point.
- `width` gives the open cluster's cells. A `Join` can change it: VS16 makes 1 into 2, VS15 makes 2 into 1.
- `reset` closes the open cluster.
- `policy` can be reassigned and applies from the next code point.
- Fast path: when `plain?` is true and `props.plain?` is true, `plain!(codepoint, width)` may replace `put`.

## Errors

`ArgumentError` is raised for:

- `Policy.new` with *ambiguous* not 1 or 2.
- `offset_at` with a negative *column*.
- `column` or `expand_tabs` with *tab* < 1.

Nothing else raises. Invalid code points, ill-formed UTF-8 and unterminated escape sequences are measured, never rejected.

## Gotchas

- `of(codepoint)` measures a code point alone. `of(text)` measures clusters: `of("é") == 1`, not the sum of the code points' widths (1 + 0).
- With the default policy, ZWJ emoji sequences and flags count as one cluster of 2 cells. A terminal without grapheme support needs `graphemes: false`.
- `Stream` and `Placer` are structs. Keep them in a local or instance variable and call methods on that. A copy (method argument, block parameter, getter result) continues independently of the original.
- `Placer` ignores escape sequences. Call `reset` wherever nothing should join the open cell. `Stream` and the text methods handle escapes themselves.
- Code points outside 0..0x10FFFF and surrogates are invalid and take 0 cells.
- Width rules follow kitty, not POSIX `wcwidth`. The differences are in `guides/width_rules.rst`.

## :nodoc: internals

`UnicodeWidth::Break`, `Conjunct`, `Cells`, `Segmenter`, `Props#bits`, `Props.new(bits)` and `Props.pack` are public only for the table generator (`tools/gen_tables.cr`) and the specs.
They are not an extension point. Do not use them from other shards; their layout follows the tables.
