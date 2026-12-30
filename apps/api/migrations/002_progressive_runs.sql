CREATE TABLE progressive_runs (
  id uuid PRIMARY KEY,
  recording_id uuid NOT NULL REFERENCES raw_recordings(id),
  leader_hash text NOT NULL UNIQUE,
  hound_hash text NOT NULL UNIQUE,
  sample_count integer NOT NULL CHECK (sample_count >= 2),
  released integer NOT NULL DEFAULT 0 CHECK (released BETWEEN 0 AND sample_count),
  expires_at timestamptz NOT NULL DEFAULT now() + interval '24 hours'
);
