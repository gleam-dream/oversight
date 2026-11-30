import gleam/list
import gleam/string
import lustre/element
import pages/agents
import pages/durable_work
import pages/field_guide
import pages/foundations
import pages/outside_world
import site/booklets
import site/context
import site/motion
import site/progress

fn ctx() {
  context.new(motion.On, progress.empty())
}

fn links_all(page: String, shelf: List(booklets.Booklet)) -> Bool {
  list.all(shelf, fn(b) { string.contains(page, booklets.pdf(b)) })
}

pub fn each_library_booklet_is_linked_from_the_module_that_teaches_it_test() {
  let foundations =
    foundations.view(foundations.init(), ctx()) |> element.to_string
  assert links_all(foundations, [
    booklets.sinal,
    booklets.json_blueprint,
    booklets.http_gun,
  ])
  let outside =
    outside_world.view(outside_world.init(), ctx()) |> element.to_string
  assert links_all(outside, [
    booklets.llm_wire,
    booklets.relay,
    booklets.hellhound,
    booklets.correio,
  ])
  let durable =
    durable_work.view(durable_work.init(), ctx()) |> element.to_string
  assert links_all(durable, [booklets.grind, booklets.saga])
  let agents = agents.view(agents.init(), ctx()) |> element.to_string
  assert links_all(agents, [booklets.fabric, booklets.decisions])
}

pub fn the_field_guide_lists_every_booklet_test() {
  let guide = field_guide.view(field_guide.init(), ctx()) |> element.to_string
  assert list.length(booklets.all) == 13
  assert links_all(guide, booklets.all)
}
