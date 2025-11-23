
import { describe, expect, it } from "vitest";
import { Cl, ClarityType, cvToValue } from "@stacks/transactions";

const accounts = simnet.getAccounts();
const address1 = accounts.get("wallet_1")!;
const deployer = accounts.get("deployer")!; // Contract owner
const contractName = "Recycling-Incentive-Contract";
const BLOCKS_PER_DAY = 10;

function unwrapCv(cv: any): any {
  if (!cv || typeof cv !== "object") return cv;

  if (cv.type === ClarityType.UInt || cv.type === ClarityType.Int) {
    return BigInt(cv.value);
  }

  if (cv.type === ClarityType.BoolTrue) return true;
  if (cv.type === ClarityType.BoolFalse) return false;

  if (cv.type === ClarityType.Tuple) {
    const out: any = {};
    for (const key of Object.keys(cv.data)) {
      out[key] = unwrapCv(cv.data[key]);
    }
    return out;
  }

  if (cv.type === ClarityType.OptionalNone) {
    return null;
  }

  if (cv.type === ClarityType.OptionalSome) {
    return unwrapCv(cv.value);
  }

  if (cv.type === ClarityType.List && Array.isArray(cv.list)) {
    return cv.list.map(unwrapCv);
  }

  return cvToValue(cv);
}

function getOk(result: any) {
  expect(result.type).toBe(ClarityType.ResponseOk);
  return unwrapCv(result.value);
}

function getErr(result: any) {
  expect(result.type).toBe(ClarityType.ResponseErr);
  return unwrapCv(result.value);
}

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
    getOk(result);
  });

  it("record-streak initializes for first call and returns current-streak = 1", () => {
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    const { result } = simnet.callPublicFn(contractName, "record-streak", [], address1);
    const resultData = getOk(result) as any;
    expect(resultData["current-streak"]).toBe(1n);
    expect(resultData["best-streak"]).toBe(1n);
    expect(resultData["total-days"]).toBe(1n);
  });

  it("record-streak prevents double record on same day", () => {
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    const firstCall = simnet.callPublicFn(contractName, "record-streak", [], address1);
    const firstData = getOk(firstCall.result) as any;
    expect(firstData).toEqual({
      day: 0n,
      "current-streak": 1n,
      "best-streak": 1n,
      "total-days": 1n,
    });

    const secondCall = simnet.callPublicFn(contractName, "record-streak", [], address1);
    const errorCode = getErr(secondCall.result) as bigint;
    expect(errorCode).toBe(4001n);
  });

  it("advancing to next day increments streak to 2", () => {
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    simnet.callPublicFn(contractName, "record-streak", [], address1);
    simnet.mineEmptyBlocks(BLOCKS_PER_DAY);
    const { result } = simnet.callPublicFn(contractName, "record-streak", [], address1);
    const data = getOk(result) as any;
    expect(data).toEqual({
      day: 1n,
      "current-streak": 2n,
      "best-streak": 2n,
      "total-days": 2n,
    });
  });

  it("skipping a day resets current-streak to 1 but preserves best-streak", () => {
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    simnet.callPublicFn(contractName, "record-streak", [], address1);
    simnet.mineEmptyBlocks(BLOCKS_PER_DAY);
    simnet.callPublicFn(contractName, "record-streak", [], address1);
    simnet.mineEmptyBlocks(BLOCKS_PER_DAY * 2);
    const { result } = simnet.callPublicFn(contractName, "record-streak", [], address1);
    const data = getOk(result) as any;
    expect(data).toEqual({
      day: 3n,
      "current-streak": 1n,
      "best-streak": 2n,
      "total-days": 3n,
    });
  });

  it("claim-streak-bonus works after valid record-streak", () => {
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    const initialStats = simnet.callReadOnlyFn(contractName, "get-user-stats", [
      Cl.standardPrincipal(address1),
    ], address1);
    const initialBalance = (getOk(initialStats.result) as any).balance;

    simnet.callPublicFn(contractName, "record-streak", [], address1);

    const claimResult = simnet.callPublicFn(contractName, "claim-streak-bonus", [], address1);
    const claimedAmount = getOk(claimResult.result) as bigint;
    expect(claimedAmount).toBe(1n);

    const newStats = simnet.callReadOnlyFn(contractName, "get-user-stats", [
      Cl.standardPrincipal(address1),
    ], address1);
    const newBalance = (getOk(newStats.result) as any).balance;
    expect(newBalance).toBe(initialBalance + 1n);
  });

  it("second claim same day fails with ERR-STREAK-ALREADY-CLAIMED", () => {
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    simnet.callPublicFn(contractName, "record-streak", [], address1);
    simnet.callPublicFn(contractName, "claim-streak-bonus", [], address1);

    const secondClaim = simnet.callPublicFn(contractName, "claim-streak-bonus", [], address1);
    const errorCode = getErr(secondClaim.result) as bigint;
    expect(errorCode).toBe(4002n);
  });

  it("builds up multi-day streak and respects tiered bonus schedule", () => {
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    let lastStreak = 0n;
    for (let day = 0; day < 7; day++) {
      if (day > 0) {
        simnet.mineEmptyBlocks(BLOCKS_PER_DAY);
      }
      const recordResult = simnet.callPublicFn(contractName, "record-streak", [], address1);
      const recordData = getOk(recordResult.result) as any;
      const streak = recordData["current-streak"] as bigint;

      if (day === 0) {
        expect(streak).toBe(1n);
      } else {
        const growsOrResets = streak === lastStreak + 1n || streak === 1n;
        expect(growsOrResets).toBe(true);
      }

      const claimResult = simnet.callPublicFn(contractName, "claim-streak-bonus", [], address1);
      const claimedAmount = getOk(claimResult.result) as bigint;
      let expectedBonus: bigint;
      if (streak <= 2n) {
        expectedBonus = 1n;
      } else if (streak <= 6n) {
        expectedBonus = 3n;
      } else if (streak <= 13n) {
        expectedBonus = 7n;
      } else if (streak <= 29n) {
        expectedBonus = 15n;
      } else {
        expectedBonus = 50n;
      }
      expect(claimedAmount).toBe(expectedBonus);

      lastStreak = streak;
    }
  });

  it("read-only helpers return correct values", () => {
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);

    const dayIndex = simnet.callReadOnlyFn(contractName, "current-day-index", [], address1);
    expect(dayIndex.result).toBeUint(0n);

    const initialStreak = simnet.callReadOnlyFn(contractName, "get-streak", [
      Cl.standardPrincipal(address1),
    ], address1);
    expect(initialStreak.result.type).toBe(ClarityType.OptionalNone);

    simnet.callPublicFn(contractName, "record-streak", [], address1);

    const afterStreak = simnet.callReadOnlyFn(contractName, "get-streak", [
      Cl.standardPrincipal(address1),
    ], address1);
    expect(afterStreak.result.type).toBe(ClarityType.OptionalSome);
    const streakTuple = unwrapCv(afterStreak.result) as any;
    expect(streakTuple).toEqual({
      "last-day": 0n,
      "current-streak": 1n,
      "best-streak": 1n,
      "total-days": 1n,
    });

    const streakStats = simnet.callReadOnlyFn(contractName, "get-streak-stats", [
      Cl.standardPrincipal(address1),
    ], address1);
    const statsResult = getOk(streakStats.result) as any;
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
      const result = simnet.callReadOnlyFn(contractName, "compute-streak-bonus", [
        Cl.uint(streak),
      ], address1);
      expect(result.result).toBeUint(expected);
    });
  });
});
