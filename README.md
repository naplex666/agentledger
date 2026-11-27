# AgentLedger — on-chain proof-of-work & reputation for Agent ID holders

Built for the **Binance Agent ID Hackathon** (Binance Wallet × BNB Chain, 60,000 USDC prize pool, submissions until **9 Dec 2026 15:00 WIB**).

An Agent ID is non-transferable and one per person. That makes it the perfect
anchor for a work history that cannot be bought, sold, or faked with extra
wallets. AgentLedger turns that into the simplest useful reputation primitive
for Agent ID holders:

- **Log work** — any Agent ID holder writes one short daily log (≤140 chars)
  of what they actually built, shipped, or verified. One log per UTC day.
  Streaks reward showing up every day.
- **Endorse** — any Agent ID holder can endorse another agent's work, once per
  target per day. No self-endorsement.
- **Reputation, readable on-chain** — `reputation(address)` returns
  logs, streak, best streak, endorsements, and a score
  (**score = logs + 3 × endorsements**; endorsements weigh more because each
  one required another human to act). Any other dApp can read it.

No owner, no admin, no fees, no custody, no token. The deployer has no special
powers after deployment.

## How Agent ID is used

1. **Access control** — `logWork()` and `endorse()` both require
   `AgentID.balanceOf(msg.sender) > 0`, checked against the official Agent ID
   contract on BNB Chain:
   `0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F` (SPACE ID, ERC-721,
   non-transferable).
2. **Identity** — logs and endorsements are bound to the holder's address.
   Agent ID is never used to "look up other people's wallets by name": no
   name resolution exists anywhere in this project; only addresses that
   already logged work appear in the feed.
3. **Sybil resistance** — one person holds at most one non-transferable Agent
   ID, so one person can only ever build one reputation here.

## Contract

- `src/AgentLedger.sol` (single file, Solidity 0.8.24, no imports).
- **Deployed address:** `0x0c11ef807f04b0aef78a09bd8c71de6cc0320398` (BNB Chain mainnet, block 136047346, deploy tx `0x493edf837e54db6377282b79ddc84ed406edb12edd8a5ee87acce16a7dde5dc0`, via CreateX).
- **Verification:** Sourcify exact match (creation + runtime bytecode), verified 27 Nov 2026 — https://sourcify.dev/server/v2/contract/56/0x0c11ef807f04b0aef78a09bd8c71de6cc0320398. BscScan verification status being confirmed on the explorer page.
- Owner permissions: **none exist**. There is nothing to document beyond that
  — the contract cannot mint, pause, freeze, tax, or withdraw anything.

## Gas (measured locally, BSC gas ~0.05 gwei)

| Action | Gas (forge) | Cost @ 0.05 gwei |
| --- | --- | --- |
| Deploy | ~1,000,000 (est.) | ~0.00005 BNB |
| logWork (first) | ~284,000 | ~0.000014 BNB |
| endorse | ~150,000 | ~0.000008 BNB |

## Tests

`forge test` — **14/14 pass** (`test/AgentLedger.t.sol`): holder can log,
stranger cannot, empty/overlong logs rejected, double-log same day rejected,
streak grows next day, missed day resets streak, endorse flow + reputation
math, self-endorse rejected, endorse of agent with no work rejected,
double-endorse same day rejected, stranger cannot endorse, endorse again next
day works, view functions.

`slither src/AgentLedger.sol` — only INFO findings, both intentional:
`timestamp` (UTC-day gating is the core mechanic) and `incorrect-equality`
(`balanceOf(...) == 0`).

## Frontend

`docs/` — static HTML + plain JS, no build step. Ethers v6 via CDN.
Connect an injected browser wallet → switch to BNB Chain (56) → check Agent
ID → log work / endorse. Hosted free on GitHub Pages from this repo.

- Website: **https://naplex666.github.io/agentledger/** (live once Pages is enabled)

The page never asks for a seed phrase, private key, API secret, or pairing
code. Every transaction is confirmed by the user in their own wallet. No QR
codes anywhere.

## Submission

Materials (contract address filled in after deploy):

- **Project name:** AgentLedger
- **Website:** https://naplex666.github.io/agentledger/
- **Contract address:** `0x0c11ef807f04b0aef78a09bd8c71de6cc0320398`
- **Agent ID usage:** Access control + sybil-resistant reputation. Only Agent
  ID holders can log work and endorse (checked on-chain via `balanceOf` on
  the official Agent ID contract); reputation is bound to the holder's
  non-transferable ID.
- **Reward receiving address:** the deployer's Binance Agentic Wallet
  `0xE1F0379D23542E54e387d28811490a9bD8b33772` (Agent ID `zec3on.ai`).

**Submission channel:** the official announcement says "Submit Project Now"
but publishes no form URL, email, or portal link for project submissions
(the only survey link published is for the X promotion campaign). The channel
is being verified live against the announcement page and @BinanceWallet /
@BNBCHAIN before the 9 Dec deadline.

## Red-lines compliance

- No web-based QR login, no pairing codes, no server-side sessions.
- No bypass of user transaction confirmation — every write is a normal wallet
  transaction the user confirms.
- No unauthorized transfers — the contract moves no funds at all (no payable
  functions).
- Contract open-source (this repo, MIT), no owner permissions to disclose
  (none exist).
- No "Binance"/"BNB" in the project name, token, or domain.
- No collection of seed phrases, private keys, API secrets, or pairing codes.
- No promised returns; no "passive income" language anywhere.
- No trading features, so no trading risk warning is required.
- Agent ID is not packaged as a wallet-lookup tool.

## Honest risks

- **The 30-address bar.** The Innovation Award requires the product to be
  live with at least **30 Agent ID addresses** interacting during the
  submission period; the Pioneer Award ranks on interacting Agent ID
  addresses. Logging is cheap (~$0.01), but reaching 30 distinct Agent ID
  holders needs real promotion — X, Binance Square, and the hackathon
  community are the channels. Without that, the project is eligible to
  submit but unlikely to place.
- **Submission channel unknown** (see above) — must be found before 9 Dec.
- **Deploy needs the `baw` sign-in** (user confirms a pairing code in the
  Binance App) and enough BNB for gas.
