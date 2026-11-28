# Write one concept booklet per library

<a id="adr-0047"></a>

Recorded on 2026-11-28.

## Decision

Every library in the README's table has one booklet under `booklets/<slug>/`,
published beside the course as `booklets/<slug>.pdf`
([ADR 0045](0045-publish-booklets-as-pdfs-beside-the-course.md#adr-0045)).

A library booklet explains the technology behind the library, not its
implementation:

- the concepts, abstractions and algorithms it rests on, with their history
  and the standards and papers that define them;
- the use cases they serve and how systems like it are deployed;
- how other ecosystems solve the same problem;
- the ideas the library adds, explained as ideas.

Internal mechanics, option lists and design-review findings stay in the
library's own repository. A booklet runs to about 20–30 pages, with 8–14
figures, and shows at most a few short snippets of the public API.

Facts about the world carry numbered sources, preferring specifications,
RFCs, papers and official documentation. Facts about the library are checked
against its source and cite its README, design or ADRs by GitHub URL. The
course module that teaches a library links its booklet from a "Further
reading" shelf.

## Rationale and consequences

The course shows what each library does in a few minutes of interaction; a
reader who wants to know why the library is shaped that way needs the
concepts underneath: leases and fencing, sagas and compensation, PKCE,
server-sent events, Model-View-Update. A first draft of each booklet followed
the libraries' design layers closely and ran to 45–58 pages of mechanism; it
explained the code rather than the technology, and went stale with every
change to it. Writing about concepts keeps a booklet true across releases.

A booklet is a snapshot: it names the library version it was checked against,
and a change that alters a concept a booklet explains updates that booklet.
