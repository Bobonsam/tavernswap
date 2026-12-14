# TavernSwap

Launch a token, open a market, swap — a constant-product AMM built as native Gno realms on the Gno.land Onyx testnet.

## What it does

- **LaunchToken** — anyone launches a GRC20 token in one call; the initial supply is minted to the launcher and the token is registered in the on-chain registry.
- **CreatePool** — open a full-range constant-product pool for any two registered tokens.
- **Swap** — 30 bps fee stays in the pool for liquidity providers; quotes are computed on-chain with 128-bit mulDiv math.
- **Add / Remove Liquidity** — proportional deposits, LP shares tracked per provider.

## Live on Onyx testnet (chain-id `onyx-1`)

- Math package: `gno.land/p/g1jqw5dtqln50xvf9jcmz6y2hhnn4tgelvjtgs4y/tavernmath`
- Factory realm: `gno.land/r/g1jqw5dtqln50xvf9jcmz6y2hhnn4tgelvjtgs4y/tavern/factory`
- AMM realm: `gno.land/r/g1jqw5dtqln50xvf9jcmz6y2hhnn4tgelvjtgs4y/tavern/amm`
  (realm address `g1x5a8t5ng8z69tf6eq4r98uk48s3u26kwg56j3r`)
- Deployer: `g1jqw5dtqln50xvf9jcmz6y2hhnn4tgelvjtgs4y`

Proven end to end on chain (12 Dec 2026): MEAD and ALE launched, a
1,000,000 MEAD / 2,000,000 ALE pool created, and a 10,000 MEAD swap returned
exactly the on-chain quote of 19,743 ALE. Final reserves (1,010,000,
1,980,257) match the local test math.

## Architecture

- `tavernmath/` — pure math package: mulDiv, amount-out with fee, quotes, LP share accounting.
- `factory/` — token launch + GRC20 registry integration + transfer/approve wrappers.
- `amm/` — pools, liquidity and swaps over registered GRC20 tokens; reserves are stored state.

## Tests

9/9 passing with `gno test`: tavernmath 4/4, factory 2/2, amm 3/3.

## Roadmap

- LP token per pool (GRC20), fee tiers, and a web frontend with wallet connect.
