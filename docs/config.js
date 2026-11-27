// AgentLedger frontend config — filled in after mainnet deploy.
window.AGENTLEDGER_CONFIG = {
  // BNB Chain mainnet (chain id 56).
  chainId: 56,
  chainIdHex: "0x38",
  // Official SPACE ID Agent ID contract (ERC-721, non-transferable).
  agentIdAddress: "0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F",
  // AgentLedger contract — set after deploy + BscScan verification.
  contractAddress: "0x0000000000000000000000000000000000000000",
  // Block the AgentLedger contract was deployed in — set after deploy.
  deployBlock: 0,
  bscRpc: "https://bsc-dataseed.binance.org",
};
