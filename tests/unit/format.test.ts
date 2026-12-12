import { describe, expect, it } from "vitest";
import { formatCurrency, formatQuantity } from "@/lib/format";
import { cn } from "@/lib/utils";

describe("formatCurrency (es-MX / MXN)", () => {
  it("formats pesos with thousands separators and two decimals", () => {
    expect(formatCurrency(1234.5)).toMatch(/1,234\.50/);
    expect(formatCurrency(1234.5)).toContain("$");
  });

  it("formats zero", () => {
    expect(formatCurrency(0)).toMatch(/0\.00/);
  });
});

describe("formatQuantity", () => {
  it("keeps up to three decimals and drops trailing zeros", () => {
    expect(formatQuantity(1.5)).toBe("1.5");
    expect(formatQuantity(2)).toBe("2");
    expect(formatQuantity(0.125)).toBe("0.125");
  });

  it("rounds beyond three decimals", () => {
    expect(formatQuantity(1.23456)).toBe("1.235");
  });
});

describe("cn", () => {
  it("merges conflicting Tailwind classes, keeping the last", () => {
    expect(cn("px-2", "px-4")).toBe("px-4");
  });

  it("ignores falsy values", () => {
    expect(cn("a", false, null, undefined, "b")).toBe("a b");
  });
});
