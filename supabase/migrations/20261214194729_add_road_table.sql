BEGIN;

CREATE TABLE IF NOT EXISTS drumuri_nationale (
  id    uuid                              PRIMARY KEY DEFAULT gen_random_uuid(),
  nume  varchar(255)                      NOT NULL,
  tip   varchar(50)                       NOT NULL DEFAULT 'drum_national',
  geom  geometry(MultiLineString, 4326)   NOT NULL
);

CREATE INDEX IF NOT EXISTS gist_drumuri_geom ON drumuri_nationale USING GIST (geom);

CREATE CAST (varchar AS tip_obiectiv) WITH INOUT AS IMPLICIT;
CREATE CAST (text AS tip_obiectiv) WITH INOUT AS IMPLICIT;
CREATE CAST (varchar AS tip_punct_civilizatie) WITH INOUT AS IMPLICIT;
CREATE CAST (text AS tip_punct_civilizatie) WITH INOUT AS IMPLICIT;

COMMIT;
