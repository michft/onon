import { randomUUID } from "node:crypto";
import type { FastifyInstance, FastifyRequest } from "fastify";
import { z } from "zod";
import { createDeviceToken, requireDevice, sha256 } from "./auth.js";
import { db } from "./db.js";
import type { Coordinate } from "./domain/geo.js";

interface Run {
  id: string;
  recording_id: string;
  leader_hash: string;
  hound_hash: string;
  sample_count: number;
  released: number;
}

async function access(request: FastifyRequest) {
  const { id } = z.object({ id: z.string().uuid() }).parse(request.params);
  const token = request.headers.authorization?.match(/^Bearer ([\w-]{43})$/)?.[1];
  if (!token) return;
  const hash = sha256(token);
  const { rows: [run] } = await db.query<Run>(
    "SELECT * FROM progressive_runs WHERE id = $1 AND expires_at > now()", [id]
  );
  if (!run || (hash !== run.leader_hash && hash !== run.hound_hash)) return;
  return { run, leader: hash === run.leader_hash };
}

export async function runRoutes(app: FastifyInstance) {
  app.addHook("onRequest", async (_request, reply) => {
    reply.header("Cache-Control", "private, no-store");
  });

  app.post("/runs", async (request, reply) => {
    const device = await requireDevice(request, reply);
    if (!device) return;
    const { recordingId } = z.object({ recordingId: z.string().uuid() }).strict().parse(request.body);
    const id = randomUUID();
    const leaderToken = createDeviceToken();
    const houndToken = createDeviceToken();
    const result = await db.query(
      `INSERT INTO progressive_runs (id, recording_id, leader_hash, hound_hash, sample_count)
       SELECT $1, r.id, $2, $3, count(*)::integer
       FROM raw_recordings r JOIN raw_samples s ON s.recording_id = r.id
       WHERE r.id = $4 AND r.device_id = $5
       GROUP BY r.id HAVING count(*) >= 2`,
      [id, sha256(leaderToken), sha256(houndToken), recordingId, device.id]
    );
    if (!result.rowCount) return reply.code(404).send({ error: "recording_unavailable" });
    return reply.code(201).send({ id, leaderToken, houndToken });
  });

  app.get("/runs/:id", async (request, reply) => {
    const session = await access(request);
    if (!session) return reply.code(403).send({ error: "run_unavailable" });
    const { run, leader } = session;
    const { after } = z.object({ after: z.coerce.number().int().min(0).default(0) }).parse(request.query);
    const end = leader ? run.sample_count : run.released;
    if (after > end) return reply.code(400).send({ error: "invalid_offset" });

    // Associate markers with their original fix, never a nearby pass on a different leg.
    const { rows } = await db.query<Coordinate & { waypoint: boolean; direction: string | null }>(
      `SELECT s.latitude, s.longitude, s.direction, EXISTS (
         SELECT 1 FROM raw_waypoint_observations w WHERE w.recording_id = s.recording_id
         AND w.observed_at = s.observed_at AND w.latitude = s.latitude AND w.longitude = s.longitude
       ) AS waypoint FROM raw_samples s
       WHERE s.recording_id = $1 AND s.sample_index >= $2 AND s.sample_index < $3
       ORDER BY s.sample_index`, [run.recording_id, after, end]
    );
    const points = rows.map(({ latitude, longitude, waypoint, direction }) => ({
      latitude, longitude, waypoint, direction: direction ?? undefined
    }));
    return { role: leader ? "leader" : "hound", released: run.released, points };
  });

  app.put("/runs/:id", async (request, reply) => {
    const session = await access(request);
    if (!session?.leader) return reply.code(403).send({ error: "leader_required" });
    const { run } = session;
    const { released } = z.object({
      released: z.number().int().min(0).max(run.sample_count)
    }).strict().parse(request.body);
    // A late or retried update must never hide a section already released.
    const result = await db.query<{ released: number }>(
      `UPDATE progressive_runs SET released = greatest(released, $2)
       WHERE id = $1 AND expires_at > now() RETURNING released`, [run.id, released]
    );
    if (!result.rows[0]) return reply.code(403).send({ error: "run_unavailable" });
    return result.rows[0];
  });

  app.delete("/runs/:id", async (request, reply) => {
    const session = await access(request);
    if (!session?.leader) return reply.code(403).send({ error: "leader_required" });
    await db.query("DELETE FROM progressive_runs WHERE id = $1", [session.run.id]);
    return reply.code(204).send();
  });
}
