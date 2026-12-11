# Browser tests

[Playwright](https://playwright.dev) tests that drive Metamaps in Chromium, against a real local stack: Rails, the Node realtime server and a delayed_job worker. Every test is recorded, so you can watch it afterwards.

## Running

```sh
cd e2e
npm install
npx playwright install chromium
./run.sh                                   # everything
./run.sh tests/06-realtime-editing.spec.js # one file
E2E_SLOWMO=0 ./run.sh                      # full speed (default slows actions to 250ms so videos are watchable)
```

`run.sh` does four things:
1. Builds a separate database, `metamaps_e2e_development` (schema, `db/seeds.rb`, then `e2e/seed.rb`).
2. Starts Rails on **:3100**, realtime on **:5101**, and a job worker.
3. Runs the tests.
4. Stops the servers.

It never touches your normal dev database or anything on :3000/:5001. The database is reset to the seed before every test, in about a second, so tests are independent.

It needs the same setup as local development (rbenv Ruby, Postgres, Node via nvm with the app's `.nvmrc` version, and `npm install` / `npm run build` done in the repo root), plus Node 18+ for Playwright itself.

## Watching

```sh
npx playwright show-report
```

For each test, the report shows:
- **a video per user:** two-user tests have one per person, e.g. `video (user)` and `video (alice)`. Each video has a coloured cursor dot (Playwright doesn't record the real pointer) and a caption bar showing who is doing what.
- **a trace:** a step-by-step timeline with screenshots before and after each action, network requests and console output.
- **any page errors** each user's browser threw.

## How the tests check the map

The map is drawn on a `<canvas>`, so there's no page markup to inspect for topics. The helpers in `fixtures.js` read `window.Metamaps` instead (`DataModel.Topics`, node positions via `Util.coordsToPixels`), and some checks query the e2e database directly. To click a topic, the tests ask the app where it's drawn.

## The tests

| # | File | Covers |
|---|---|---|
| 0 | `00-smoke` | log in, open a map |
| 1 | `01-sign-up` | sign up with an invite code; bad code refused |
| 2 | `02-create-map` | new map; rename, describe, make private; shows in My maps |
| 3 | `03-add-topics` | double-click to add topics; kept after reload |
| 4 | `04-connect-topics` | alt-drag to connect topics |
| 5 | `05-edit-remove-delete` | move, rename, remove (Ctrl+M / Delete), delete (Ctrl+D) |
| 6 | `06-realtime-editing` | two people: add, move, rename and remove all appear for the other |
| 7 | `07-presence-and-chat` | live chat (7a); live drag preview (7b) and who's-here list (7c) are `fixme` |
| 8 | `08-permissions` | non-collaborator, collaborator, logged out, private maps |
| 9 | `09-access-requests` | request access, approve and decline from notifications; button itself (9b) is `fixme` |
| 10 | `10-import-export` | paste CSV to import; export CSV and JSON |
| 11 | `11-filters` | filter by metacode, mapper and connection type; NONE/ALL; filters don't change data and reset on reload |
| 12 | `12-hide` | Ctrl+H hides a topic and its connections for you only, until reload; works without edit rights |
| 13 | `13-fork-map` | "Save To New Map" copies only the topics that pass the filters; the copy is yours and remembers its source |
| 14 | `14-topic-page` | topic page shows connected topics; private topics: sign in (logged out), home page (stranger), visible (owner) |
| 15 | `15-search` | search topics, maps and mappers and open results; private topics hidden from others; "add to map" (15b) is `fixme` |

Tests marked `fixme` are written to the behaviour we'd expect and are skipped until the app bug they document is fixed. See the comment above each one.
