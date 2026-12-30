import { randomUUID } from "node:crypto";
import { afterAll, beforeEach, describe, expect, it, vi } from "vitest";

vi.mock("../src/config.js", () => ({ config: { CORS_ORIGIN: "http://localhost" } }));
const query = vi.hoisted(() => vi.fn());
vi.mock("../src/db.js", () => ({
  db: { query },
  inTransaction: (run: (client: { query: typeof query }) => Promise<unknown>) => run({ query })
}));

import { sha256 } from "../src/auth.js";
import { buildServer } from "../src/server.js";

const app = await buildServer();
afterAll(() => app.close());
const id = randomUUID();
const leader = "L".repeat(43);
const hound = "H".repeat(43);
const run = {
  id, recording_id: randomUUID(), leader_hash: sha256(leader), hound_hash: sha256(hound),
  sample_count: 12, released: 3
};
const headers = (token: string) => ({ authorization: "Bearer " + token });
const url = "/api/v1/runs/" + id;

function rows(...entries: Record<string, unknown>[]) {
  query.mockResolvedValueOnce({ rows: entries, rowCount: entries.length, command: "", oid: 0, fields: [] });
}

beforeEach(() => { query.mockReset(); });

describe("progressive run access", () => {
  it("requires a paired owner to create and stores only separate token hashes", async () => {
    const payload = { recordingId: run.recording_id };
    expect((await app.inject({ method: "POST", url: "/api/v1/runs", payload })).statusCode).toBe(401);
    const owner = randomUUID();
    rows({ id: owner });
    rows({ id });
    const response = await app.inject({ method: "POST", url: "/api/v1/runs", headers: headers("paired"), payload });
    expect(response.statusCode).toBe(201);
    const invite = response.json();
    expect(invite.leaderToken).not.toEqual(invite.houndToken);
    expect(query).toHaveBeenLastCalledWith(expect.stringContaining("r.device_id = $5"),
      [invite.id, sha256(invite.leaderToken), sha256(invite.houndToken), payload.recordingId, owner]);
  });

  it("returns only new released geometry without private fields or total length", async () => {
    rows(run);
    const point = { latitude: -33, longitude: 151, waypoint: true };
    rows({ ...point, observed_at: "private", accuracy: 5 });
    const response = await app.inject({ url: url + "?after=2", headers: headers(hound) });
    expect(response.json()).toEqual({ role: "hound", released: 3, points: [point] });
    expect(response.headers["cache-control"]).toContain("no-store");
    expect(query).toHaveBeenLastCalledWith(expect.stringContaining("s.sample_index < $3"), [run.recording_id, 2, 3]);
  });

  it("stores direction marks by sample number and rejects invalid turns", async () => {
    const date = "2026-01-01T00:00:00Z";
    const sample = { latitude: -33, longitude: 151, recordedAt: date, horizontalAccuracy: 5 };
    const request = (direction: string) => app.inject({
      method: "POST", url: "/api/v1/recordings/directions",
      headers: { ...headers("owner"), "idempotency-key": run.recording_id },
      payload: { id: run.recording_id, startedAt: date, finishedAt: date, waypoints: [],
        samples: [{ ...sample, sequence: 0 }, { ...sample, sequence: 1, direction }] }
    });
    rows({ id });
    expect((await request("not a turn")).statusCode).toBe(400);
    rows({ id });
    rows();
    rows();
    expect((await request("left")).statusCode).toBe(201);
    const inserts = query.mock.calls.filter(([sql]) => sql.includes("INSERT INTO raw_samples"));
    expect(inserts.map(([, args]) => [args[1], args[10]])).toEqual([[0, null], [1, "left"]]);
  });

  it("only includes the current prefix's turn, without exposing the next leg", async () => {
    rows(run);
    const point = { latitude: -33, longitude: 151, waypoint: false, direction: "uTurn" };
    rows({ ...point, observed_at: "private", sample_index: 2 });
    const response = await app.inject({ url: url + "?after=2", headers: headers(hound) });
    expect(response.json()).toEqual({ role: "hound", released: 3, points: [point] });
    expect(query).toHaveBeenLastCalledWith(expect.stringContaining("s.sample_index < $3"), [run.recording_id, 2, 3]);
  });

  it("starts empty and rejects a hound offset into hidden points", async () => {
    rows({ ...run, released: 0 });
    rows();
    expect((await app.inject({ url, headers: headers(hound) })).json().points).toEqual([]);
    expect(query).toHaveBeenLastCalledWith(expect.any(String), [run.recording_id, 0, 0]);
    rows(run);
    expect((await app.inject({ url: url + "?after=4", headers: headers(hound) })).statusCode).toBe(400);
  });

  it("denies missing, wrong-run and expired tokens and hound mutations", async () => {
    expect((await app.inject({ url })).statusCode).toBe(403);
    rows(run);
    expect((await app.inject({ url, headers: headers("X".repeat(43)) })).statusCode).toBe(403);
    rows();
    expect((await app.inject({ url, headers: headers(leader) })).statusCode).toBe(403);
    for (const method of ["PUT", "DELETE"] as const) {
      rows(run);
      expect((await app.inject({ method, url, headers: headers(hound) })).statusCode).toBe(403);
    }
    expect(query).toHaveBeenCalledTimes(4);
  });

  it("lets leader load the whole trail, retry advances and close the run", async () => {
    rows(run);
    rows();
    expect((await app.inject({ url, headers: headers(leader) })).json().role).toBe("leader");
    expect(query).toHaveBeenLastCalledWith(expect.any(String), [run.recording_id, 0, run.sample_count]);
    for (const payload of [{ released: 13 }, { released: -1 }, { released: 4, latitude: 0 }]) {
      rows(run);
      expect((await app.inject({ method: "PUT", url, headers: headers(leader), payload })).statusCode).toBe(400);
    }
    rows(run);
    rows({ released: 3 });
    expect((await app.inject({ method: "PUT", url, headers: headers(leader), payload: { released: 1 } })).json())
      .toEqual({ released: 3 });
    expect(query).toHaveBeenLastCalledWith(expect.stringContaining("greatest(released, $2)"), [id, 1]);
    rows(run);
    rows();
    expect((await app.inject({ method: "DELETE", url, headers: headers(leader) })).statusCode).toBe(204);
  });
});
