#!/usr/bin/env node
/**
 * Syncs the React Native mobile content into this native iOS project:
 *
 *   1. packs data/crazy-cakes.db from CrazyCakesMobile into
 *      CrazyCakes/Resources/crazy-cakes.db (a single, WAL-free file),
 *   2. verifies gallery-image and video rows contain absolute Cloudflare R2 URLs,
 *   3. removes bundled video files and regenerates the URL-only registry.
 *
 * Usage (Node 22.5+ for node:sqlite):
 *   node scripts/sync-content.mjs
 *   node scripts/sync-content.mjs --mobile ../CrazyCakesMobile
 */

import { createHash } from "node:crypto";
import { DatabaseSync } from "node:sqlite";
import {
  existsSync,
  readFileSync,
  renameSync,
  rmSync,
  statSync,
  writeFileSync,
} from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const projectRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const mobileFlagIndex = process.argv.indexOf("--mobile");
const mobileRoot = path.resolve(
  projectRoot,
  mobileFlagIndex >= 0 ? process.argv[mobileFlagIndex + 1] : path.join("..", "CrazyCakesMobile"),
);

const databaseSource = path.join(mobileRoot, "data", "crazy-cakes.db");
const resources = path.join(projectRoot, "CrazyCakes", "Resources");
const databaseTarget = path.join(resources, "crazy-cakes.db");
const videosTarget = path.join(resources, "Videos");
const registryTarget = path.join(projectRoot, "CrazyCakes", "Core", "MediaRegistry.swift");
const registryTemplate = path.join(projectRoot, "scripts", "MediaRegistry.template.swift");

if (!existsSync(databaseSource)) {
  throw new Error("Mobile database not found at " + databaseSource + ". Pass --mobile <path-to-CrazyCakesMobile>.");
}
// 1. Pack the database into a single file (no -wal / -shm sidecars).
rmSync(databaseTarget + ".next", { force: true });
const packer = new DatabaseSync(databaseSource, { readOnly: true });
try {
  const vacuumTarget = (databaseTarget + ".next").replace(/'/g, "''");
  packer.exec("VACUUM INTO '" + vacuumTarget + "'");
} finally {
  packer.close();
}
rmSync(databaseTarget, { force: true });
renameSync(databaseTarget + ".next", databaseTarget);

const databaseBytes = readFileSync(databaseTarget);
const databaseSha = createHash("sha256").update(databaseBytes).digest("hex");

// 2. Verify that every database media row points directly to Cloudflare R2.
const database = new DatabaseSync(databaseTarget, { readOnly: true });
const mediaRows = [
  ...database.prepare("SELECT 'images' AS table_name, src FROM images").all(),
  ...database.prepare("SELECT 'videos' AS table_name, src FROM videos").all(),
];
const integrity = database.prepare("PRAGMA integrity_check").get();
const stats = {
  categories: database.prepare("SELECT count(*) AS count FROM categories").get().count,
  images: database.prepare("SELECT count(*) AS count FROM images").get().count,
  videos: database.prepare("SELECT count(*) AS count FROM videos").get().count,
  testimonials: database.prepare("SELECT count(*) AS count FROM testimonials WHERE published = 1").get().count,
  content: database.prepare("SELECT count(*) AS count FROM content").get().count,
  eventTypes: database.prepare("SELECT count(*) AS count FROM event_types").get().count,
  socialLinks: database.prepare("SELECT count(*) AS count FROM social_links WHERE active = 1").get().count,
};
database.close();

if (integrity?.integrity_check !== "ok") {
  throw new Error("Packed database failed integrity_check: " + (integrity?.integrity_check ?? "no result"));
}
const invalidMedia = mediaRows.filter((row) => {
  try {
    const url = new URL(row.src);
    return url.protocol !== "https:" || !url.hostname.toLowerCase().endsWith(".r2.dev");
  } catch {
    return true;
  }
});
if (invalidMedia.length > 0) {
  throw new Error(
    "Every image and video row must contain an absolute HTTPS Cloudflare R2 URL: " +
      invalidMedia.map((row) => `${row.table_name}: ${row.src}`).join(", "),
  );
}

// 3. Ensure no video files are regenerated or left in the app bundle.
rmSync(videosTarget, { recursive: true, force: true });

// 4. Regenerate the URL-only media registry.
const template = readFileSync(registryTemplate, "utf8");
writeFileSync(registryTarget, template, "utf8");

const lines = [
  "Native content synced from " + mobileRoot,
  "  database  " + (statSync(databaseTarget).size / 1024).toFixed(1) + " KB  sha256=" + databaseSha,
  "  media     " + mediaRows.length + " database URLs, no bundled media",
  "  rows      categories=" + stats.categories + " images=" + stats.images + " videos=" + stats.videos +
    " testimonials=" + stats.testimonials + " content=" + stats.content +
    " eventTypes=" + stats.eventTypes + " socialLinks=" + stats.socialLinks,
];
console.log(lines.join("\n"));
