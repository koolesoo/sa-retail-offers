PRAGMA foreign_keys = ON;

CREATE TABLE campaign_version (
  campaign_id TEXT NOT NULL,
  version INTEGER NOT NULL CHECK (version > 0),
  active INTEGER NOT NULL CHECK (active IN (0,1)),
  priority INTEGER NOT NULL,
  trigger_sku TEXT NOT NULL,
  offer_sku TEXT NOT NULL,
  price INTEGER NOT NULL CHECK (price >= 0),
  valid_from TEXT NOT NULL,
  valid_until TEXT NOT NULL CHECK (valid_until > valid_from),
  PRIMARY KEY (campaign_id,version)
);
CREATE UNIQUE INDEX one_active ON campaign_version(campaign_id) WHERE active=1;

CREATE TABLE receipt (
  receipt_id INTEGER PRIMARY KEY,
  terminal TEXT NOT NULL,
  customer_ref TEXT,
  group_name TEXT CHECK (group_name IN ('test','control')),
  revision INTEGER NOT NULL CHECK (revision > 0),
  status TEXT NOT NULL CHECK (status IN ('OPEN','PAYING','PAID')),
  total INTEGER NOT NULL CHECK (total >= 0),
  paid_at TEXT,
  CHECK ((status = 'PAID') = (paid_at IS NOT NULL))
);

CREATE TABLE decision (
  decision_id TEXT PRIMARY KEY NOT NULL,
  request_id TEXT NOT NULL UNIQUE,
  receipt_id INTEGER NOT NULL UNIQUE REFERENCES receipt(receipt_id),
  base_revision INTEGER NOT NULL,
  channel TEXT NOT NULL CHECK (channel='POS'),
  campaign_id TEXT,
  version INTEGER,
  state TEXT NOT NULL CHECK (state IN
   ('PENDING','SHOWN','APPLIED','DECLINED','DISABLED','NO_OFFER','TIMEOUT','ERROR','CANCELLED')),
  reason TEXT NOT NULL,
  started_at TEXT NOT NULL,
  elapsed_ms INTEGER CHECK (elapsed_ms >= 0),
  FOREIGN KEY (campaign_id,version) REFERENCES campaign_version(campaign_id,version),
  UNIQUE (receipt_id,decision_id),
  CHECK ((campaign_id IS NULL) = (version IS NULL)),
  CHECK (state NOT IN ('SHOWN','APPLIED','DECLINED') OR
    (campaign_id IS NOT NULL AND elapsed_ms IS NOT NULL AND elapsed_ms < 500))
);

CREATE TABLE receipt_line (
  receipt_id INTEGER NOT NULL REFERENCES receipt(receipt_id),
  line_no INTEGER NOT NULL,
  sku TEXT NOT NULL,
  qty INTEGER NOT NULL CHECK (qty > 0),
  unit_price INTEGER NOT NULL CHECK (unit_price >= 0),
  decision_id TEXT UNIQUE,
  PRIMARY KEY (receipt_id,line_no),
  FOREIGN KEY (receipt_id,decision_id) REFERENCES decision(receipt_id,decision_id),
  CHECK (decision_id IS NULL OR qty=1)
);

CREATE TABLE event (
  event_id TEXT PRIMARY KEY NOT NULL,
  receipt_id INTEGER NOT NULL REFERENCES receipt(receipt_id),
  decision_id TEXT,
  kind TEXT NOT NULL,
  occurred_at TEXT NOT NULL,
  payload TEXT NOT NULL DEFAULT '{}',
  sent_at TEXT,
  FOREIGN KEY (receipt_id,decision_id) REFERENCES decision(receipt_id,decision_id)
);
CREATE UNIQUE INDEX single_fact ON event(receipt_id,kind) WHERE kind IN
  ('offer_shown','offer_accepted','offer_declined','purchase_completed');

CREATE TABLE complaint (
  complaint_id TEXT PRIMARY KEY NOT NULL,
  receipt_id INTEGER NOT NULL REFERENCES receipt(receipt_id),
  category TEXT NOT NULL,
  received_at TEXT NOT NULL
);
