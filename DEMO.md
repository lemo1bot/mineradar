# MineRadar demo video plan (~2 minutes)

Recorded after the Onyx testnet deploy. Screen-record the browser +
terminal; voiceover in the author's own voice. Upload UNLISTED to the
Lem On YouTube channel and link it in the DoraHacks BUIDL submission.

## Shot list

| Time | Shot | What to say / show |
|---|---|---|
| 0:00–0:15 | Title card + realm page | "MineRadar is an on-chain registry of newly launched PoW mining projects, on Gno.land." Show the gnoweb page with the two seeded launches. |
| 0:15–0:40 | The problem (30s) | New PoW coins launch every day; miners find them in scattered ANN threads and chats. MineRadar puts the launch list on chain, verified from primary sources. |
| 0:40–1:05 | Add + verify (terminal) | Run `gnokey maketx call ... AddLaunch` for a real new coin, then `VerifyLaunch`. Show the tx hashes landing. |
| 1:05–1:30 | Read paths (browser) | Refresh the realm page: new launch appears newest-first with ✅. Open `/verified`, `/algo/sha256`, and a `/1` detail page. |
| 1:30–1:50 | Tests (terminal) | `gno test . -v` — 11/11 pass. Mention the admin check: a non-admin add is rejected on chain. |
| 1:50–2:00 | Outro | Realm path + repo link on screen. "Built for Gnome Tavern, Dec 2026." |

## Local rehearsal (no testnet needed)

`scripts/demo-local.sh` boots a local `gnodev` devnet, deploys the realm at
its real path, adds two launches, verifies one, and prints the gnoweb URL —
the same shots as above, on `http://127.0.0.1:8888`.

## Seed launches for the video (real, already verified from primary sources)

Use coins the author has already verified for the mining channel — e.g. a
recent launch from the PoW tracker with its announcement link as SourceURL.
Do NOT invent launches: every entry shown must have a real primary source.

## Local devnet evidence (2026-12-06, recorded during development)

- Realm deployed at its real path on local `gnodev` (chain `dev`);
  gnoweb rendered "MineRadar — All launches".
- `AddLaunch` ExampleCoin (SHA256): tx `8ilff49WxRWn40jF2kZhN2z1dQHfBqHb5a/Wn17I2Q0=`
- `AddLaunch` SecondCoin (RandomX): tx `k56sjqLPjtJ9VfxIMVtnIt0LfXy4CZ29GNJ0Q/QqZDc=`
- `VerifyLaunch` id 1: tx `um9Fkzp5qNBhIkImI4NUYlT5Y5gsb+du/Hcg1kGuw2I=`
- After the txs: `Count() == 2`, `VerifiedCount() == 1`,
  `ListByAlgo("sha256")` returned exactly the verified ExampleCoin entry
  with `AddedBy` = the deployer address.
- Non-admin `AddLaunch` (key `mineradar-user`) rejected on chain:
  `mineradar: only the admin can do that`; `Count()` stayed 2.
- gnoweb rendered both launches with the correct ✅ / ⏳ marks.
