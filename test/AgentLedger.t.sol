// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "forge-std/Test.sol";
import "../src/AgentLedger.sol";

/// @notice Minimal stand-in for the real Agent ID contract (only used in tests).
contract MockAgentID {
    mapping(address => uint256) public balances;

    function setBalance(address account, uint256 amount) external {
        balances[account] = amount;
    }

    function balanceOf(address account) external view returns (uint256) {
        return balances[account];
    }
}

contract AgentLedgerTest is Test {
    AgentLedger public ledger;
    MockAgentID public mock;

    address public alice = address(0xA11CE);
    address public bob = address(0xB0B);
    address public stranger = address(0x57A);

    function setUp() public {
        // Realistic timestamp: Foundry defaults to 1, where today() == 0 and
        // lastLogDay's default 0 would falsely read as "already logged".
        vm.warp(1795737600); // 2026-11-28 00:00 UTC
        mock = new MockAgentID();
        // Deploy the ledger, then point its Agent ID check at the mock by
        // deploying via a factory trick: the ledger hardcodes the real
        // Agent ID address, so tests etch the mock over that address.
        ledger = new AgentLedger();
        vm.etch(address(ledger.AGENT_ID()), address(mock).code);
        MockAgentID(address(ledger.AGENT_ID())).setBalance(alice, 1);
        MockAgentID(address(ledger.AGENT_ID())).setBalance(bob, 1);
        // stranger holds no Agent ID.
    }

    function testHolderCanLog() public {
        vm.prank(alice);
        ledger.logWork("Shipped the AgentLedger contract");
        assertEq(ledger.totalLogs(alice), 1);
        assertEq(ledger.currentStreak(alice), 1);
        assertEq(ledger.totalAgents(), 1);
        assertEq(ledger.latestLog(alice), "Shipped the AgentLedger contract");
    }

    function testStrangerCannotLog() public {
        vm.prank(stranger);
        vm.expectRevert(AgentLedger.NotAgentIDHolder.selector);
        ledger.logWork("I should not be here");
    }

    function testEmptyLogRejected() public {
        vm.prank(alice);
        vm.expectRevert(AgentLedger.EmptyLog.selector);
        ledger.logWork("");
    }

    function testLongLogRejected() public {
        string memory longText = new string(141);
        vm.prank(alice);
        vm.expectRevert(AgentLedger.LogTooLong.selector);
        ledger.logWork(longText);
    }

    function testDoubleLogSameDayRejected() public {
        vm.prank(alice);
        ledger.logWork("Day one");
        vm.prank(alice);
        vm.expectRevert(AgentLedger.AlreadyLoggedToday.selector);
        ledger.logWork("Day one again");
    }

    function testStreakGrowsNextDay() public {
        vm.prank(alice);
        ledger.logWork("Day one");
        vm.warp(block.timestamp + 1 days);
        vm.prank(alice);
        ledger.logWork("Day two");
        assertEq(ledger.currentStreak(alice), 2);
        assertEq(ledger.bestStreak(alice), 2);
    }

    function testMissedDayResetsStreak() public {
        vm.prank(alice);
        ledger.logWork("Day one");
        vm.warp(block.timestamp + 3 days);
        vm.prank(alice);
        ledger.logWork("Day four");
        assertEq(ledger.currentStreak(alice), 1);
        assertEq(ledger.bestStreak(alice), 1);
        assertEq(ledger.totalLogs(alice), 2);
    }

    function testEndorseFlow() public {
        vm.prank(alice);
        ledger.logWork("Built something");
        vm.prank(bob);
        ledger.logWork("Reviewed something");
        vm.prank(bob);
        ledger.endorse(alice);
        assertEq(ledger.endorsementsReceived(alice), 1);
        assertEq(ledger.endorsementsGiven(bob), 1);
        (uint256 logs, uint256 streak, uint256 best, uint256 endo, uint256 score) =
            ledger.reputation(alice);
        assertEq(logs, 1);
        assertEq(streak, 1);
        assertEq(best, 1);
        assertEq(endo, 1);
        assertEq(score, 4); // 1 log + 3 * 1 endorsement
    }

    function testSelfEndorseRejected() public {
        vm.prank(alice);
        ledger.logWork("Built something");
        vm.prank(alice);
        vm.expectRevert(AgentLedger.CannotEndorseSelf.selector);
        ledger.endorse(alice);
    }

    function testEndorseAgentWithNoWorkRejected() public {
        vm.prank(bob);
        vm.expectRevert(AgentLedger.AgentHasNoWork.selector);
        ledger.endorse(alice);
    }

    function testDoubleEndorseSameDayRejected() public {
        vm.prank(alice);
        ledger.logWork("Built something");
        vm.prank(bob);
        ledger.endorse(alice);
        vm.prank(bob);
        vm.expectRevert(AgentLedger.AlreadyEndorsedToday.selector);
        ledger.endorse(alice);
    }

    function testStrangerCannotEndorse() public {
        vm.prank(alice);
        ledger.logWork("Built something");
        vm.prank(stranger);
        vm.expectRevert(AgentLedger.NotAgentIDHolder.selector);
        ledger.endorse(alice);
    }

    function testEndorseAgainNextDay() public {
        vm.prank(alice);
        ledger.logWork("Built something");
        vm.prank(bob);
        ledger.endorse(alice);
        vm.warp(block.timestamp + 1 days);
        vm.prank(bob);
        ledger.endorse(alice);
        assertEq(ledger.endorsementsReceived(alice), 2);
    }

    function testViews() public {
        assertTrue(ledger.isAgent(alice));
        assertFalse(ledger.isAgent(stranger));
        assertTrue(ledger.canLogToday(alice));
        vm.prank(alice);
        ledger.logWork("Built something");
        assertFalse(ledger.canLogToday(alice));
        assertTrue(ledger.canEndorse(bob, alice));
        assertFalse(ledger.canEndorse(alice, alice));
    }
}
