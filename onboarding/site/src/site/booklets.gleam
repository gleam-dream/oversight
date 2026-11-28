//// The Typst booklets published beside the course. Each one is built from
//// `booklets/<slug>/` at the repository root (`nix build .#booklets`) into
//// the Pages site as `booklets/<slug>.pdf`.

import gleam/list
import lustre/attribute.{class}
import lustre/element.{type Element}
import lustre/element/html
import site/ui.{css}

pub type Booklet {
  Booklet(slug: String, title: String)
}

pub const resilience =
  Booklet(slug: "architecting-resilience", title: "Architecting Resilience")

pub const sinal = Booklet(slug: "sinal", title: "Observing Without Interfering")

pub const json_blueprint =
  Booklet(slug: "json-blueprint", title: "Parse Once, Describe Once")

pub const http_gun = Booklet(slug: "http-gun", title: "Owned Exchanges")

pub const llm_wire = Booklet(slug: "llm-wire", title: "The Model Call")

pub const relay = Booklet(slug: "relay", title: "Carrying Context")

pub const hellhound = Booklet(slug: "hellhound", title: "Keeping the Gate")

pub const correio = Booklet(slug: "correio", title: "The Honest Envelope")

pub const grind = Booklet(slug: "grind", title: "Durable Work")

pub const saga = Booklet(slug: "saga", title: "Settling Effects")

pub const fabric = Booklet(slug: "fabric", title: "Authority Outside the Model")

pub const decisions = Booklet(slug: "decisions", title: "Deciding Once")

pub const retrace = Booklet(slug: "retrace", title: "Replaying the Program")

/// Every booklet: the course's own first, then one per library in the
/// atlas's order.
pub const all = [
  resilience, sinal, json_blueprint, http_gun, llm_wire, relay, hellhound,
  correio, grind, saga, fabric, decisions, retrace,
]

/// The booklet's PDF, relative to the course.
pub fn pdf(booklet: Booklet) -> String {
  "booklets/" <> booklet.slug <> ".pdf"
}

/// A "Further reading" card: what the booklet adds to this module, and a
/// link to it.
pub fn card(booklet: Booklet, why: String) -> Element(msg) {
  html.div([class("card"), css("margin-top:32px;max-width:760px")], [
    html.div([class("k"), css("color:#5B5970")], [html.text("Further reading")]),
    html.h3([css("font-size:22px;margin:8px 0")], [html.text(booklet.title)]),
    html.p([class("muted")], [html.text(why)]),
    html.div([class("row"), css("gap:8px;margin-top:12px")], [
      ui.external(pdf(booklet), [class("pill")], [html.text("Read the PDF")]),
    ]),
  ])
}

/// A "Further reading" shelf for a module that teaches several libraries:
/// each library's booklet, named with the library it explains.
pub fn shelf(entries: List(#(String, Booklet)), why: String) -> Element(msg) {
  html.div([class("card"), css("margin-top:32px;max-width:760px")], [
    html.div([class("k"), css("color:#5B5970")], [html.text("Further reading")]),
    html.p([class("muted")], [html.text(why)]),
    html.div(
      [class("row"), css("gap:8px;margin-top:12px;flex-wrap:wrap")],
      list.map(entries, fn(entry) {
        let #(library, booklet) = entry
        ui.external(pdf(booklet), [class("pill")], [
          html.text(library <> ": " <> booklet.title),
        ])
      }),
    ),
  ])
}
