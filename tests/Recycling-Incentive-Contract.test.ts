
import { describe, expect, it } from "vitest";

const accounts = simnet.getAccounts();
const address1 = accounts.get("wallet_1")!;
const deployer = accounts.get("deployer")!; // Contract owner
const contractName = "Recycling-Incentive-Contract";
const BLOCKS_PER_DAY = 10;

/*
  The test below is an example. To learn more, read the testing documentation here:
  https://docs.hiro.so/stacks/clarinet-js-sdk
*/

describe("example tests", () => {
  it("ensures simnet is well initialised", () => {
    expect(simnet.blockHeight).toBeDefined();
  });

  // it("shows an example", () => {
  //   const { result } = simnet.callReadOnlyFn("counter", "get-counter", [], address1);
  //   expect(result).toBeUint(0);
  // });
});

describe("Streaks Feature", () => {
  it("initializes contract properly", () => {
    const { result } = simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    expect(result).toBeOk();
  });

  it("record-streak initializes for first call and returns current-streak = 1", () => {
    // Initialize contract first
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    
    const { result } = simnet.callPublicFn(contractName, "record-streak", [], address1);
    expect(result).toBeOk();
    const resultData = result.expectOk();
    expect(resultData["current-streak"]).toBe(1n);
    expect(resultData["best-streak"]).toBe(1n);
    expect(resultData["total-days"]).toBe(1n);
  });

  it("record-streak prevents double record on same day", () => {
    // Initialize contract first
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    
    // First call should succeed
    const firstCall = simnet.callPublicFn(contractName, "record-streak", [], address1);
    expect(firstCall.result).toBeOk({
      day: 0n,
      "current-streak": 1n,
      "best-streak": 1n,
      "total-days": 1n,
    });

    // Second call on same day should fail
    const secondCall = simnet.callPublicFn(contractName, "record-streak", [], address1);
    expect(secondCall.result).toBeErr(4001n); // ERR-STREAK-ALREADY-RECORDED
  });

  it("advancing to next day increments streak to 2", () => {
    // Initialize contract first
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    
    // First streak record
    simnet.callPublicFn(contractName, "record-streak", [], address1);

    // Mine BLOCKS_PER_DAY empty blocks to advance to next day
    simnet.mineEmptyBlocks(BLOCKS_PER_DAY);

    // Record streak on next day
    const { result } = simnet.callPublicFn(contractName, "record-streak", [], address1);
    expect(result).toBeOk({
      day: 1n, // Next day
      "current-streak": 2n,
      "best-streak": 2n,
      "total-days": 2n,
    });
  });

  it("skipping a day resets current-streak to 1 but preserves best-streak", () => {
    // Initialize contract first
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    
    // First streak record
    simnet.callPublicFn(contractName, "record-streak", [], address1);

    // Advance to next day and record
    simnet.mineEmptyBlocks(BLOCKS_PER_DAY);
    simnet.callPublicFn(contractName, "record-streak", [], address1);

    // Skip one day (mine 2 * BLOCKS_PER_DAY)
    simnet.mineEmptyBlocks(BLOCKS_PER_DAY * 2);

    // Record streak after skipping a day
    const { result } = simnet.callPublicFn(contractName, "record-streak", [], address1);
    expect(result).toBeOk({
      day: 3n, // Day after skip
      "current-streak": 1n, // Reset to 1
      "best-streak": 2n,   // Preserved
      "total-days": 3n,    // Still incremented
    });
  });

  it("claim-streak-bonus works after valid record-streak", () => {
    // Initialize contract first
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    
    // Get initial balance
    const initialStats = simnet.callReadOnlyFn(contractName, "get-user-stats", [`'${address1}`], address1);
    const initialBalance = initialStats.result.expectOk().balance;

    // Record streak
    simnet.callPublicFn(contractName, "record-streak", [], address1);

    // Claim bonus
    const claimResult = simnet.callPublicFn(contractName, "claim-streak-bonus", [], address1);
    expect(claimResult.result).toBeOk(1n); // Should return amount for 1-day streak

    // Verify balance increased
    const newStats = simnet.callReadOnlyFn(contractName, "get-user-stats", [`'${address1}`], address1);
    const newBalance = newStats.result.expectOk().balance;
    expect(newBalance).toBe(initialBalance + 1n);
  });

  it("second claim same day fails with ERR-STREAK-ALREADY-CLAIMED", () => {
    // Initialize contract first
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    
    // Record streak and claim bonus
    simnet.callPublicFn(contractName, "record-streak", [], address1);
    simnet.callPublicFn(contractName, "claim-streak-bonus", [], address1);

    // Second claim should fail
    const secondClaim = simnet.callPublicFn(contractName, "claim-streak-bonus", [], address1);
    expect(secondClaim.result).toBeErr(4002n); // ERR-STREAK-ALREADY-CLAIMED
  });

  it("builds up 7-day streak and verifies tiered bonus system", () => {
    // Initialize contract first
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    
    // Build up streaks over 7 days
    for (let day = 0; day < 7; day++) {
      if (day > 0) {
        simnet.mineEmptyBlocks(BLOCKS_PER_DAY);
      }
      
      const recordResult = simnet.callPublicFn(contractName, "record-streak", [], address1);
      expect(recordResult.result.expectOk()["current-streak"]).toBe(BigInt(day + 1));
      
      const claimResult = simnet.callPublicFn(contractName, "claim-streak-bonus", [], address1);
      
      // Verify bonus matches tiered system
      if (day < 2) { // days 1-2
        expect(claimResult.result).toBeOk(1n);
      } else if (day < 6) { // days 3-6  
        expect(claimResult.result).toBeOk(3n);
      } else { // day 7
        expect(claimResult.result).toBeOk(7n);
      }
    }
  });

  it("read-only helpers return correct values", () => {
    // Initialize contract first
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    
    // Test current-day-index
    const dayIndex = simnet.callReadOnlyFn(contractName, "current-day-index", [], address1);
    expect(dayIndex.result).toBeUint(0n); // Initial day

    // Test get-streak before any records
    const initialStreak = simnet.callReadOnlyFn(contractName, "get-streak", [`'${address1}`], address1);
    expect(initialStreak.result).toBeNone();

    // Record a streak
    simnet.callPublicFn(contractName, "record-streak", [], address1);

    // Test get-streak after record
    const afterStreak = simnet.callReadOnlyFn(contractName, "get-streak", [`'${address1}`], address1);
    expect(afterStreak.result).toBeSome({
      "last-day": 0n,
      "current-streak": 1n,
      "best-streak": 1n,
      "total-days": 1n,
    });

    // Test get-streak-stats
    const streakStats = simnet.callReadOnlyFn(contractName, "get-streak-stats", [`'${address1}`], address1);
    const statsResult = streakStats.result.expectOk();
    expect(statsResult["current-day"]).toBe(0n);
    expect(statsResult["potential-bonus"]).toBe(1n);
    expect(statsResult["last-claimed-day"]).toBe(0n);
  });

  it("compute-streak-bonus matches tiered schedule", () => {
    // Test all tiers
    const testCases = [
      { streak: 1n, expected: 1n },   // 1-2 days: 1 unit
      { streak: 2n, expected: 1n },
      { streak: 3n, expected: 3n },   // 3-6 days: 3 units
      { streak: 6n, expected: 3n },
      { streak: 7n, expected: 7n },   // 7-13 days: 7 units
      { streak: 13n, expected: 7n },
      { streak: 14n, expected: 15n }, // 14-29 days: 15 units
      { streak: 29n, expected: 15n },
      { streak: 30n, expected: 50n }, // 30+ days: 50 units
      { streak: 100n, expected: 50n },
    ];

    testCases.forEach(({ streak, expected }) => {
      const result = simnet.callReadOnlyFn(contractName, "compute-streak-bonus", [`u${streak}`], address1);
      expect(result.result).toBeUint(expected);
    });
  });
});
