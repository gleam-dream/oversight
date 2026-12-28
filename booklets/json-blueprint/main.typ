#import "../shared/theme.typ": *
#import "figures.typ": *
#import "../shared/theme.typ" as theme

// Keep every short listing on one page
#let codefile(name, body) = block(breakable: false, theme.codefile(name, body))

// ═════════════════════════════════════════════════════════════
//  WORKS CITED — defined first so the text can number them
// ═════════════════════════════════════════════════════════════

#let jb = "https://github.com/gleam-dream/json_blueprint/blob/main/"
#let adr(n, slug) = jb + "docs/adr/" + n + "-" + slug + ".md"

#let works = (
  ("king", "Parse, don't validate (5 November 2019)", "Alexis King", "https://lexi-lambda.github.io/blog/2019/11/05/parse-don-t-validate/"),
  ("turrets", "The Seven Turrets of Babel: A Taxonomy of LangSec Errors and How to Expunge Them", "Momot, Bratus, Hallberg, Patterson · IEEE SecDev 2016", "https://doi.org/10.1109/SecDev.2016.019"),
  ("rfc761", "RFC 761: DoD Standard Transmission Control Protocol, §2.10 Robustness Principle (January 1980)", "IETF · J. Postel, ed.", "https://www.rfc-editor.org/rfc/rfc761"),
  ("rfc7493", "RFC 7493: The I-JSON Message Format (March 2015)", "IETF · T. Bray, ed.", "https://www.rfc-editor.org/rfc/rfc7493"),
  ("rfc9413", "RFC 9413: Maintaining Robust Protocols (June 2023)", "IAB · M. Thomson, D. Schinazi", "https://www.rfc-editor.org/rfc/rfc9413"),
  ("mcp", "Model Context Protocol 2026-07-28 — Server: Tools", "modelcontextprotocol.io", "https://modelcontextprotocol.io/specification/2026-07-28/server/tools"),
  ("oas31", "OpenAPI Specification v3.1.0 — Schema Object", "OpenAPI Initiative", "https://spec.openapis.org/oas/v3.1.0"),
  ("kennedy", "Functional Pearl: Pickler combinators", "A. J. Kennedy · JFP 14(6), 2004", "https://doi.org/10.1017/S0956796804005209"),
  ("lenses", "Combinators for bidirectional tree transformations: A linguistic approach to the view-update problem", "Foster, Greenwald, Moore, Pierce, Schmitt · ACM TOPLAS 29(3), 2007", "https://doi.org/10.1145/1232420.1232424"),
  ("rendel", "Invertible syntax descriptions: unifying parsing and pretty printing", "Rendel, Ostermann · Haskell Symposium 2010", "https://doi.org/10.1145/1863523.1863525"),
  ("xia", "Composing bidirectional programs monadically", "Xia, Orchard, Wang · ESOP 2019", "https://arxiv.org/abs/1902.06950"),
  ("aesonh", "Data.Aeson — ToJSON, FromJSON, Value", "Hackage", "https://hackage.haskell.org/package/aeson/docs/Data-Aeson.html"),
  ("aeson", "Data.Aeson.Types.Internal (source): defaultOptions, defaultTaggedObject", "haskell/aeson on GitHub", "https://github.com/haskell/aeson/blob/master/src/Data/Aeson/Types/Internal.hs"),
  ("elm", "Json.Decode (source)", "elm/json on GitHub", "https://github.com/elm/json/blob/master/src/Json/Decode.elm"),
  ("iots", "io-ts: the Type class", "gcanti/io-ts on GitHub", "https://github.com/gcanti/io-ts/blob/master/index.md"),
  ("zodcodec", "Zod v4.1.0 release: z.codec()", "colinhacks/zod on GitHub", "https://github.com/colinhacks/zod/releases/tag/v4.1.0"),
  ("autodocodec", "autodocodec: self-documenting encoder and decoder", "Tom Sydney Kerckhove, GitHub", "https://github.com/NorfairKing/autodocodec"),
  ("rfc8259", "RFC 8259: The JavaScript Object Notation (JSON) Data Interchange Format (STD 90, December 2017)", "IETF · T. Bray, ed.", "https://www.rfc-editor.org/rfc/rfc8259"),
  ("ecma404", "ECMA-404: The JSON Data Interchange Syntax, 2nd edition (December 2017)", "Ecma International", "https://ecma-international.org/wp-content/uploads/ECMA-404_2nd_edition_december_2017.pdf"),
  ("crockford", "The Discovery of JSON", "Douglas Crockford, 2008", "https://nofluffjuststuff.com/blog/douglas_crockford/2008/01/the_discovery_of_json"),
  ("xids", "X IDs", "X developer documentation", "https://docs.x.com/fundamentals/x-ids"),
  ("serdenum", "serde_json number.rs (source): arbitrary_precision", "serde-rs/json on GitHub", "https://github.com/serde-rs/json/blob/master/src/number.rs"),
  ("steele", "How to print floating-point numbers accurately", "Steele, White · PLDI 1990", "https://doi.org/10.1145/93542.93559"),
  ("ryu", "Ryū: fast float-to-string conversion", "U. Adams · PLDI 2018", "https://doi.org/10.1145/3192366.3192369"),
  ("seriot", "Parsing JSON is a Minefield", "Nicolas Seriot, 2016, rev. 2018", "https://seriot.ch/security/parsing_json.html"),
  ("bishop", "An Exploration of JSON Interoperability Vulnerabilities", "Jake Miller, Bishop Fox, 2021", "https://bishopfox.com/blog/json-interoperability-vulnerabilities"),
  ("serdevalue", "serde_json value/de.rs (source): visit_map", "serde-rs/json on GitHub", "https://github.com/serde-rs/json/blob/master/src/value/de.rs"),
  ("serdederive", "serde_derive de/struct_.rs (source): duplicate_field", "serde-rs/serde on GitHub", "https://github.com/serde-rs/serde/blob/master/serde_derive/src/de/struct_.rs"),
  ("otpjsonsrc", "json.erl (source): object_push and object_finish", "erlang/otp on GitHub", "https://github.com/erlang/otp/blob/master/lib/stdlib/src/json.erl"),
  ("serdede", "serde_json de.rs (source): remaining_depth: 128", "serde-rs/json on GitHub", "https://github.com/serde-rs/json/blob/master/src/de.rs"),
  ("tc39", "JSON.parse source text access (Stage 4)", "TC39 proposal", "https://github.com/tc39/proposal-json-parse-with-source"),
  ("rfc7396", "RFC 7396: JSON Merge Patch (October 2014)", "IETF · P. Hoffman, J. Snell", "https://www.rfc-editor.org/rfc/rfc7396"),
  ("oasmig", "Migrating from OpenAPI 3.0 to 3.1.0", "OpenAPI Initiative blog, 2021", "https://www.openapis.org/blog/2021/02/16/migrating-from-openapi-3-0-to-3-1-0"),
  ("serdewith", "serde_with::rust::double_option", "docs.rs", "https://docs.rs/serde_with/latest/serde_with/rust/double_option/index.html"),
  ("zodapi", "Defining schemas — objects, optionals and nullables", "zod.dev", "https://zod.dev/api"),
  ("serdecont", "Container attributes — deny_unknown_fields", "serde.rs", "https://serde.rs/container-attrs.html"),
  ("serdeenum", "Enum representations", "serde.rs", "https://serde.rs/enum-representations.html"),
  ("pydconf", "Configuration — extra", "Pydantic documentation", "https://pydantic.dev/docs/validation/latest/api/pydantic/config/"),
  ("ecto", "Ecto.Changeset", "HexDocs (Ecto)", "https://hexdocs.pm/ecto/Ecto.Changeset.html"),
  ("protobuf", "Language Guide (proto 3) — Updating a message type; Unknown fields", "protobuf.dev", "https://protobuf.dev/programming-guides/proto3/"),
  ("avro", "Apache Avro 1.11.1 Specification — Schema Resolution", "Apache Avro", "https://avro.apache.org/docs/1.11.1/specification/"),
  ("zyp", "draft-zyp-json-schema-00 (December 2009)", "IETF datatracker · K. Zyp, ed.", "https://datatracker.ietf.org/doc/html/draft-zyp-json-schema-00"),
  ("jscore", "JSON Schema: A Media Type for Describing JSON Documents (Draft 2020-12)", "json-schema.org", "https://json-schema.org/draft/2020-12/json-schema-core"),
  ("jsval", "JSON Schema Validation: A Vocabulary for Structural Validation of JSON (Draft 2020-12)", "json-schema.org", "https://json-schema.org/draft/2020-12/json-schema-validation"),
  ("zodjs", "JSON Schema", "zod.dev", "https://zod.dev/json-schema"),
  ("pydjs", "JSON Schema", "Pydantic documentation", "https://pydantic.dev/docs/validation/latest/concepts/json_schema/"),
  ("effguide", "Processes — Loss of Sharing", "Erlang Efficiency Guide", "https://www.erlang.org/doc/system/eff_guide_processes.html"),
  ("readme", "JSON Blueprint README", "gleam-dream/json_blueprint", jb + "README.md"),
  ("design", "JSON contracts design", "gleam-dream/json_blueprint", jb + "docs/design/contracts/design.typ"),
  ("oracle", "Oracle: references, comparisons and limits", "gleam-dream/json_blueprint", jb + "docs/ORACLE.md"),
  ("practice", "Codec practice", "gleam-dream/json_blueprint", jb + "docs/CODEC-PRACTICE.md"),
  ("migration", "Migrating to JSON Blueprint 5.0", "gleam-dream/json_blueprint", jb + "docs/MIGRATION.md"),
  ("adr1", "Keep schema-aware conversion in Blueprint and expose finite support (ADR 0001)", "gleam-dream/json_blueprint", adr("0001", "schema-aware-ownership-and-finite-support")),
  ("adr2", "Preserve exact wire numbers and name native conversion policies (ADR 0002)", "gleam-dream/json_blueprint", adr("0002", "exact-numbers-and-native-projection")),
  ("adr6", "Match witnesses structurally and keep callback laws with their owner (ADR 0006)", "gleam-dream/json_blueprint", adr("0006", "structural-witnesses-and-uncertified-callbacks")),
  ("adr19", "Bound nesting depth by default (ADR 0019)", "gleam-dream/json_blueprint", adr("0019", "bound-nesting-depth-by-default")),
  ("adr21", "Accept and ignore annotation keywords (ADR 0021)", "gleam-dream/json_blueprint", adr("0021", "accept-and-ignore-annotation-keywords")),
  ("adr28", "Keep a record's shape independent of the document (ADR 0028)", "gleam-dream/json_blueprint", adr("0028", "keep-a-records-shape-independent-of-the-document")),
  ("adr29", "Stop at a definition mistake (ADR 0029)", "gleam-dream/json_blueprint", adr("0029", "stop-at-a-definition-mistake")),
  ("adr30", "Hold no value in a codec, and write only what it reads (ADR 0030)", "gleam-dream/json_blueprint", adr("0030", "hold-no-value-in-a-codec")),
  ("toolhub", "tool_hub: relay_discovery.gleam", "gleam-dream/oversight", "https://github.com/gleam-dream/oversight/blob/main/apps/tool_hub/src/relay_discovery.gleam"),
)

#let work-keys = works.map(w => w.at(0))
#let cw(..keys) = src(..keys.pos().map(k => {
  let i = work-keys.position(x => x == k)
  assert(i != none, message: "unknown work: " + k)
  i + 1
}))

#show: book.with(
  title: "Parse Once, Describe Once: Codecs, Exact Numbers and the Contracts of the Wire",
  short-title: "Parse Once, Describe Once")

// ═════════════════════════════════════════════════════════════
//  COVER
// ═════════════════════════════════════════════════════════════
#page(margin: 0pt, fill: rgb("#121d2e"), header: none, footer: none)[
  #place(top + left, dy: 26mm, cover-art())
  #place(top + left, dx: 16mm, dy: 16mm,
    label-text("Gleam · JSON · JSON Schema", fill: gold, size: 6.5pt, tracking: 0.34em))
  #place(top + left, dx: 16mm, dy: 140mm, block(width: 120mm)[
    #set par(leading: 0.3em, justify: false, first-line-indent: 0pt)
    #text(font: serif, size: 40pt, fill: paper)[Parse Once,\ Describe Once]
    #v(5mm)
    #line(length: 22mm, stroke: 1pt + gold)
    #v(3mm)
    #set par(leading: 0.5em)
    #text(font: serif, style: "italic", size: 13pt, fill: gold-soft)[
      Codecs, exact numbers and the\ contracts of the wire]
  ])
  #place(bottom + left, dx: 16mm, dy: -12mm,
    label-text("A guide to the ideas behind JSON Blueprint", fill: rgb("#8796ad"), size: 5.6pt, tracking: 0.28em))
]

// ═════════════════════════════════════════════════════════════
//  TITLE PAGE AND CONTENTS
// ═════════════════════════════════════════════════════════════
#page(header: none, footer: none)[
  #set par(first-line-indent: 0pt, justify: false)
  #v(1fr)
  #align(center)[
    #label-text("A booklet on wire contracts", fill: gold, tracking: 0.3em)
    #v(6mm)
    #text(font: serif, size: 26pt, fill: navy)[Parse Once, Describe Once]
    #v(2mm)
    #text(font: serif, style: "italic", size: 12pt, fill: slate)[
      Bidirectional codecs, exact numbers,\ strict admission and finite schemas]
    #v(7mm)
    #box(width: 40mm, mini-codec())
  ]
  #v(1fr)
  #label-text("Contents", fill: gold, size: 6.8pt, tracking: 0.32em)
  #v(2mm)
  #outline(title: none, depth: 1)
  #v(1fr)
  #align(center, text(font: sans, size: 6.2pt, fill: slate)[
    Describes JSON Blueprint 5.0. Code samples are Gleam, typeset with Rust syntax highlighting.])
]

#counter(page).update(1)

// ═════════════════════════════════════════════════════════════
= Parsing at the Boundary
// ═════════════════════════════════════════════════════════════

#opening[Every program that speaks JSON has a boundary where text written by someone else becomes data the program acts on. HTTP request bodies, queue payloads, stored documents and, increasingly, the arguments a language model passes to a tool all cross such a boundary. What happens there decides most of what can go wrong later: whether a misspelt field is noticed, whether two services read one document the same way, whether a number keeps its value, whether an attacker can make a parser do unbounded work.]

== Validation that forgets

A common way to handle untrusted input is to check it and then carry on with the original, loosely typed value. Alexis King named the alternative in an essay whose title became a slogan: _parse, don't validate_.#cw("king") A parser does the same checks but returns a value of a more precise type that records what was checked, so later code cannot be handed something unchecked. A validator throws that knowledge away.

The language-theoretic security community had already described the failure mode. Momot, Bratus, Hallberg and Patterson call it _shotgun parsing_: input-validating code mixed with and spread across the processing code, so that the program can no longer reject bad input before acting on it.#cw("turrets") When a check deep in the processing finally fails, part of the input has already had effects (@shotgun).

#fig(fig-shotgun(), caption: [Shotgun parsing against a single boundary parse. On the left the fourth check fails after stock was reserved; on the right nothing runs until the decoder has returned a typed value, and a refusal carries the path to the offending member.]) <shotgun>

== Tolerance and its costs

The opposite tradition is older. Jon Postel's TCP specification of 1980 asks implementations to "be conservative in what you do, be liberal in what you accept from others".#cw("rfc761") JSON practice absorbed it: the I-JSON profile recommends that receivers ignore members they do not recognise, because insisting on understanding everything had proven brittle.#cw("rfc7493") In 2023 the Internet Architecture Board revisited the principle. RFC 9413 argues that tolerating unexpected input lets deviations accumulate until every implementation must accept every other's quirks, which it calls protocol decay, and recommends actively maintained protocols that refuse errors deliberately.#cw("rfc9413")

#pullquote[A mistake that is accepted today becomes a dialect someone must support tomorrow.]

JSON Blueprint, a Gleam library for JSON codecs and schemas, takes the strict side. Its records refuse unknown members, its parser refuses repeated keys and over-deep documents, and its numbers keep their exact value until a caller asks for a native one.#cw("design") The rest of this booklet explains the ideas behind those choices and how other ecosystems make them differently.

== Where the boundaries are

@deploy shows the shape most services share. The core works on typed values; JSON exists only at the edges, and each edge is one codec that decodes on the way in, encodes on the way out and describes the shape it expects. The descriptions leave the service as JSON Schema: in an OpenAPI document, whose Schema Object is a superset of JSON Schema 2020-12,#cw("oas31") or in a Model Context Protocol tool declaration, whose `inputSchema` is a JSON Schema object.#cw("mcp")

#fig(fig-deploy(), caption: [Where JSON boundaries sit in a typical service. Requests, queue payloads, tool calls and stored documents each enter through a codec; the same codecs publish the schemas that clients, peers and model providers read.]) <deploy>

#keyidea[Decide at the boundary, once, and hand the rest of the program a value whose type says what was decided. The cost of strictness is paid once, in a refusal; the cost of tolerance is paid forever, in dialects.]

// ═════════════════════════════════════════════════════════════
= One Definition, Three Readings
// ═════════════════════════════════════════════════════════════

#opening[A JSON boundary needs three artefacts: an encoder, a decoder and a schema. Written separately, they drift, and nothing tells you when. This chapter follows the idea of deriving all three from one description, from pickler combinators through lenses to monadic bidirectional programs, and then shows the two ideas JSON Blueprint adds for records: a field line that hands over a reader instead of a value, and a schema that, because of it, cannot depend on the document.]

== The drift problem

Many mature libraries keep the directions apart. Aeson defines `ToJSON` and `FromJSON` as separate type classes;#cw("aesonh") Elm has separate `Json.Decode` and `Json.Encode` modules.#cw("elm") Deriving both from a type keeps them consistent while defaults fit, but once one direction is written by hand, nothing checks that it inverts the other, and a hand-written schema adds a third copy to keep in step.

#fig(fig-readings(), caption: [One definition, three readings. The same `Codec(User)` encodes, decodes and describes; the schema comes from the definition alone, without any input.]) <readings>

== Picklers, lenses and biparsers

Andrew Kennedy's _Pickler combinators_ (2004) packaged a pickler and an unpickler in one value and built complex ones from simple ones: `wrap` adapts a pickler through a pair of conversions, and `alt` handles a sum type with a function that picks the tag.#cw("kennedy") Foster and colleagues then gave bidirectional transformations their laws. A _lens_ pairs a `get` with a `putback`, and is well-behaved when a round trip in either order changes nothing (the GetPut and PutGet laws).#cw("lenses") Rendel and Ostermann used partial isomorphisms so that one syntax description acts as a parser or a printer.#cw("rendel") Xia, Orchard and Wang kept the convenience of monadic parsing in this setting: a printer is precomposed with a function that extracts the part to print, an operator they call `comap`, so the rest of a monadic chain can bind what was just printed or parsed.#cw("xia")

Mainstream libraries have converged on the idea. io-ts calls its central value a codec, with `decode` and `encode`;#cw("iots") Zod added bidirectional `z.codec()` in version 4.1;#cw("zodcodec") Haskell's autodocodec derives encoding, decoding and JSON Schema from one codec.#cw("autodocodec") JSON Blueprint's `Codec(a)` belongs to this line: built from its combinators, the three artefacts cannot disagree.#cw("readme")

== The record as a list of readers

Records are where bidirectional libraries strain. Decoding reads several fields and calls a constructor; encoding takes a record apart. Fixed-arity builders stop at a chosen width, and pipe-style builders bind same-typed fields by position, so two adjacent string fields can be swapped without a type error. JSON Blueprint instead gives each field a line that binds one name:#cw("adr28")

#codefile("a record codec")[
```rust
pub fn user_codec() -> Codec(User) {
  use <- codec.record
  use name <- codec.field("name", codec.string(), get: fn(u) {
    u.name
  })
  use age <- codec.field(
    "age",
    codec.integer_between(0, 150),
    get: fn(u) { u.age },
  )
  codec.build(fn(row) { User(name: name(row), age: age(row)) })
}
```
]

Gleam's `use` turns everything below a line into a function passed to the call on that line. A field line hands that function a _reader_, not a value: `name` is a function that reads the name from a decoded row. Decoding finds each member, decodes it and keeps the results in a row; `build` then calls the constructor with what the readers find there. Encoding reads each field with its getter and encodes it (@field). Fields are bound by name, so the constructor cannot confuse two of the same type. The getter is the `comap` of Xia and colleagues: it focuses the printer on one part.#cw("xia")

#fig(fig-field(), caption: [One field, two directions. Encoding takes the value with the getter, decoding from the member; a refusal by the child codec is reported at `[Field("age")]`.]) <field>

A rule between two fields belongs to the whole record. `codec.verify` takes the finished value and the name of a field: an order's `total` is checked against the sum of its `items` after every field is read, and a mismatch is reported at `[Field("total")]` rather than at the root of the record. The same check runs before the record is written.#cw("adr28")

== Describing without input

A schema must be produced with no JSON to decode and no record to encode. JSON Blueprint runs the field lines and records each field's name, child schema and requiredness; it calls no getter, no check and not the function given to `build`.#cw("design") This is safe because a decoded value is not in scope where a field is declared, so the shape of a record is the same for every document.

Version 4 handed the decoded value to the lines below, and ran them with stand-in values to describe the record. An author could then write `codec.integer_between(0, max)`, with `max` read from an earlier field. The published schema described the bounds of the stand-in value, so it refused documents that the codec read, and nothing reported the difference. Version 5 does not document the rule better: it hands over readers, and the compiler refuses that code.#cw("adr28")

A second distinction follows. A mistake in the codec itself, such as an empty enumeration, reversed bounds or a field named twice, is not bad input; it is a programming error, and the program stops where the mistake is made or, for a record, at its first use. For labels, bounds and contracts that are loaded at run time, separate constructors return the mistake as an error instead.#cw("adr29") And where the author maps a codec through their own functions, the type system proves neither inverse nor schema agreement. JSON Blueprint checks one half as it writes: `try_map` runs the author's `decode` on what their `encode` returned, and refuses to write a value that it would not read back.#cw("adr30")

// ═════════════════════════════════════════════════════════════
= The Number Problem
// ═════════════════════════════════════════════════════════════

#opening[JSON's grammar for numbers is precise; its meaning for numbers is not. Most readers turn numbers into binary floating point, so `9007199254740993` and `0.1` mean different things to different programs. This chapter explains where the ambiguity comes from and the answer JSON Blueprint gives: keep the exact value, and make every conversion to a native number a separate, named step that can fail.]

== What the standards say

Douglas Crockford describes discovering and naming JSON in 2001 as a subset of JavaScript literals.#cw("crockford") ECMA-404 defines only its syntax and calls JSON "agnostic about the semantics of numbers".#cw("ecma404") RFC 8259 lets implementations limit range and precision, observes that IEEE 754 binary64 is widely available, and so advises that interoperability comes from expecting no more than binary64 provides; integers between $-(2^53)+1$ and $2^53-1$ are the ones implementations agree on exactly.#cw("rfc8259") I-JSON recommends sending larger exact numbers as strings.#cw("rfc7493") X's API does just that for its 64-bit identifiers, because JavaScript cannot represent them exactly.#cw("xids")

#fig(chart-reach(), caption: [How far exactness reaches. A binary64 number holds every integer up to $2^53 - 1$, about 16 digits; a 64-bit identifier needs up to 20. An exact decimal representation has no such ceiling.]) <reach>

== Keep the exact value

Other ecosystems offer escape hatches: serde_json's `arbitrary_precision` feature keeps a number's text inside its `Number`,#cw("serdenum") and Aeson stores numbers as arbitrary-precision `Scientific`.#cw("aeson") JSON Blueprint makes the exact value the default. Its `Number` is a normalized decimal: a sign, the significant digits and a power of ten, with small integers stored natively and one representation for zero. Because the representation is canonical, `1.2300e2` and `123` are the same value, and comparisons work on digits and exponents without ever passing through a float.#cw("design")

== Acceptance is not projection

The library's central numeric idea is that a number can be valid on the wire and still not fit the native type a caller wants. Conversion to `Int` or `Float` is therefore its own step, with its own failure, and rounding to the nearest float is a different operation from converting exactly.#cw("adr2") @projection shows four valid numbers against three conversions. A schema may accept `1e30` as an integer while a native-integer codec refuses it; the two outcomes are different facts with different errors.

#fig(fig-projection(), caption: [Four valid JSON numbers and three projections. The schema accepts all four; each conversion succeeds or fails for its own reason, and the exact conversion refuses anything a float would round.]) <projection>

Printing has its own subtlety. A binary64 value has many decimal spellings that read back to the same double, and the shortest is the conventional one; Steele and White founded the study of printing floats accurately in 1990, and Ryū is a fast modern algorithm for the shortest round-trip form.#cw("steele", "ryu") A float converted into an exact number takes that shortest form, so `0.1` stays `0.1`.

#antipattern(
  [Decoding money amounts or identifiers as floats because the JSON spells them as numbers.],
  [Every value passes through binary64. A price of `0.1` becomes the nearest double, and an identifier above $2^53$ silently becomes a neighbouring integer; sums and equality then disagree with the sender's.],
  [Decode exact quantities as exact numbers, or as integers with their real range, and convert to a float only where binary rounding is acceptable.],
)

// ═════════════════════════════════════════════════════════════
= What a Parser Refuses
// ═════════════════════════════════════════════════════════════

#opening[A grammar says which texts are well-formed. It says nothing about which texts a program should accept: how large, how deep, whether a key may repeat. Those are policies, and a parser that has none hands them to every function that later walks the result. This chapter looks at the evidence that parsers disagree, at what that disagreement enables, and at the admission policy that strict JSON readers apply.]

== Parsers disagree

RFC 8259 permits limits on size, nesting depth, number range and string contents.#cw("rfc8259") Nicolas Seriot's "Parsing JSON is a Minefield" tested what implementations do with that room, sorting cases into those a parser must accept, must reject, or may decide, and found that no two parsers he tested behaved alike.#cw("seriot") JSON Blueprint runs his test suite on every build as one of its independent oracles.#cw("oracle")

== Duplicate keys

RFC 8259 says object names SHOULD be unique and that when they are not, the behaviour of receiving software is unpredictable.#cw("rfc8259") The disagreement is exploitable: Bishop Fox found parsers that keep the first of a repeated key next to parsers that keep the last, and built a shopping cart in which the service that checks a price and the service that charges it read different amounts.#cw("bishop") Libraries are not even consistent internally. serde's derived structs report a duplicate field while serde_json's dynamic value keeps the last pair;#cw("serdederive", "serdevalue") Erlang's `json` module keeps the first.#cw("otpjsonsrc") I-JSON settles it: names MUST NOT repeat.#cw("rfc7493")

#fig(fig-duplicates(), caption: [One text, four readings of a repeated key. Readers that pick a pair disagree with each other; readers that refuse agree with everyone.]) <duplicates>

JSON Blueprint follows I-JSON and refuses the document. It compares names after resolving escapes, so `"a"` and `"a"` collide.#cw("design")

== Depth as well as bytes

A byte limit is the obvious admission policy, but it does not bound nesting. A one-mebibyte document can nest about half a million levels, and every function that walks a parsed value recurses once per level; on JavaScript a deep document exhausts the stack inside those walks, where the failure is thrown rather than returned.#cw("adr19") Strict readers therefore bound both. JSON Blueprint's defaults are 1 MiB and 128 levels, the recursion limit serde_json applies by default; ordinary data and generated schemas nest far less.#cw("adr19", "serdede") A separate count of values adds nothing, because every value costs at least one byte. Neither bound is a memory quota, and a caller opts out explicitly for trusted text.#cw("design")

#fig(fig-admission(), caption: [The order of strict admission. Bytes are checked before parsing, grammar before names and depth, and every check finishes before typed decoding runs. A document that both repeats a name and nests too deep may report either.]) <admission>

== Strictness on native parsers

A strict reader need not maintain its own grammar, but the host parser must not discard the evidence it needs. Erlang/OTP's JSON decoder accepts callbacks for each object and scalar, which lets a library reject repeated names and keep number text exact as the tree is built. A plain `JSON.parse` turns every number into a double; the TC39 _source text access_ proposal, now at stage 4, gives a reviver the original text of each primitive value, which is enough to keep numbers exact.#cw("tc39") JSON Blueprint uses both, with a scan for repeated names on JavaScript, and refuses on runtimes that lack source access rather than falling back to rounding.#cw("design")

// ═════════════════════════════════════════════════════════════
= The Shape of a Record
// ═════════════════════════════════════════════════════════════

#opening[Three structural questions shape every JSON format: what a missing member means compared with a `null` one, what a reader does with members it does not know, and how a sum type is spelled. None has a standard answer. This chapter compares the answers in use and explains the ones JSON Blueprint chooses.]

== Absent, null and a value

A member can be missing, present with `null`, or present with a value, and some protocols depend on the difference. JSON Merge Patch gives `null` the meaning "remove this member", so a merge patch cannot set a member to `null` at all.#cw("rfc7396") OpenAPI 3.0 had a `nullable` flag; 3.1 removed it in favour of type arrays that include `"null"`.#cw("oasmig") Libraries differ: serde reads both absence and `null` as `None` unless a helper such as `double_option` is used;#cw("serdewith") Zod separates `.optional()`, `.nullable()` and `.nullish()`;#cw("zodapi") Elm's `nullable` and `maybe` answer different questions.#cw("elm")

JSON Blueprint separates the two concerns structurally. _Optional_ is a property of the field: an optional field may be absent. _Nullable_ is a property of the value: a nullable value may be `null`. A plain optional field refuses `null`, because nothing said null was allowed; combining the two gives three states, `None`, `Some(None)` and `Some(Some(x))`, and encoding writes each back the same way.#cw("design") The published schema follows the same split, as JSON Schema itself does: optionality lives in the object's `required` list, nullability in the property's own schema (@three-states).#cw("jsval")

#codefile("absent, null and a value")[
```rust
use website <- codec.optional_field(
  "website",
  codec.nullable(codec.string()),
  get: fn(p) { p.website },
)
// {}                  -> None
// {"website": null}   -> Some(None)
// {"website": "x"}    -> Some(Some("x"))
```
]

#figure(kind: image, supplement: "Figure", placement: auto,
  caption: [Four field codecs against the three JSON states, with the schema each publishes. Requiredness lives in the object; nullability lives in the value's schema.],
  fig-three-states()) <three-states>

== Members nobody asked for

A decoder can ignore an unknown member, strip it, preserve it, or refuse the document (@unknown). serde ignores unknown fields unless a container denies them;#cw("serdecont") Pydantic ignores them by default and can forbid or keep them;#cw("pydconf") Ecto's changeset `cast` ignores every parameter not explicitly permitted;#cw("ecto") Zod strips them by default;#cw("zodapi") Protocol Buffers preserve them through parsing and re-serialization.#cw("protobuf") JSON Blueprint's records refuse. A typo in a client, or a member added by a newer peer, is reported instead of silently dropped; the price, taken up in the last chapter, is that adding a member needs coordination.

#fig(fig-unknown(), caption: [Four policies for a member nobody asked for. Ignoring and stripping let a misspelt `nmae` pass unnoticed; preserving carries it to the next hop; refusing tells the sender.]) <unknown>

== Spelling a sum type

JSON has no sum type, so every library invents an envelope. serde offers four representations, externally tagged by default;#cw("serdeenum") Aeson's default is an object with `tag` and `contents` members.#cw("aeson") JSON Blueprint fixes one closed form, `{"tag": …, "value": …}`, with the `value` member absent for a variant without payload (@envelopes). The envelope is closed like a record, and the published schema is an object with `oneOf` over variants whose `tag` is a `const`; since tags differ, at most one variant can match.#cw("design", "jscore") In Gleam, the function that maps each value to its variant is an exhaustive `case`, so adding a constructor without adding a variant is a compile error.#cw("readme")

#fig(fig-envelopes(), caption: [The same two variants in four envelopes. JSON Blueprint's form is serde's adjacently tagged shape with fixed member names.]) <envelopes>

// ═════════════════════════════════════════════════════════════
= Schemas and Runtime Contracts
// ═════════════════════════════════════════════════════════════

#opening[A schema is a promise other programs can check without running yours. Codecs publish schemas easily; reading them back is harder, because a schema may arrive only at run time, from a tool server or a peer, with no Gleam type to parse into. This chapter covers JSON Schema's model, the idea of loading only a finite profile of it, and how a runtime contract keeps "parse, don't validate" alive when there is no static type.]

== JSON Schema in brief

JSON Schema was first submitted as an Internet-Draft by Kris Zyp in 2009.#cw("zyp") Its 2020-12 draft splits the language into _vocabularies_, sets of keywords with defined meanings that together form a dialect.#cw("jscore") The distinction that matters most is between assertions, which make a document valid or invalid, and annotations, which only attach information such as `title`, `description` or `examples`. In 2020-12 even `format` is an annotation unless a validator opts into asserting it.#cw("jsval") Two defaults matter for a strict reader: an omitted `additionalProperties` allows any extra member, and an omitted `required` requires nothing. A schema object is open unless it says otherwise.#cw("jscore", "jsval")

Codec libraries increasingly emit this dialect. Zod's `z.toJSONSchema()` and Pydantic's `model_json_schema()` target 2020-12 by default,#cw("zodjs", "pydjs") and MCP assumes 2020-12 for tool schemas without a declared dialect.#cw("mcp") JSON Blueprint renders every record as a closed object with `additionalProperties: false`, so the published schema says what the decoder does.#cw("design")

== Refuse, don't drop

A general validator must implement references, dynamic scopes, a regular-expression dialect and format semantics. JSON Blueprint does not attempt this. Its loader accepts the _finite profile_ its own codecs describe (closed objects, lists, pairs, nullable values, inclusive numeric bounds, string enums, tagged unions and any value) and refuses everything else at the first unsupported feature, with a path to it.#cw("adr1") It separates a _malformed_ schema, one with a wrong keyword type, from an _unsupported_ one, a valid schema that uses a form outside the profile (@load).

#fig(fig-load(), caption: [Loading a schema document. Every keyword at every node is an annotation, a profile keyword, a malformed value, or a form outside the profile; only the first two let loading continue.]) <load>

The principle is that no constraint is silently discarded to accept a remote schema.#cw("design") Annotations are accepted and ignored, because they constrain nothing, which lets schemas emitted by Pydantic, Zod and tool servers load. `format` is still refused although 2020-12 treats it as an annotation by default, because its author expects it to be enforced; ignoring it would drop that expectation without notice.#cw("adr21") The library is explicit that this is not general JSON Schema conformance; its evidence is a comparison against an independent 2020-12 validator over a fixed corpus.#cw("oracle")

#keyidea(title: "Refuse, don't drop")[A loader that ignores keywords it does not understand accepts more schemas and enforces fewer of them, and nobody is told which. A finite profile enforces everything it accepts and names the first thing it cannot.]

== Evidence instead of a Boolean

When a schema arrives at run time, validation cannot return a typed record. JSON Blueprint returns the next best thing: a _witness_, an opaque value pairing the validated JSON with the schema that accepted it, which only successful validation can construct and which cannot be edited afterwards.#cw("design") It is King's argument transplanted to run time: where no static type can carry the knowledge, an opaque value can.#cw("king")

#codefile("checking tool arguments against a schema received at run time")[
```rust
use remote <- result.try(
  contract.parse(schema_text, limits)
  |> result.map_error(contract.describe_load_error),
)
use parsed <- result.try(
  value.parse(arguments, limits)
  |> result.map_error(value.describe_parse_error),
)
// Ok(witness), or a path and reason such as
// $["limit"]: integer outside range 1 to 10
contract.validate(remote, parsed)
|> result.map_error(contract.describe_validation_error)
```
]

A witness becomes typed data through a codec, which reads the accepted JSON and applies its own rules: `codec.decode(input_codec, contract.value(witness))`. The codec does not trust the contract. A witness accepted for bounds 1 to 10 is still refused by a codec that declares 1 to 5, when the value is 7.#cw("adr30") When both sides must agree in full, `contract.same_schema` compares the two contracts once. Two schemas are the same when they are equal after normalization: properties, labels and variants sorted, descriptions removed, while requiredness, bounds and tuple positions stay significant.#cw("adr6") Because it compares structure and not identity, a contract rebuilt from the same document in another process is the same.

#fig(fig-witness(), caption: [From text to a typed value through a runtime contract. The contract proves that the JSON fits the schema received at run time; the codec then reads it by its own rules and gives the typed value.]) <witness>

The ecosystem uses this for tool calling. The oversight repository's `tool_hub` application wraps each tool it discovers on a remote server in a codec built from the tool's announced input schema, so arguments a model produces are validated against what the server declared before they are sent.#cw("toolhub") Acceptance still proves only what it says: a witness does not show that a native type can hold a number, that a custom codec behaves, or that a model provider will accept the schema.#cw("adr6", "design")

// ═════════════════════════════════════════════════════════════
= Living with a Strict Format
// ═════════════════════════════════════════════════════════════

#opening[A strict format is easy to trust and harder to change. This chapter works out what changes cost under closed records, sets that beside the evolution rules of schema-first binary formats, and closes with practical notes on operating codecs in a running system.]

== Two directions of compatibility

A change is _backward compatible_ when new readers can read old data and _forward compatible_ when old readers can read new data. Schema-first binary formats settled these questions by tolerating what a reader does not know. Protocol Buffers identify fields by number, forbid reusing a deleted number, and preserve unknown fields;#cw("protobuf") Avro resolves a writer's schema against a reader's, ignoring fields only the writer has and filling fields only the reader has from defaults.#cw("avro")

Under closed records, unknown members, labels and tags are refusals, so most additions are backward compatible and forward incompatible (@evolution). The operational rule is an ordering: readers move first. Deploy readers that understand a new member, label or variant everywhere, then let writers emit it. JSON Blueprint records tolerant policies, such as accepting unknown optional fields, as open design questions; for now the strict defaults hold.#cw("design")

#figure(kind: image, supplement: "Figure", placement: auto,
  caption: [The compatibility of common changes under closed records, enums and unions. Update every reader before any writer emits the new form.],
  fig-evolution()) <evolution>

Moving an existing format follows the same discipline. When JSON Blueprint replaced its older decoders, unions changed envelope and unknown members began to be refused; its migration guide advises capturing fixtures of every form in circulation, including missing, null and extra members, and converting stored data or writing an explicit reader for the old form before switching writers.#cw("migration")

== Operating codecs

Three practices recur in production. First, keep the default admission bounds on anything that crosses a trust boundary and raise only the bound a known-large document needs; a byte limit at a proxy does not bound depth. Second, treat diagnostics as data: a refusal carries a path and a reason, and the library's own messages leave out input values, so they can be logged and returned to clients without leaking a request.#cw("design")

Third, remember that on the BEAM a codec is a value that may be sent between processes, for example inside an agent's tool definition. A process copy does not preserve sharing: a term referenced from several places is copied once per reference.#cw("effguide") A codec made of many closures that each capture the same child can therefore copy far larger than it sits in memory. JSON Blueprint's combinators are built so that each input is held once, and for fixed shapes that are hot or travel, it can generate specialized codec source at build time instead; its guide describes when each fits.#cw("practice")

#keyidea(title: "Evolution under strictness")[A closed format makes optional fields, enum labels and union variants backward compatible and forward incompatible. A required field is neither: old data lacks it, so adding one needs converted data or another explicit migration step. Move readers before writers, keep fixtures of every form in circulation, and convert stored data explicitly rather than teaching a reader to accept two dialects forever.]

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Conclusion]
// ═════════════════════════════════════════════════════════════

#opening[A JSON boundary should decide once, record the decision in a value, and describe what it decided in a form other programs can check. Each idea in this booklet keeps one of those promises.]

Parsing at the boundary keeps the decision in a type. A bidirectional codec keeps encoding, decoding and description in one definition, in a line of work that runs from picklers through lenses to monadic biparsers; its records bind fields by name through readers, so the shape is the same for every document and the schema needs no input. Exact numbers keep the sender's value and separate wire acceptance from native conversion. Strict admission refuses repeated keys and bounds depth as well as bytes. Optionality and nullability are asked separately, records and unions are closed, and schemas are loaded only within a finite profile that refuses rather than drops. Where no static type exists, a witness carries the evidence instead.

The costs are real and visible: forward-incompatible additions, a schema language far narrower than JSON Schema, and refusals where other libraries would guess. What strictness buys is that every one of those costs is paid at the boundary, in a refusal with a path, rather than later, in a reader that guessed differently.

#ornament()

// ═════════════════════════════════════════════════════════════
#heading(numbering: none)[Works Cited]
// ═════════════════════════════════════════════════════════════

#{
  set par(justify: false, first-line-indent: 0pt, leading: 0.48em)
  set text(size: 8.6pt)
  for (i, (key, title, source, url)) in works.enumerate() {
    block(above: 0.72em, below: 0pt, breakable: false, grid(columns: (1.8em, 1fr), column-gutter: 0.4em,
      align(right, text(font: sans-semi, size: 6.2pt, fill: gold, baseline: -0.6pt, str(i + 1))),
      [
        #text(style: "italic")[#title] #h(0.2em) #text(font: sans, size: 6.2pt, fill: slate, upper(source))\
        #link(url, text(font: mono, size: 5.4pt, fill: navy.lighten(15%), url))
      ],
    ))
  }
}
