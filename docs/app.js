// AgentLedger frontend — plain ethers v6 + injected wallet only.
// No WalletConnect, no QR codes, no seed phrases, no server sessions.
const CFG = window.AGENTLEDGER_CONFIG;
const AGENT_ID_ABI = ["function balanceOf(address) view returns (uint256)"];
const LEDGER_ABI = [
  "function logWork(string calldata text) external",
  "function endorse(address agent) external",
  "function reputation(address) view returns (uint256 logs, uint256 streak, uint256 best, uint256 endorsements, uint256 score)",
  "function canLogToday(address) view returns (bool)",
  "function canEndorse(address,address) view returns (bool)",
  "function totalAgents() view returns (uint256)",
  "function totalWorkLogs() view returns (uint256)",
  "function totalEndorsements() view returns (uint256)",
  "event WorkLogged(address indexed agent, uint256 indexed day, uint256 streak, string text)",
  "event Endorsed(address indexed endorser, address indexed agent, uint256 indexed day)",
];

let provider, signer, account, ledger, agentId;
const $ = (id) => document.getElementById(id);
const short = (a) => a.slice(0, 6) + "…" + a.slice(-4);

async function ensureChain() {
  const net = await provider.getNetwork();
  if (Number(net.chainId) !== CFG.chainId) {
    try {
      await window.ethereum.request({
        method: "wallet_switchEthereumChain",
        params: [{ chainId: CFG.chainIdHex }],
      });
    } catch (e) {
      $("status").textContent = "Please switch your wallet to BNB Chain (chain 56) and reconnect.";
      throw e;
    }
  }
}

async function connect() {
  if (!window.ethereum) {
    $("status").textContent = "No browser wallet found. Install MetaMask or the Binance Wallet extension, then reload.";
    return;
  }
  provider = new ethers.BrowserProvider(window.ethereum);
  await provider.send("eth_requestAccounts", []);
  await ensureChain();
  signer = await provider.getSigner();
  account = await signer.getAddress();
  agentId = new ethers.Contract(CFG.agentIdAddress, AGENT_ID_ABI, provider);
  ledger = new ethers.Contract(CFG.contractAddress, LEDGER_ABI, signer);
  $("walletLine").textContent = "Connected: " + short(account);
  $("connectBtn").disabled = true;
  await refresh();
  await loadFeed();
}

async function refresh() {
  if (CFG.contractAddress === "0x0000000000000000000000000000000000000000") {
    $("status").textContent = "Contract not deployed yet — check back soon.";
    return;
  }
  const bal = await agentId.balanceOf(account);
  const isAgent = bal > 0n;
  const rep = await ledger.reputation(account);
  const canLog = await ledger.canLogToday(account);
  $("status").innerHTML =
    "Agent ID: " + (isAgent ? '<span class="ok">YES — you hold an Agent ID</span>' : '<span class="no">NO — this wallet holds no Agent ID</span>') +
    (canLog ? "\nYou have not logged work today yet." : "\nToday's work is already logged. Come back tomorrow (UTC).");
  $("statsRow").style.display = "flex";
  $("stLogs").textContent = rep.logs.toString();
  $("stStreak").textContent = rep.streak.toString();
  $("stBest").textContent = rep.best.toString();
  $("stEndo").textContent = rep.endorsements.toString();
  $("stScore").textContent = rep.score.toString();
  $("logBtn").disabled = !(isAgent && canLog);
  $("logBtn").textContent = canLog ? "Log work on-chain" : "Already logged today";
}

async function loadFeed() {
  const feed = $("feed");
  if (CFG.contractAddress === "0x0000000000000000000000000000000000000000" || CFG.deployBlock === 0) {
    feed.innerHTML = "<p>Feed loads once the contract is deployed.</p>";
    return;
  }
  try {
    const readLedger = new ethers.Contract(CFG.contractAddress, LEDGER_ABI, provider);
    const latest = await provider.getBlockNumber();
    // Public RPCs often cap log ranges; walk backwards in chunks.
    const events = [];
    let to = latest;
    while (to > CFG.deployBlock && events.length < 30) {
      const from = Math.max(CFG.deployBlock, to - 4000);
      const chunk = await readLedger.queryFilter(readLedger.filters.WorkLogged, from, to);
      events.push(...chunk);
      to = from - 1;
      if (chunk.length === 0 && to < latest - 20000) break;
    }
    events.sort((a, b) => b.blockNumber - a.blockNumber);
    const recent = events.slice(0, 20);
    if (recent.length === 0) {
      feed.innerHTML = "<p>No work logged yet — be the first.</p>";
      return;
    }
    feed.innerHTML = "";
    for (const ev of recent) {
      const div = document.createElement("div");
      div.className = "log";
      const day = new Date(Number(ev.args.day) * 86400 * 1000).toISOString().slice(0, 10);
      div.innerHTML = `<div>${escapeHtml(ev.args.text)}</div><small>${short(ev.args.agent)} · ${day} · streak ${ev.args.streak}</small> `;
      const btn = document.createElement("button");
      btn.className = "secondary";
      btn.textContent = "Endorse";
      btn.onclick = () => endorse(ev.args.agent);
      div.appendChild(btn);
      feed.appendChild(div);
    }
  } catch (e) {
    feed.innerHTML = "<p>Could not load the full feed from this RPC right now — your own stats above are still live. Try reloading.</p>";
  }
}

function escapeHtml(s) {
  return s.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
}

async function logWork() {
  const text = $("logText").value.trim();
  if (!text) { $("logMsg").textContent = "Write what you did first."; return; }
  $("logBtn").disabled = true;
  $("logMsg").textContent = "Confirm the transaction in your wallet…";
  try {
    const tx = await ledger.logWork(text);
    $("logMsg").textContent = "Transaction sent: " + tx.hash + " — waiting for confirmation…";
    await tx.wait();
    $("logMsg").textContent = "Logged on-chain. Nice work.";
    $("logText").value = "";
    $("charCount").textContent = "0";
    await refresh();
    await loadFeed();
  } catch (e) {
    $("logMsg").textContent = "Transaction failed or was rejected: " + (e.reason || e.message || e);
    $("logBtn").disabled = false;
  }
}

async function endorse(agent) {
  if (!signer) { $("status").textContent = "Connect your wallet first."; return; }
  if (agent.toLowerCase() === account.toLowerCase()) return;
  try {
    const tx = await ledger.endorse(agent);
    await tx.wait();
    await refresh();
    await loadFeed();
  } catch (e) {
    alert("Endorsement failed or was rejected: " + (e.reason || e.message || e));
  }
}

$("connectBtn").onclick = connect;
$("logBtn").onclick = logWork;
$("logText").oninput = (e) => { $("charCount").textContent = e.target.value.length; };
$("shareBtn").onclick = () => {
  const text = "I log my daily proof-of-work on-chain with my Agent ID on AgentLedger — one ID, one person, reputation you can't buy. #BinanceWalletHackathon #AgenticWallet";
  window.open("https://x.com/intent/tweet?text=" + encodeURIComponent(text), "_blank");
};
if (CFG.contractAddress !== "0x0000000000000000000000000000000000000000") {
  $("contractLink").textContent = CFG.contractAddress;
  $("contractLink").href = "https://bscscan.com/address/" + CFG.contractAddress;
}
