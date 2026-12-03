import { readFileSync } from "node:fs";
import { parseXmlDocument, XmlNode } from "../infrastructure/XmlParser";

/** Skinning falloff mode applied by the vertex deformation rig shader. */
export type BoneSkinMode = "SOFT" | "RIGID";

/** Procedural animation motion pattern supported per anatomical rig bone. */
export type BoneMotionType =
  | "SWAY"
  | "PREDATOR_LUNGE"
  | "ANTENNA_TWITCH"
  | "FOLIAGE_WIND"
  | "WING_FLAP"
  | "HEAD_NOD"
  | "BODY_BREATH"
  | "STEP_CYCLE"
  | "LANTERN_PULSE";

/** Biome atmospheric visual preset rendered behind specimens. */
export type BiomeAtmosphereType = "ORCHID_MIST" | "SUN_RAYS" | "BAMBOO_CANOPY" | "NIGHT_MARSH";

/** Global mesh subdivision, paper cutout luma, and spring constants from XML. */
export interface MeshRigConstants {
  readonly MESH_GRID_SUBDIVISIONS: number;
  readonly PAPER_LUMA_THRESHOLD: number;
  readonly PAPER_CHROMA_TOLERANCE: number;
  readonly REACTIVE_BOOST_MULTIPLIER: number;
  readonly DEFAULT_TAP_REACT_MS: number;
  readonly MAX_RIG_BONES: number;
  readonly POSE_BLEND_MS: number;
  readonly SPRING_DAMPING_HZ: number;
}

/** Parallax color ramp and particle style definition for a specimen biome backdrop. */
export interface BiomeBackdropSpec {
  readonly biomeId: string;
  readonly label: string;
  readonly bgTopHex: string;
  readonly bgMidHex: string;
  readonly bgBottomHex: string;
  readonly silhouetteColorHex: string;
  readonly ambientTintHex: string;
  readonly atmosphere: BiomeAtmosphereType;
  readonly particleStyle: string;
  readonly particleColorHex: string;
}

/** Hierarchical bone transform and oscillation parameters in normalized [0, 1] UV coordinates. */
export interface RigBoneSpec {
  readonly id: string;
  readonly mode: BoneSkinMode;
  readonly motion: BoneMotionType;
  readonly parentId: string | null;
  readonly pinRoot: boolean;
  readonly pivotX: number;
  readonly pivotY: number;
  readonly targetX: number;
  readonly targetY: number;
  readonly radius: number;
  readonly ampDeg: number;
  readonly freqHz: number;
  readonly phase: number;
  readonly squash: number;
}

/** Complete sprite dimensions, biome backdrop, and skeletal rig for one display specimen. */
export interface SpecimenMeshRig {
  readonly id: string;
  readonly speciesRef: string;
  readonly title: string;
  readonly scientific: string;
  readonly imagePath: string;
  readonly width: number;
  readonly height: number;
  readonly backdrop: BiomeBackdropSpec;
  readonly bones: readonly RigBoneSpec[];
}

/** Metadata and portrait asset descriptor for a story NPC. */
export interface CharacterPortraitSpec {
  readonly id: string;
  readonly name: string;
  readonly role: string;
  readonly imagePath: string;
  readonly quote: string;
}

/** Top-level parsed Wingspan rig registry loaded from data/wingspan_rigs.xml. */
export interface WingspanRigRegistry {
  readonly schemaVersion: number;
  readonly constants: MeshRigConstants;
  readonly specimens: readonly SpecimenMeshRig[];
  readonly characters: readonly CharacterPortraitSpec[];
}

function findChild(node: XmlNode, tagName: string): XmlNode | undefined {
  return node.children.find((c) => c.tagName === tagName);
}

function reqNum(node: XmlNode, attr: string, ctx: string): number {
  const raw = node.attributes[attr];
  if (raw === undefined) throw new Error(`Missing '${attr}' in ${ctx}`);
  const val = Number(raw);
  if (!Number.isFinite(val)) throw new Error(`Invalid numeric '${attr}=${raw}' in ${ctx}`);
  return val;
}

function assertNormalized(val: number, label: string): void {
  if (val < 0 || val > 1) {
    throw new Error(`Normalized coordinate '${label}=${val}' must be within [0, 1]`);
  }
}

/**
 * Load and validate Wingspan mesh deformation rigs, biome backdrops, and NPC portraits from XML.
 *
 * @param xmlPath Path to data/wingspan_rigs.xml.
 * @returns Validated WingspanRigRegistry.
 * @throws Error When XML is malformed, missing <BiomeBackdrop>, or normalized coordinates fall outside [0, 1].
 */
export function loadWingspanRigsFromFile(xmlPath: string): WingspanRigRegistry {
  const raw = readFileSync(xmlPath, "utf-8");
  const root = parseXmlDocument(raw);
  if (root.tagName !== "WingspanMeshRigs") {
    throw new Error(`Unexpected root <${root.tagName}>; expected <WingspanMeshRigs>`);
  }

  const schemaVersion = reqNum(root, "schemaVersion", "<WingspanMeshRigs>");
  const constNode = findChild(root, "MeshConstants");
  if (constNode === undefined) throw new Error("Missing <MeshConstants>");

  const cMap = new Map<string, number>();
  for (const child of constNode.children) {
    if (child.tagName !== "Constant") continue;
    const name = child.attributes["name"];
    if (!name) throw new Error("Missing Constant name");
    cMap.set(name, reqNum(child, "value", `<Constant name="${name}">`));
  }

  const constants: MeshRigConstants = {
    MESH_GRID_SUBDIVISIONS: cMap.get("MESH_GRID_SUBDIVISIONS") ?? 64,
    PAPER_LUMA_THRESHOLD: cMap.get("PAPER_LUMA_THRESHOLD") ?? 0.94,
    PAPER_CHROMA_TOLERANCE: cMap.get("PAPER_CHROMA_TOLERANCE") ?? 0.1,
    REACTIVE_BOOST_MULTIPLIER: cMap.get("REACTIVE_BOOST_MULTIPLIER") ?? 2.1,
    DEFAULT_TAP_REACT_MS: cMap.get("DEFAULT_TAP_REACT_MS") ?? 1400,
    MAX_RIG_BONES: cMap.get("MAX_RIG_BONES") ?? 6,
    POSE_BLEND_MS: cMap.get("POSE_BLEND_MS") ?? 220,
    SPRING_DAMPING_HZ: cMap.get("SPRING_DAMPING_HZ") ?? 9.5,
  };

  const specsNode = findChild(root, "Specimens");
  if (specsNode === undefined) throw new Error("Missing <Specimens>");

  const specimens: SpecimenMeshRig[] = [];
  for (const sNode of specsNode.children) {
    if (sNode.tagName !== "Specimen") continue;
    const id = sNode.attributes["id"] ?? "";
    if (!id) throw new Error("Missing Specimen id");

    const bgNode = findChild(sNode, "BiomeBackdrop");
    if (bgNode === undefined) {
      throw new Error(`Missing <BiomeBackdrop> for Specimen '${id}'`);
    }

    const backdrop: BiomeBackdropSpec = {
      biomeId: bgNode.attributes["biomeId"] ?? "UNKNOWN",
      label: bgNode.attributes["label"] ?? "Unknown Biome",
      bgTopHex: bgNode.attributes["bgTop"] ?? "#FAF4E4",
      bgMidHex: bgNode.attributes["bgMid"] ?? "#EFE4CA",
      bgBottomHex: bgNode.attributes["bgBottom"] ?? "#E1D1AD",
      silhouetteColorHex: bgNode.attributes["silhouetteColor"] ?? "#8A7A68",
      ambientTintHex: bgNode.attributes["ambientTint"] ?? "#FAF4E4",
      atmosphere: (bgNode.attributes["atmosphere"] ?? "SUN_RAYS") as BiomeAtmosphereType,
      particleStyle: bgNode.attributes["particleStyle"] ?? "GOLDEN_POLLEN",
      particleColorHex: bgNode.attributes["particleColor"] ?? "#D97706",
    };

    const bonesNode = findChild(sNode, "Bones");
    const bones: RigBoneSpec[] = (bonesNode?.children ?? [])
      .filter((b) => b.tagName === "Bone")
      .map((b) => {
        const bId = b.attributes["id"] ?? "bone";
        const pivotX = reqNum(b, "pivotX", `${id}.${bId}`);
        const pivotY = reqNum(b, "pivotY", `${id}.${bId}`);
        const targetX = reqNum(b, "targetX", `${id}.${bId}`);
        const targetY = reqNum(b, "targetY", `${id}.${bId}`);
        const radius = reqNum(b, "radius", `${id}.${bId}`);
        assertNormalized(pivotX, `${id}.${bId}.pivotX`);
        assertNormalized(pivotY, `${id}.${bId}.pivotY`);
        assertNormalized(targetX, `${id}.${bId}.targetX`);
        assertNormalized(targetY, `${id}.${bId}.targetY`);
        if (radius <= 0 || radius > 1) {
          throw new Error(`Invalid bone radius ${radius} on ${id}.${bId}`);
        }
        return {
          id: bId,
          mode: (b.attributes["mode"] ?? "SOFT") as BoneSkinMode,
          motion: (b.attributes["motion"] ?? "SWAY") as BoneMotionType,
          parentId: b.attributes["parentId"] ?? null,
          pinRoot: b.attributes["pinRoot"] === "true",
          pivotX,
          pivotY,
          targetX,
          targetY,
          radius,
          ampDeg: reqNum(b, "ampDeg", `${id}.${bId}`),
          freqHz: reqNum(b, "freqHz", `${id}.${bId}`),
          phase: reqNum(b, "phase", `${id}.${bId}`),
          squash: reqNum(b, "squash", `${id}.${bId}`),
        };
      });

    // Validate hierarchical bone parent references and prevent cycles
    const boneById = new Map(bones.map((bn) => [bn.id, bn]));
    for (const bn of bones) {
      if (bn.parentId === null) continue;
      if (!boneById.has(bn.parentId)) {
        throw new Error(`Bone '${id}.${bn.id}' references unknown parentId '${bn.parentId}'`);
      }
      const visited = new Set<string>([bn.id]);
      let cur: RigBoneSpec | undefined = boneById.get(bn.parentId);
      while (cur !== undefined) {
        if (visited.has(cur.id)) {
          throw new Error(`Circular bone hierarchy detected on Specimen '${id}' at bone '${cur.id}'`);
        }
        visited.add(cur.id);
        cur = cur.parentId ? boneById.get(cur.parentId) : undefined;
      }
    }

    specimens.push({
      id,
      speciesRef: sNode.attributes["speciesRef"] ?? id,
      title: sNode.attributes["title"] ?? id,
      scientific: sNode.attributes["scientific"] ?? id,
      imagePath: sNode.attributes["imagePath"] ?? "",
      width: reqNum(sNode, "width", id),
      height: reqNum(sNode, "height", id),
      backdrop,
      bones,
    });
  }

  const charsNode = findChild(root, "Characters");
  const characters: CharacterPortraitSpec[] = (charsNode?.children ?? [])
    .filter((c) => c.tagName === "Character")
    .map((c) => ({
      id: c.attributes["id"] ?? "NPC",
      name: c.attributes["name"] ?? "NPC",
      role: c.attributes["role"] ?? "",
      imagePath: c.attributes["imagePath"] ?? "",
      quote: c.attributes["quote"] ?? "",
    }));

  return { schemaVersion, constants, specimens, characters };
}
