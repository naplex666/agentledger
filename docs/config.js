// AgentLedger frontend config — filled in after mainnet deploy.
window.AGENTLEDGER_CONFIG = {
  // BNB Chain mainnet (chain id 56).
  chainId: 56,
  chainIdHex: "0x38",
  // Official SPACE ID Agent ID contract (ERC-721, non-transferable).
  agentIdAddress: "0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F",
  // AgentLedger contract — set after deploy + BscScan verification.
  contractAddress: "0x0c11ef807f04b0aef78a09bd8c71de6cc0320398",
  // Block the AgentLedger contract was deployed in — set after deploy.
  deployBlock: 136047346,
  bscRpc: "https://bsc-dataseed.binance.org",
};
