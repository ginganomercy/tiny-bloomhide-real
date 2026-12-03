/** Immutable XML element node produced by parseXmlDocument. */
export interface XmlNode {
  readonly tagName: string;
  readonly attributes: Readonly<Record<string, string>>;
  readonly children: readonly XmlNode[];
  readonly textContent: string;
}

interface MutableXmlNode {
  tagName: string;
  attributes: Record<string, string>;
  children: MutableXmlNode[];
  textContent: string;
}

const ATTR_REGEX = /([A-Za-z_][\w:.-]*)\s*=\s*"([^"]*)"/g;
const TAG_OR_TEXT_REGEX = /<!--[\s\S]*?-->|<\?[\s\S]*?\?>|<(\/?)([A-Za-z_][\w:.-]*)([^>]*?)(\/?)>|([^<]+)/g;

/**
 * Deterministic, zero-dependency XML parser for structured game data registries.
 *
 * @param xmlRaw Raw UTF-8 XML string.
 * @returns Root XmlNode of the parsed document.
 * @throws Error When XML syntax is malformed, unclosed, or lacks a root element.
 */
export function parseXmlDocument(xmlRaw: string): XmlNode {
  const stack: MutableXmlNode[] = [];
  let root: MutableXmlNode | null = null;

  TAG_OR_TEXT_REGEX.lastIndex = 0;
  let match: RegExpExecArray | null = TAG_OR_TEXT_REGEX.exec(xmlRaw);

  while (match !== null) {
    const fullMatch = match[0];
    const isClosing = match[1] === "/";
    const tagName = match[2];
    const attrString = match[3] ?? "";
    const isSelfClosing = match[4] === "/";
    const textChunk = match[5];

    if (fullMatch.startsWith("<!--") || fullMatch.startsWith("<?")) {
      match = TAG_OR_TEXT_REGEX.exec(xmlRaw);
      continue;
    }

    if (textChunk !== undefined) {
      const trimmed = textChunk.trim();
      const top = stack[stack.length - 1];
      if (trimmed.length > 0 && top !== undefined) {
        top.textContent = top.textContent.length > 0 ? `${top.textContent} ${trimmed}` : trimmed;
      }
      match = TAG_OR_TEXT_REGEX.exec(xmlRaw);
      continue;
    }

    if (tagName === undefined) {
      throw new Error(`Malformed XML token encountered: ${fullMatch}`);
    }

    if (isClosing) {
      const popped = stack.pop();
      if (popped === undefined || popped.tagName !== tagName) {
        throw new Error(`Mismatched closing XML tag </${tagName}>`);
      }
    } else {
      const attributes: Record<string, string> = {};
      ATTR_REGEX.lastIndex = 0;
      let attrMatch: RegExpExecArray | null = ATTR_REGEX.exec(attrString);
      while (attrMatch !== null) {
        const key = attrMatch[1];
        const val = attrMatch[2];
        if (key !== undefined && val !== undefined) {
          attributes[key] = val;
        }
        attrMatch = ATTR_REGEX.exec(attrString);
      }

      const node: MutableXmlNode = {
        tagName,
        attributes,
        children: [],
        textContent: "",
      };

      const parent = stack[stack.length - 1];
      if (parent !== undefined) {
        parent.children.push(node);
      } else if (root === null) {
        root = node;
      } else {
        throw new Error(`Multiple root XML elements found near <${tagName}>`);
      }

      if (!isSelfClosing) {
        stack.push(node);
      }
    }

    match = TAG_OR_TEXT_REGEX.exec(xmlRaw);
  }

  if (stack.length > 0) {
    const unclosed = stack[stack.length - 1];
    throw new Error(`Unclosed XML tag <${unclosed?.tagName ?? "unknown"}>`);
  }

  if (root === null) {
    throw new Error("XML document does not contain a root element");
  }

  return root;
}
