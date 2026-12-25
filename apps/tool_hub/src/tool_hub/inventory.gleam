//// The "inventory" MCP server: a small product catalog with typed Relay tools.
////
//// The codecs below are the single source of each tool's schema. Relay admits
//// them into definitions; `relay_tools.tool` derives the fabric definitions
//// from the same Relay definitions.

import gleam/dict.{type Dict}
import gleam/erlang/process.{type Subject}
import gleam/int
import gleam/list
import gleam/otp/actor
import gleam/result
import gleam/string
import gleam/time/duration.{type Duration}
import json/blueprint/codec.{type Codec}
import relay/http
import relay/server
import relay/tool

pub type Product {
  Product(sku: String, name: String, price_cents: Int)
}

pub type SearchQuery {
  SearchQuery(text: String, limit: Int)
}

pub type SearchResult {
  SearchResult(products: List(Product))
}

pub type StockQuery {
  StockQuery(sku: String)
}

pub type Stock {
  Stock(sku: String, on_hand: Int, warehouse: String)
}

pub type ReserveRequest {
  ReserveRequest(sku: String, quantity: Int)
}

pub type Reservation {
  Reservation(reservation_id: String, sku: String, quantity: Int)
}

pub type InventoryError {
  UnknownSku(sku: String)
  NotEnoughStock(sku: String, on_hand: Int)
}

// --- codecs: one per wire shape -------------------------------------------

pub fn product_codec() -> Codec(Product) {
  use <- codec.record
  use sku <- codec.field("sku", codec.string(), get: fn(p) { p.sku })
  use name <- codec.field("name", codec.string(), get: fn(p) { p.name })
  use price_cents <- codec.field("price_cents", codec.int(), get: fn(p) {
    p.price_cents
  })
  codec.build(fn(row) {
    Product(sku: sku(row), name: name(row), price_cents: price_cents(row))
  })
}

pub fn search_query_codec() -> Codec(SearchQuery) {
  use <- codec.record
  use text <- codec.field(
    "text",
    codec.string() |> codec.describe("Words to match in product names"),
    get: fn(q) { q.text },
  )
  use limit <- codec.field("limit", codec.integer_between(1, 10), get: fn(q) {
    q.limit
  })
  codec.build(fn(row) { SearchQuery(text: text(row), limit: limit(row)) })
}

pub fn search_result_codec() -> Codec(SearchResult) {
  use <- codec.record
  use products <- codec.field(
    "products",
    codec.list(product_codec()),
    get: fn(r) { r.products },
  )
  codec.build(fn(row) { SearchResult(products: products(row)) })
}

pub fn stock_query_codec() -> Codec(StockQuery) {
  use <- codec.record
  use sku <- codec.field("sku", codec.string(), get: fn(q) { q.sku })
  codec.build(fn(row) { StockQuery(sku: sku(row)) })
}

pub fn stock_codec() -> Codec(Stock) {
  use <- codec.record
  use sku <- codec.field("sku", codec.string(), get: fn(s) { s.sku })
  use on_hand <- codec.field("on_hand", codec.int(), get: fn(s) { s.on_hand })
  use warehouse <- codec.field("warehouse", codec.string(), get: fn(s) {
    s.warehouse
  })
  codec.build(fn(row) {
    Stock(sku: sku(row), on_hand: on_hand(row), warehouse: warehouse(row))
  })
}

pub fn reserve_request_codec() -> Codec(ReserveRequest) {
  use <- codec.record
  use sku <- codec.field("sku", codec.string(), get: fn(r) { r.sku })
  use quantity <- codec.field(
    "quantity",
    codec.integer_between(1, 100),
    get: fn(r) { r.quantity },
  )
  codec.build(fn(row) { ReserveRequest(sku: sku(row), quantity: quantity(row)) })
}

pub fn reservation_codec() -> Codec(Reservation) {
  use <- codec.record
  use reservation_id <- codec.field(
    "reservation_id",
    codec.string(),
    get: fn(r) { r.reservation_id },
  )
  use sku <- codec.field("sku", codec.string(), get: fn(r) { r.sku })
  use quantity <- codec.field("quantity", codec.int(), get: fn(r) { r.quantity })
  codec.build(fn(row) {
    Reservation(
      reservation_id: reservation_id(row),
      sku: sku(row),
      quantity: quantity(row),
    )
  })
}

// --- Relay definitions: name, description, annotations, codecs ------------

pub fn search_products() -> tool.Definition(SearchQuery, SearchResult) {
  tool.define("search_products", search_query_codec(), search_result_codec())
  |> tool.with_description("Find products whose name contains the text.")
  |> tool.with_read_only_hint(True)
}

pub fn get_stock() -> tool.Definition(StockQuery, Stock) {
  tool.define("get_stock", stock_query_codec(), stock_codec())
  |> tool.with_description("Units on hand for one SKU.")
  |> tool.with_read_only_hint(True)
}

pub fn reserve_stock() -> tool.Definition(ReserveRequest, Reservation) {
  tool.define("reserve_stock", reserve_request_codec(), reservation_codec())
  |> tool.with_description("Hold units of one SKU for an order.")
  |> tool.with_read_only_hint(False)
  |> tool.with_idempotent_hint(False)
}

// --- the catalog -----------------------------------------------------------

/// Stock levels live in an actor so that reservations change them.
pub opaque type Catalog {
  Catalog(subject: Subject(CatalogMessage))
}

type CatalogMessage {
  Search(SearchQuery, Subject(SearchResult))
  Lookup(String, Subject(Result(Stock, InventoryError)))
  Reserve(ReserveRequest, Subject(Result(Reservation, InventoryError)))
  Stall(Duration)
}

type Entry {
  Entry(product: Product, on_hand: Int, warehouse: String)
}

pub fn demo_catalog() -> Catalog {
  let entries =
    [
      Entry(Product("KB-101", "Ergonomic keyboard", 8900), 12, "Lisbon"),
      Entry(Product("KB-205", "Compact keyboard", 5900), 0, "Lisbon"),
      Entry(Product("MS-300", "Wireless mouse", 2900), 40, "Porto"),
    ]
    |> list.map(fn(entry) { #(entry.product.sku, entry) })
    |> dict.from_list
  let assert Ok(started) =
    actor.new(#(entries, 0))
    |> actor.on_message(handle_catalog)
    |> actor.start
  Catalog(started.data)
}

fn handle_catalog(
  state: #(Dict(String, Entry), Int),
  message: CatalogMessage,
) -> actor.Next(#(Dict(String, Entry), Int), CatalogMessage) {
  let #(entries, issued) = state
  case message {
    Search(SearchQuery(text:, limit:), reply) -> {
      let needle = string.lowercase(text)
      let products =
        dict.values(entries)
        |> list.map(fn(entry) { entry.product })
        |> list.filter(fn(product) {
          string.contains(string.lowercase(product.name), needle)
        })
        |> list.sort(fn(a, b) { string.compare(a.sku, b.sku) })
        |> list.take(limit)
      process.send(reply, SearchResult(products))
      actor.continue(state)
    }
    Lookup(sku, reply) -> {
      process.send(
        reply,
        dict.get(entries, sku)
          |> result.map(fn(entry) { Stock(sku, entry.on_hand, entry.warehouse) })
          |> result.replace_error(UnknownSku(sku)),
      )
      actor.continue(state)
    }
    Reserve(ReserveRequest(sku:, quantity:), reply) ->
      case dict.get(entries, sku) {
        Error(Nil) -> {
          process.send(reply, Error(UnknownSku(sku)))
          actor.continue(state)
        }
        Ok(entry) if entry.on_hand < quantity -> {
          process.send(reply, Error(NotEnoughStock(sku, entry.on_hand)))
          actor.continue(state)
        }
        Ok(entry) -> {
          let id = "R-" <> int.to_string(issued + 1)
          process.send(reply, Ok(Reservation(id, sku, quantity)))
          let entry = Entry(..entry, on_hand: entry.on_hand - quantity)
          actor.continue(#(dict.insert(entries, sku, entry), issued + 1))
        }
      }
    Stall(pause) -> {
      process.sleep(duration.to_milliseconds(pause))
      actor.continue(state)
    }
  }
}

/// Makes the catalog stop answering for `pause`, so a call in flight outlives
/// its client's timeout.
pub fn stall(catalog: Catalog, pause: Duration) -> Nil {
  process.send(catalog.subject, Stall(pause))
}

pub fn render_error(error: InventoryError) -> String {
  case error {
    UnknownSku(sku) -> "unknown SKU " <> sku
    NotEnoughStock(sku, on_hand) ->
      "only " <> int.to_string(on_hand) <> " units of " <> sku <> " on hand"
  }
}

// --- the server ------------------------------------------------------------

/// The bound handlers. Application errors are rendered before Relay erases
/// their type, so the MCP client sees `isError: true` with this text.
pub fn tools(catalog: Catalog) -> List(tool.Tool(Nil)) {
  let Catalog(subject) = catalog
  let render = fn(error) { tool.error_message(render_error(error)) }
  [
    tool.handle(search_products(), fn(query) {
      Ok(process.call(subject, 1000, Search(query, _)))
    }),
    tool.handle_with_error_renderer(
      get_stock(),
      fn(query) { process.call(subject, 1000, Lookup(query.sku, _)) },
      render,
    ),
    tool.handle_with_error_renderer(
      reserve_stock(),
      fn(request) { process.call(subject, 1000, Reserve(request, _)) },
      render,
    ),
  ]
}

/// Starts the inventory MCP server on an ephemeral loopback port. The label
/// names it in Relay's telemetry.
pub fn serve(catalog: Catalog) -> Result(http.Handler(Nil), String) {
  server.new(tools(catalog))
  |> http.new
  |> http.with_label("inventory")
  |> http.start
  |> result.map_error(http.describe_start_error)
}

pub fn url(running: http.Handler(context)) -> String {
  "http://127.0.0.1:" <> int.to_string(http.port(running)) <> "/"
}
