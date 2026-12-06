# MineRadar — an on-chain registry of newly launched PoW mining projects

Built for the **Gnome Tavern Hackathon** (Gno.land, DoraHacks, Dec 2026) on the
**Onyx testnet** (chain `onyx-1`).

> **Live deployment:** `gno.land/r/g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693/mineradar`
> (Onyx testnet) — browse it at
> `https://latest.testnets.gno.land/r/g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693/mineradar`
> *(deployment pending faucet funding — see Status below)*

## What it is

MineRadar is a Gno.land realm that tracks **newly launched proof-of-work
mining projects** — the coins miners actually want to find in their first
days: coin name and ticker, consensus algorithm, genesis/launch date, block
reward, mining-software and pool links, and a link to the primary source
(announcement, repo or docs). Each entry is marked **✅ verified** only after
the admin has checked it against that primary source, or **⏳ unverified**
until then.

It is the on-chain companion to a CPU/GPU mining channel: instead of a
spreadsheet or a chat message that goes stale, the launch list lives on
chain, is readable by anyone with no wallet, and every rule is readable Gno
that anyone can audit.

No separate frontend, no backend server: the registry *is* the `Render()`
page, and every rule is enforced on chain.

## Realm API

| Function | Who | What |
|---|---|---|
| `AddLaunch(name, ticker, algo, genesisDate, blockReward, softwareURL, poolURL, sourceURL) int` | admin | Record a launch, returns its id. Validates: ticker ≤ 12 chars (stored upper-case), algo stored lower-case, `genesisDate` must be `YYYY-MM-DD`, URLs must be `http(s)://`, `sourceURL` required. |
| `VerifyLaunch(id)` | admin | Mark a launch verified from its primary source. |
| `UnverifyLaunch(id)` | admin | Clear the verified mark. |
| `RemoveLaunch(id)` | admin | Delete a launch. |
| `TransferAdmin(newAdmin)` | admin | Hand administration to another address. |
| `GetLaunch(id) (Launch, bool)` | anyone | One launch by id. |
| `ListLaunches() []Launch` | anyone | Every launch, newest first. |
| `ListByAlgo(algo) []Launch` | anyone | Launches for one algorithm (case-insensitive), newest first. |
| `ListVerified() []Launch` | anyone | Verified launches only, newest first. |
| `Count() int` / `VerifiedCount() int` | anyone | Totals. |
| `Admin() address` | anyone | The admin address. |
| `Render(path)` | gnoweb | The board page: `/` all launches, `/verified`, `/algo/<algo>`, `/<id>` detail. |

Admin-only writes are enforced with `cur.Previous()` (direct caller
identity, per `docs/resources/gno-interrealm.md`) — a realm calling on the
admin's behalf cannot pass the check. Render output escapes all
user-supplied strings, so a crafted launch name or URL cannot inject links,
headers or HTML into the page (see `docs/resources/gno-security-guide.md`).

## Try it (Onyx testnet, once deployed)

Get test GNOT from the faucet: https://faucet.gno.land/ (Onyx Faucet,
100 GNOT per claim, hCaptcha protected). Then, with `gnokey`:

```sh
# Add a launch (as the admin key)
gnokey maketx call -pkgpath "gno.land/r/g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693/mineradar" \
  -func AddLaunch -args "ExampleCoin" -args "EXC" -args "SHA256" -args "2026-12-05" \
  -args "50 EXC" -args "https://example.com/miner" -args "https://example.com/pool" \
  -args "https://example.com/ann" \
  -gas-fee 100000ugnot -gas-wanted 10000000 \
  -broadcast -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 \
  mineradar-deployer

# Verify it
gnokey maketx call -pkgpath "gno.land/r/g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693/mineradar" \
  -func VerifyLaunch -args 1 \
  -gas-fee 100000ugnot -gas-wanted 10000000 \
  -broadcast -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 \
  mineradar-deployer
```

Read-only calls need no key:

```sh
gnokey query vm/qeval -remote "https://rpc.onyx.testnets.gno.land:443" \
  -data "gno.land/r/g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693/mineradar.Render(\"\")"
```

## Develop

Toolchain: Gno v1.8.0 (`gno`, `gnokey`, `gnodev`) — see
https://docs.gno.land/builders/getting-started/ for install.

```sh
export GNOROOT=/path/to/gno-1.8.0   # checkout matching the toolchain version
cd mineradar
gno fmt -diff .     # format check
gno lint .          # lint
gno test . -v       # unit tests
```

Local devnet with hot reload (deploys the realm at its real path, admin =
the deployer key):

```sh
# from the repo root; see scripts/demo-local.sh for the full walkthrough
gnodev local -deploy-key mineradar-deployer \
  -add-account g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693=100000000000ugnot \
  --extra-root .
# open http://127.0.0.1:8888/r/g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693/mineradar
```

Deploy to Onyx testnet: `scripts/deploy-testnet.sh` (needs a funded
`mineradar-deployer` key — fund it at https://faucet.gno.land/).

## Tests

`mineradar/mineradar_test.gno` — 11 unit tests, all passing (`gno test`):

- admin is set at deploy; fresh registry is empty
- add launches (fields, normalisation, ids, counts), validation rejects
  empty/bad dates, bad URLs, missing source, over-long tickers — without
  changing state
- non-admin add/verify/unverify/remove all abort; unknown ids abort
- verify/unverify flow and verified counts/listings
- newest-first ordering; algo filter (case-insensitive)
- Render: index, detail, verified-only, algo pages, missing id
- Render escapes a hostile launch name (no link/header injection)
- remove; admin transfer (old admin locked out, new admin works, zero
  address rejected)

Plus end-to-end validation on a local `gnodev` devnet (2026-12-06): the
realm deployed at its real path, two launches added and one verified by real
transactions, a non-admin add rejected on chain
(`mineradar: only the admin can do that`), `Count() == 2`,
`VerifiedCount() == 1`, and gnoweb rendered both entries with the right
marks. See `DEMO.md`.

## Status

- Realm written (~350 lines) + 11/11 tests passing (`gno test`), `gno fmt` /
  `gno lint` clean
- Proven end to end on a local `gnodev` devnet (deploy + transactions +
  render + admin rejection)
- Deploy to Onyx testnet — **blocked on faucet funding**: the deployer key
  `g1avh7m7zttl5g650v5s3gkw0znpem7kf4aak693` needs test GNOT and the faucet
  requires an hCaptcha solve in a browser
  (https://faucet.gno.land/, 100 GNOT per claim)
- Demo video — recorded after testnet deploy (see `DEMO.md` for the shot list)

## Third-party code

`gno.land/p/nt/uassert/v0`, `gno.land/p/nt/ufmt/v0` and
`gno.land/p/onbloc/diff/v0` are vendored under `gno.land/` for offline
testing (the test-only helpers `uassert.AbortsWithMessage` and its
dependencies). They are pristine copies from the Gno repository
(https://github.com/gnolang/gno, Apache-2.0), used only by the test file;
the realm itself imports only the Gno standard library. The `gnowork.toml`
at the repo root lets the toolchain resolve them locally.

## Disclosure

This entry was built with AI assistance (Muse, an AI agent) under the
direction of the submitter, and every line was reviewed and tested before
submission. The code, tests and deployment are original work for this
hackathon; the access-control and testing patterns follow the public Gno
documentation and examples (`docs/resources/gno-interrealm.md`,
`docs/resources/gno-security-guide.md`, `examples/gno.land/p/nt/ownable`).

## License

MIT — see `LICENSE`.
