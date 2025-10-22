import { describe, expect, it } from "vitest";

const accounts = simnet.getAccounts();
const address1 = accounts.get("wallet_1")!;
const deployer = accounts.get("deployer")!; // Contract owner
const contractName = "Recycling-Incentive-Contract";
const BLOCKS_PER_DAY = 10;

describe("Streaks Feature - Basic Tests", () => {
  it("contract initializes successfully", () => {
    const response = simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    expect(response.result).toBeOk();
  });

  it("can record first streak", () => {
    // Initialize first
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    
    // Record streak
    const response = simnet.callPublicFn(contractName, "record-streak", [], address1);
    expect(response.result).toBeOk();
    
    // Verify data structure
    const data = response.result.expectOk();
    expect(data["current-streak"]).toBe(1n);
  });

  it("prevents double recording same day", () => {
    // Initialize and record
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    simnet.callPublicFn(contractName, "record-streak", [], address1);
    
    // Try to record again same day - should fail
    const response = simnet.callPublicFn(contractName, "record-streak", [], address1);
    expect(response.result).toBeErr();
  });

  it("can claim streak bonus", () => {
    // Initialize and record
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    simnet.callPublicFn(contractName, "record-streak", [], address1);
    
    // Claim bonus
    const response = simnet.callPublicFn(contractName, "claim-streak-bonus", [], address1);
    expect(response.result).toBeOk();
    expect(response.result.expectOk()).toBe(1n); // 1-day streak bonus
  });

  it("compute-streak-bonus returns correct values", () => {
    const test1 = simnet.callReadOnlyFn(contractName, "compute-streak-bonus", ["u1"], address1);
    expect(test1.result).toBeUint(1n); // 1 day = 1 unit
    
    const test7 = simnet.callReadOnlyFn(contractName, "compute-streak-bonus", ["u7"], address1);
    expect(test7.result).toBeUint(7n); // 7 days = 7 units
    
    const test30 = simnet.callReadOnlyFn(contractName, "compute-streak-bonus", ["u30"], address1);
    expect(test30.result).toBeUint(50n); // 30+ days = 50 units
  });

  it("current-day-index works", () => {
    const response = simnet.callReadOnlyFn(contractName, "current-day-index", [], address1);
    expect(response.result).toBeUint();
  });
});
