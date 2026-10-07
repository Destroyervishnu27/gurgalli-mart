import {describe, expect, it} from "vitest";

import {buildKeywords, searchWords} from "../../src/lib/search";

describe("searchWords", () => {
  it("lower-cases and splits on anything that is not a letter or digit", () => {
    expect(searchWords("Whole-Wheat  ATTA (5kg)!")).toEqual([
      "whole",
      "wheat",
      "atta",
      "5kg",
    ]);
  });

  it("drops one-letter words and repeats", () => {
    expect(searchWords("a Tea & a tea")).toEqual(["tea"]);
  });

  it("keeps non-Latin letters", () => {
    expect(searchWords("आटा Atta")).toEqual(["आटा", "atta"]);
  });

  it("caps very long words at 15 characters", () => {
    expect(searchWords("supercalifragilisticexpialidocious")).toEqual([
      "supercalifragil",
    ]);
  });

  it("returns nothing for blank text", () => {
    expect(searchWords("  ")).toEqual([]);
    expect(searchWords("")).toEqual([]);
  });
});

describe("buildKeywords", () => {
  it("stores every prefix of two or more letters of every word", () => {
    expect(buildKeywords("Toor Dal")).toEqual([
      "da",
      "dal",
      "to",
      "too",
      "toor",
    ]);
  });

  it("makes a product findable by the start of any word in its name", () => {
    const keywords = buildKeywords("Whole Wheat Atta");
    for (const typed of ["at", "att", "atta", "wh", "whea", "whole"]) {
      expect(keywords).toContain(typed);
    }
    expect(keywords).not.toContain("tta");
    expect(keywords).not.toContain("a");
  });

  it("is stable, so re-running it changes nothing", () => {
    expect(buildKeywords("Basmati Rice")).toEqual(buildKeywords("rice BASMATI"));
  });

  it("returns nothing for a product with no name", () => {
    expect(buildKeywords("")).toEqual([]);
  });
});
