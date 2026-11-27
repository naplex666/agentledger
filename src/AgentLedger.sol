// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title AgentLedger — on-chain proof-of-work log & reputation for Binance Agent ID holders
/// @notice Built for the Binance Agent ID Hackathon (Binance Wallet x BNB Chain, 60,000 USDC).
/// @notice Every write requires holding a Binance Agent ID (.ai, non-transferable, one per person).
/// @notice No owner. No admin. No upgradeability. No fees. No custody. No token. No payable
/// functions. The deployer has no special powers after deployment. The contract cannot mint,
/// pause, freeze, tax, or withdraw anything — there is nothing to withdraw.
/// @notice Agent ID is NOT used to look up other people's wallets by name: names are never
/// resolved here. Only addresses that already logged work or were endorsed appear in events.
interface IAgentID {
    function balanceOf(address account) external view returns (uint256);
}

contract AgentLedger {
    /// @notice Official SPACE ID Agent ID contract on BNB Chain (ERC-721, non-transferable).
    address public constant AGENT_ID = 0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F;

    /// @notice Max length of a daily work log, in bytes. Short logs keep gas ~$0.003.
    uint256 public constant MAX_LOG_BYTES = 140;

    /// @notice One log per UTC day. Day number = block.timestamp / 1 days.
    uint256 public constant DAY = 1 days;

    /// @notice Total daily logs written by an agent.
    mapping(address => uint256) public totalLogs;
    /// @notice Current consecutive-day streak of an agent.
    mapping(address => uint256) public currentStreak;
    /// @notice Best streak ever reached by an agent.
    mapping(address => uint256) public bestStreak;
    /// @notice UTC day number of an agent's most recent log.
    mapping(address => uint256) public lastLogDay;
    /// @notice Endorsements received by an agent (from other Agent ID holders).
    mapping(address => uint256) public endorsementsReceived;
    /// @notice Endorsements given by an agent (total).
    mapping(address => uint256) public endorsementsGiven;
    /// @notice UTC day an endorser last endorsed a given agent (one per target per day).
    mapping(address => mapping(address => uint256)) public lastEndorsedDay;
    /// @notice Whether an address has ever logged work.
    mapping(address => bool) public hasLogged;
    /// @notice Latest work log text of an agent (readable without indexing events).
    mapping(address => string) public latestLog;

    /// @notice Number of distinct addresses that have ever logged work.
    uint256 public totalAgents;
    /// @notice Total logs written by everyone.
    uint256 public totalWorkLogs;
    /// @notice Total endorsements given by everyone.
    uint256 public totalEndorsements;

    event WorkLogged(address indexed agent, uint256 indexed day, uint256 streak, string text);
    event Endorsed(address indexed endorser, address indexed agent, uint256 indexed day);

    error NotAgentIDHolder();
    error EmptyLog();
    error LogTooLong();
    error AlreadyLoggedToday();
    error CannotEndorseSelf();
    error AgentHasNoWork();
    error AlreadyEndorsedToday();

    modifier onlyAgentIDHolder() {
        if (IAgentID(AGENT_ID).balanceOf(msg.sender) == 0) revert NotAgentIDHolder();
        _;
    }

    /// @notice Current UTC day number.
    function today() public view returns (uint256) {
        return block.timestamp / DAY;
    }

    /// @notice Whether an address holds an Agent ID.
    function isAgent(address account) external view returns (bool) {
        return IAgentID(AGENT_ID).balanceOf(account) > 0;
    }

    /// @notice Whether an agent can log work today.
    function canLogToday(address agent) external view returns (bool) {
        return lastLogDay[agent] != today();
    }

    /// @notice Whether `endorser` can endorse `agent` today.
    function canEndorse(address endorser, address agent) external view returns (bool) {
        if (endorser == agent) return false;
        if (!hasLogged[agent]) return false;
        return lastEndorsedDay[endorser][agent] != today();
    }

    /// @notice Reputation score: 1 point per daily log + 3 points per endorsement received.
    /// @notice Endorsements weigh more because each one required another human to act.
    function reputation(address agent)
        external
        view
        returns (
            uint256 logs,
            uint256 streak,
            uint256 best,
            uint256 endorsements,
            uint256 score
        )
    {
        logs = totalLogs[agent];
        streak = currentStreak[agent];
        best = bestStreak[agent];
        endorsements = endorsementsReceived[agent];
        score = logs + endorsements * 3;
    }

    /// @notice Log today's work. One log per UTC day. Text is 1-140 bytes.
    /// @notice Streak continues only if yesterday was also logged; a missed day resets it to 1.
    function logWork(string calldata text) external onlyAgentIDHolder {
        uint256 len = bytes(text).length;
        if (len == 0) revert EmptyLog();
        if (len > MAX_LOG_BYTES) revert LogTooLong();
        uint256 day = today();
        if (lastLogDay[msg.sender] == day) revert AlreadyLoggedToday();

        if (!hasLogged[msg.sender]) {
            hasLogged[msg.sender] = true;
            totalAgents += 1;
        }

        if (lastLogDay[msg.sender] == day - 1) {
            currentStreak[msg.sender] += 1;
        } else {
            currentStreak[msg.sender] = 1;
        }
        if (currentStreak[msg.sender] > bestStreak[msg.sender]) {
            bestStreak[msg.sender] = currentStreak[msg.sender];
        }

        lastLogDay[msg.sender] = day;
        totalLogs[msg.sender] += 1;
        totalWorkLogs += 1;
        latestLog[msg.sender] = text;

        emit WorkLogged(msg.sender, day, currentStreak[msg.sender], text);
    }

    /// @notice Endorse another agent's work. One endorsement per target per UTC day.
    /// @notice The target must have logged at least one day of work. No self-endorsement.
    function endorse(address agent) external onlyAgentIDHolder {
        if (agent == msg.sender) revert CannotEndorseSelf();
        if (!hasLogged[agent]) revert AgentHasNoWork();
        uint256 day = today();
        if (lastEndorsedDay[msg.sender][agent] == day) revert AlreadyEndorsedToday();

        lastEndorsedDay[msg.sender][agent] = day;
        endorsementsReceived[agent] += 1;
        endorsementsGiven[msg.sender] += 1;
        totalEndorsements += 1;

        emit Endorsed(msg.sender, agent, day);
    }
}
