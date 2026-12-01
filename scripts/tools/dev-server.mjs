import { createServer } from "node:http";
import { existsSync, readFileSync, statSync } from "node:fs";
import { extname, join, normalize, resolve } from "node:path";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const ROOT_DIR = resolve(process.cwd());
const facadePath = existsSync(join(ROOT_DIR, "dist/src/application/GameServerFacade.js"))
  ? join(ROOT_DIR, "dist/src/application/GameServerFacade.js")
  : resolve("dist/src/application/GameServerFacade.js");
const { GameServerFacade } = require(facadePath);
const facade = new GameServerFacade(ROOT_DIR);

const MIME_TYPES = {
  ".html": "text/html; charset=utf-8",
  ".svg": "image/svg+xml; charset=utf-8",
  ".xml": "application/xml; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".png": "image/png",
  ".webp": "image/webp",
  ".jpg": "image/jpeg",
};

function sendJson(res, statusCode, payload) {
  res.writeHead(statusCode, {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
  });
  res.end(JSON.stringify(payload));
}

function sendError(res, statusCode, code, message, details = {}) {
  sendJson(res, statusCode, { error: { code, message, details } });
}

function readJsonBody(req) {
  return new Promise((resolveBody, rejectBody) => {
    let totalBytes = 0;
    const chunks = [];
    req.on("data", (chunk) => {
      totalBytes += chunk.length;
      if (totalBytes > MAX_BODY_BYTES) {
        rejectBody(new Error("Request payload exceeds limit"));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on("end", () => {
      const raw = Buffer.concat(chunks).toString("utf-8").trim();
      if (raw.length === 0) {
        resolveBody({});
        return;
      }
      try {
        resolveBody(JSON.parse(raw));
      } catch {
        rejectBody(new Error("Invalid JSON body"));
      }
    });
    req.on("error", (err) => rejectBody(err));
  });
}

async function handleApiRequest(req, res, pathname) {
  try {
    if (req.method === "GET" && pathname === "/api/v1/state") {
      const snap = facade.getSnapshot();
      sendJson(res, 200, { ...snap, visuals: facade.getVisualCatalog() });
      return;
    }

    if (req.method !== "POST") {
      sendError(res, 405, "METHOD_NOT_ALLOWED", "Hanya GET/POST yang didukung pada endpoint ini.");
      return;
    }

    const body = await readJsonBody(req);
    let result = null;

    if (pathname === "/api/v1/expedition") {
      result = facade.runExpedition(body.biomeId, body.preferredTag ?? null);
    } else if (pathname === "/api/v1/terrarium/care") {
      result = facade.applyCare(body.instanceId, body.action, body.dietMorphTag ?? null);
    } else if (pathname === "/api/v1/terrarium/breed") {
      result = facade.breedPair(body.parentAId, body.parentBId);
    } else if (pathname === "/api/v1/terrarium/tick") {
      result = facade.advanceTime(Number(body.elapsedSec ?? 60));
    } else if (pathname === "/api/v1/terrarium/ad-boost") {
      result = facade.boostWithAd(body.instanceId);
    } else if (pathname === "/api/v1/terrarium/release") {
      result = facade.releaseToWild(body.instanceId);
    } else if (pathname === "/api/v1/shop/fulfill") {
      result = facade.fulfillOrder(body.orderId, body.instanceId);
    } else if (pathname === "/api/v1/story/reject-darmawan") {
      result = facade.rejectDarmawan();
    } else if (pathname === "/api/v1/reset") {
      result = facade.resetSave();
    } else {
      sendError(res, 404, "ENDPOINT_NOT_FOUND", `Endpoint ${pathname} tidak ditemukan.`);
      return;
    }

    sendJson(res, 200, { ...result, visuals: facade.getVisualCatalog() });
  } catch (err) {
    const msg = err instanceof Error ? err.message : "Terjadi kesalahan sistem";
    sendError(res, 400, "ACTION_FAILED", msg);
  }
}

const server = createServer((req, res) => {
  const rawUrl = (req.url ?? "/").split("?")[0] ?? "/";

  if (rawUrl.startsWith("/api/v1/")) {
    void handleApiRequest(req, res, rawUrl);
    return;
  }

  let cleanRel = rawUrl;
  if (rawUrl === "/") cleanRel = "/preview/wingspan-animator.html";
  else if (rawUrl === "/play") cleanRel = "/preview/game-vertical-slice.html";

  const targetPath = normalize(join(ROOT_DIR, cleanRel));
  if (!targetPath.startsWith(ROOT_DIR)) {
    res.writeHead(403, { "Content-Type": "text/plain; charset=utf-8" });
    res.end("Forbidden");
    return;
  }

  if (!existsSync(targetPath) || statSync(targetPath).isDirectory()) {
    res.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
    res.end("Not Found");
    return;
  }

  const ext = extname(targetPath).toLowerCase();
  const contentType = MIME_TYPES[ext] ?? "application/octet-stream";

  try {
    const content = readFileSync(targetPath);
    res.writeHead(200, {
      "Content-Type": contentType,
      "Cache-Control": "no-store",
    });
    res.end(content);
  } catch (err) {
    res.writeHead(500, { "Content-Type": "text/plain; charset=utf-8" });
    res.end(err instanceof Error ? err.message : "Internal Server Error");
  }
});

server.listen(PORT, "127.0.0.1", () => {
  console.log(`Amber Terrarium Studio: http://127.0.0.1:${PORT}/`);
  console.log(`Playable Vertical Slice: http://127.0.0.1:${PORT}/play`);
});
