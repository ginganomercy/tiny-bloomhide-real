import { readFileSync } from "node:fs";
import {
  BalanceConstants,
  BiomeId,
  EcologyTag,
  JointPivotSpec,
  MetamorphosisType,
  MorphVariantSpec,
  RarityTier,
  SpeciesDefinition,
} from "./models/GameModels";
import { parseXmlDocument, XmlNode } from "../infrastructure/XmlParser";

/** Parsed master species catalog and global gameplay balance constants. */
export interface GameRegistry {
  readonly schemaVersion: number;
  readonly balance: BalanceConstants;
  readonly speciesById: ReadonlyMap<string, SpeciesDefinition>;
}

const REQUIRED_CONSTANTS: readonly (keyof BalanceConstants)[] = [
  "MAX_OFFLINE_GROWTH_SEC",
  "CARE_SPEED_MULTIPLIER",
  "ENV_PENALTY_FACTOR",
  "VITALITY_MIN",
  "VITALITY_MAX",
  "VITALITY_CAPTURE_COST",
  "VITALITY_THRESHOLD_RESTORED",
  "PURITY_HIGH_THRESHOLD",
  "TROPHY_SIZE_THRESHOLD",
  "DIET_MORPH_MIN_STACKS",
  "PITY_THRESHOLD_RARE",
  "PITY_THRESHOLD_EPIC",
  "PITY_THRESHOLD_MYTHIC",
  "PITY_HARD_CAP_MYTHIC",
  "AD_SKIP_DAILY_CAP",
  "REGULER_CUSTOMER_INTERVAL_SEC",
];

function findChild(node: XmlNode, tagName: string): XmlNode | undefined {
  return node.children.find((c) => c.tagName === tagName);
}

function requireNumberAttr(node: XmlNode, attr: string, context: string): number {
  const raw = node.attributes[attr];
  if (raw === undefined) {
    throw new Error(`Missing attribute '${attr}' in ${context}`);
  }
  const parsed = Number(raw);
  if (!Number.isFinite(parsed)) {
    throw new Error(`Invalid numeric attribute '${attr}=${raw}' in ${context}`);
  }
  return parsed;
}

function parseBalanceConstants(root: XmlNode): BalanceConstants {
  const constantsNode = findChild(root, "BalanceConstants");
  if (constantsNode === undefined) {
    throw new Error("Missing <BalanceConstants> section in species registry XML");
  }

  const parsedMap = new Map<string, number>();
  for (const child of constantsNode.children) {
    if (child.tagName !== "Constant") continue;
    const name = child.attributes["name"];
    if (name === undefined || name.length === 0) {
      throw new Error("Encountered <Constant> without 'name' attribute");
    }
    const value = requireNumberAttr(child, "value", `<Constant name="${name}">`);
    parsedMap.set(name, value);
  }

  for (const requiredKey of REQUIRED_CONSTANTS) {
    if (!parsedMap.has(requiredKey)) {
      throw new Error(`Missing required balance constant '${requiredKey}' in XML registry`);
    }
  }

  return {
    MAX_OFFLINE_GROWTH_SEC: parsedMap.get("MAX_OFFLINE_GROWTH_SEC")!,
    CARE_SPEED_MULTIPLIER: parsedMap.get("CARE_SPEED_MULTIPLIER")!,
    ENV_PENALTY_FACTOR: parsedMap.get("ENV_PENALTY_FACTOR")!,
    VITALITY_MIN: parsedMap.get("VITALITY_MIN")!,
    VITALITY_MAX: parsedMap.get("VITALITY_MAX")!,
    VITALITY_CAPTURE_COST: parsedMap.get("VITALITY_CAPTURE_COST")!,
    VITALITY_THRESHOLD_RESTORED: parsedMap.get("VITALITY_THRESHOLD_RESTORED")!,
    PURITY_HIGH_THRESHOLD: parsedMap.get("PURITY_HIGH_THRESHOLD")!,
    TROPHY_SIZE_THRESHOLD: parsedMap.get("TROPHY_SIZE_THRESHOLD")!,
    DIET_MORPH_MIN_STACKS: parsedMap.get("DIET_MORPH_MIN_STACKS")!,
    PITY_THRESHOLD_RARE: parsedMap.get("PITY_THRESHOLD_RARE")!,
    PITY_THRESHOLD_EPIC: parsedMap.get("PITY_THRESHOLD_EPIC")!,
    PITY_THRESHOLD_MYTHIC: parsedMap.get("PITY_THRESHOLD_MYTHIC")!,
    PITY_HARD_CAP_MYTHIC: parsedMap.get("PITY_HARD_CAP_MYTHIC")!,
    AD_SKIP_DAILY_CAP: parsedMap.get("AD_SKIP_DAILY_CAP")!,
    REGULER_CUSTOMER_INTERVAL_SEC: parsedMap.get("REGULER_CUSTOMER_INTERVAL_SEC")!,
  };
}

function parseSpeciesNode(node: XmlNode): SpeciesDefinition {
  const speciesId = node.attributes["id"];
  if (speciesId === undefined || speciesId.length === 0) {
    throw new Error("Encountered <Species> without 'id' attribute");
  }

  const ctx = `<Species id="${speciesId}">`;
  const biomeId = (node.attributes["biomeId"] ?? "") as BiomeId;
  const metamorphosisType = (node.attributes["metamorphosis"] ?? "") as MetamorphosisType;
  const basePriceCoins = requireNumberAttr(node, "basePriceCoins", ctx);
  const isIndicatorSpecies = node.attributes["indicator"] === "true";

  const commonName = findChild(node, "CommonName")?.textContent ?? speciesId;
  const scientificName = findChild(node, "ScientificName")?.textContent ?? speciesId;
  const svgAssetPath = findChild(node, "SvgAsset")?.attributes["path"] ?? null;

  const envNode = findChild(node, "IdealEnvironment");
  if (envNode === undefined) {
    throw new Error(`Missing <IdealEnvironment> in ${ctx}`);
  }
  const tempMinC = requireNumberAttr(envNode, "tempMinC", ctx);
  const tempMaxC = requireNumberAttr(envNode, "tempMaxC", ctx);
  const humidityMinPct = requireNumberAttr(envNode, "humidityMinPct", ctx);
  const humidityMaxPct = requireNumberAttr(envNode, "humidityMaxPct", ctx);

  const growthNode = findChild(node, "GrowthSeconds");
  const egg = growthNode ? requireNumberAttr(growthNode, "egg", ctx) : 120;
  const juvenile = growthNode ? requireNumberAttr(growthNode, "juvenile", ctx) : 240;
  const pupa = growthNode ? requireNumberAttr(growthNode, "pupa", ctx) : 0;

  const preferredDiets = (findChild(node, "PreferredDiets")?.children ?? [])
    .filter((c) => c.tagName === "Diet" && c.textContent.length > 0)
    .map((c) => c.textContent);

  const ecologyTags = (findChild(node, "EcologyTags")?.children ?? [])
    .filter((c) => c.tagName === "Tag" && c.textContent.length > 0)
    .map((c) => c.textContent as EcologyTag);

  const jointPivots: JointPivotSpec[] = (findChild(node, "JointPivots")?.children ?? [])
    .filter((c) => c.tagName === "Pivot")
    .map((p) => ({
      id: p.attributes["id"] ?? "root",
      x: requireNumberAttr(p, "x", `${ctx} Pivot`),
      y: requireNumberAttr(p, "y", `${ctx} Pivot`),
      anim: p.attributes["anim"] ?? "idle",
      note: p.attributes["note"] ?? "",
    }));

  const morphs: Partial<Record<RarityTier, MorphVariantSpec>> = {};
  for (const mNode of findChild(node, "Morphs")?.children ?? []) {
    if (mNode.tagName !== "Morph") continue;
    const rarity = mNode.attributes["rarity"] as RarityTier | undefined;
    if (rarity === undefined) continue;
    morphs[rarity] = {
      rarity,
      label: mNode.attributes["label"] ?? rarity,
      primaryHex: mNode.attributes["primary"] ?? "#2B2118",
      accentHex: mNode.attributes["accent"] ?? "#F5E6C8",
      spotHex: mNode.attributes["spot"] ?? "#D97706",
      secondaryPrimaryHex: mNode.attributes["secondaryPrimary"] ?? null,
      iridescent: mNode.attributes["iridescent"] === "true",
    };
  }

  return {
    speciesId,
    biomeId,
    commonName,
    scientificName,
    metamorphosisType,
    basePriceCoins,
    isIndicatorSpecies,
    svgAssetPath,
    idealTempRangeC: [tempMinC, tempMaxC],
    idealHumidityRangePct: [humidityMinPct, humidityMaxPct],
    growthSeconds: { egg, juvenile, pupa },
    preferredDiets,
    ecologyTags,
    jointPivots,
    morphs,
  };
}

/**
 * Load and validate the game's XML species and balance registry from disk.
 *
 * @param xmlFilePath Absolute or workspace-relative path to species_registry.xml.
 * @returns Validated GameRegistry ready for domain services.
 * @throws Error When file cannot be read or fails XML schema validation.
 */
export function loadSpeciesRegistryFromFile(xmlFilePath: string): GameRegistry {
  const rawXml = readFileSync(xmlFilePath, "utf-8");
  return parseSpeciesRegistryXml(rawXml);
}

/**
 * Parse and validate a species registry XML string.
 *
 * @param rawXml Raw XML string.
 * @returns Validated GameRegistry.
 */
export function parseSpeciesRegistryXml(rawXml: string): GameRegistry {
  const root = parseXmlDocument(rawXml);
  if (root.tagName !== "AmberTerrariumRegistry") {
    throw new Error(`Unexpected root tag <${root.tagName}>; expected <AmberTerrariumRegistry>`);
  }

  const schemaVersion = requireNumberAttr(root, "schemaVersion", "<AmberTerrariumRegistry>");
  const balance = parseBalanceConstants(root);

  const speciesListNode = findChild(root, "SpeciesList");
  if (speciesListNode === undefined) {
    throw new Error("Missing <SpeciesList> section in species registry XML");
  }

  const speciesById = new Map<string, SpeciesDefinition>();
  for (const sNode of speciesListNode.children) {
    if (sNode.tagName !== "Species") continue;
    const def = parseSpeciesNode(sNode);
    speciesById.set(def.speciesId, def);
  }

  if (speciesById.size === 0) {
    throw new Error("Species registry XML contains zero valid <Species> entries");
  }

  return { schemaVersion, balance, speciesById };
}
