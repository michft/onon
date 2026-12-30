ALTER TABLE raw_samples ADD COLUMN direction text
  CHECK (direction IN ('left', 'straight', 'right', 'uTurn'));
