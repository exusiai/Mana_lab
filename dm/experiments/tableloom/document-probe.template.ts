// Installed under apps/server/src in the disposable Tableloom checkout.
import { test } from "node:test";
import assert from "node:assert/strict";
import { DatabaseSync } from "node:sqlite";
import { mkdtempSync, rmSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { DocumentStore } from "./documents.js";
import { TableStore } from "./store.js";
import { AccessStore } from "./access.js";
import { system } from "../../../systems/manalab-dm/src/server.js";

test("Manalab purchase persists through Tableloom document actions", () => {
  const dir = mkdtempSync(join(tmpdir(), "manalab-tableloom-"));
  const path = join(dir, "table.sqlite");
  const key = "local-test-fixture".repeat(3);
  let db = new DatabaseSync(path);
  try {
    const campaigns = new TableStore(db);
    const access = new AccessStore(db, key);
    const gm = access.setupHost(key, "GM");
    const campaign = campaigns.getCampaign(gm.member.tableId);
    campaigns.updateCampaign(campaign.id, campaign.version, {
      name: campaign.name, description: campaign.description, contentPacks: [],
      system: { id: system.manifest.id, version: system.manifest.version },
    });
    const documents = new DocumentStore(db, campaigns, [system]);
    const record = documents.create(gm.member, {
      title: "Manalab test", system: { id: system.manifest.id, version: system.manifest.version },
    });
    const updated = documents.act(gm.member, record.id, {
      expectedVersion: record.version, action: "shop.buy", input: { name: "绷带", quantity: 2 },
    });
    const copper = (data: unknown) => {
      assert.ok(data && typeof data === "object" && "copper" in data);
      return data.copper;
    };
    assert.equal(copper(updated.data), 474);
    db.close();
    db = new DatabaseSync(path);
    const reopened = new DocumentStore(db, new TableStore(db), [system]);
    assert.equal(copper(reopened.get(gm.member, record.id).data), 474);
  } finally {
    db.close();
    rmSync(dir, { recursive: true, force: true });
  }
});
