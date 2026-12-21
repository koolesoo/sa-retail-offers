-- Начальное состояние. Выполнить один раз на пустой схеме.
PRAGMA foreign_keys = ON;
BEGIN;
INSERT INTO campaign_version VALUES
('K7',3,1,10,'COFFEE','COOKIE',8000,'2026-12-01T00:00:00Z','2027-01-01T00:00:00Z');
INSERT INTO receipt VALUES (1042,'POS-1','C17','test',1,'OPEN',60000,NULL);
INSERT INTO receipt_line VALUES (1042,1,'COFFEE',1,60000,NULL);
COMMIT;
