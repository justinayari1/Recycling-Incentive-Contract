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

describe("Streaks Feature - Basic Tests", () => {
  it("contract initializes successfully", () => {
    const response = simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    getOk(response.result);
  });

  it("can record first streak", () => {
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    const response = simnet.callPublicFn(contractName, "record-streak", [], address1);
    const data = getOk(response.result) as any;
    expect(data["current-streak"]).toBe(1n);
  });

  it("prevents double recording same day", () => {
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    simnet.callPublicFn(contractName, "record-streak", [], address1);
    const response = simnet.callPublicFn(contractName, "record-streak", [], address1);
    const errorCode = getErr(response.result) as bigint;
    expect(errorCode).toBe(4001n);
  });

  it("can claim streak bonus", () => {
    simnet.callPublicFn(contractName, "initialize-contract", [], deployer);
    simnet.callPublicFn(contractName, "record-streak", [], address1);
    const response = simnet.callPublicFn(contractName, "claim-streak-bonus", [], address1);
    const claimedAmount = getOk(response.result) as bigint;
    expect(claimedAmount).toBe(1n);
  });

  it("compute-streak-bonus returns correct values", () => {
    const test1 = simnet.callReadOnlyFn(contractName, "compute-streak-bonus", [Cl.uint(1)], address1);
    expect(test1.result).toBeUint(1n);

    const test7 = simnet.callReadOnlyFn(contractName, "compute-streak-bonus", [Cl.uint(7)], address1);
    expect(test7.result).toBeUint(7n);

    const test30 = simnet.callReadOnlyFn(contractName, "compute-streak-bonus", [Cl.uint(30)], address1);
    expect(test30.result).toBeUint(50n);
  });

  it("current-day-index works", () => {
    const response = simnet.callReadOnlyFn(contractName, "current-day-index", [], address1);
    expect(response.result).toBeUint(0n);
  });
});
