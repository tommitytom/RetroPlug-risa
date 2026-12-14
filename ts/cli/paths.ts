// The path rules of the risa-rom tool. A path may be a POSIX one or a Windows one (a drive letter, either slash, a UNC
// share), so none of this splits or tests on "/" alone.
import { isAbsolute } from "@retroplug/core/path";

/** The index just past the last `/` or `\` of `p`, 0 when it holds neither. */
const afterLastSeparator = (p: string): number => Math.max(p.lastIndexOf("/"), p.lastIndexOf("\\")) + 1;

/** A file's name without its folder and its extension. */
export function sampleName(file: string): string {
  return file.slice(afterLastSeparator(file)).replace(/\.[^.]*$/, "");
}

/** `p` as written when it is absolute, else beside `baseFile` (the manifest that names it), in its folder and its
 *  separator. */
export function resolvePath(baseFile: string, p: string): string {
  if (isAbsolute(p)) return p;
  return baseFile.slice(0, afterLastSeparator(baseFile)) + p;
}
