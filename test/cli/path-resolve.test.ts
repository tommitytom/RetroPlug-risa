// How risa-rom resolves a file a manifest names: an absolute path (a leading slash or backslash, a drive letter, a UNC
// share) is the file as written, and a relative one sits beside the manifest, whichever separator the manifest's own
// path uses. The Windows runner hands the tool drive-letter paths, which a slash-only check glued onto the manifest's
// folder. A pure case: no ROM, no resources tree.
import { test, expect } from "retroplug-cli";
import { cliHalf } from "./rig.js";

const { resolvePath, sampleName } = await cliHalf();

test("an absolute path stays as written: POSIX, drive letter with either slash, UNC", () => {
  const spec = "D:/a/b/spec.json";
  for (const p of ["/abs/x.wav", "C:/x/y.wav", "C:\\x\\y.wav", "\\\\server\\share\\a.wav"]) {
    expect(resolvePath(spec, p)).toBe(p);
  }
});

test("a relative path resolves beside the manifest on either separator", () => {
  expect(resolvePath("D:/a/b/spec.json", "rel.wav")).toBe("D:/a/b/rel.wav");
  expect(resolvePath("D:\\a\\b\\spec.json", "rel.wav")).toBe("D:\\a\\b\\rel.wav");
  expect(resolvePath("/a/b/spec.json", "rel.wav")).toBe("/a/b/rel.wav");
});

test("a relative path against a manifest with no folder stays relative", () => {
  expect(resolvePath("spec.json", "sub/rel.wav")).toBe("sub/rel.wav");
});

test("a sample's name is its file's stem on either separator", () => {
  expect(sampleName("/a/b/kick.wav")).toBe("kick");
  expect(sampleName("D:\\a\\b\\snare.hit.wav")).toBe("snare.hit");
  expect(sampleName("C:/a/b/hat.wav")).toBe("hat");
  expect(sampleName("plain")).toBe("plain");
});
