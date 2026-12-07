BEGIN;

CREATE EXTENSION IF NOT EXISTS postgis;

CREATE TYPE rol_utilizator      AS ENUM ('utilizator', 'moderator', 'admin');
CREATE TYPE tip_obiectiv        AS ENUM ('sat', 'conac', 'biserica');
CREATE TYPE status_traseu       AS ENUM ('in_asteptare', 'validat', 'respins');
CREATE TYPE tip_obstacol        AS ENUM ('drum_blocat', 'pod_deteriorat', 'vegetatie', 'teren_privat', 'alt');
CREATE TYPE tip_punct_civilizatie AS ENUM ('cazare', 'restaurant', 'magazin', 'statie_transport', 'spital');

CREATE TABLE utilizatori (
  id           uuid             PRIMARY KEY DEFAULT gen_random_uuid(),
  nume         varchar(50)      NOT NULL,
  email        varchar(254)     NOT NULL,
  parola_hash  text             NOT NULL,
  rol          rol_utilizator   NOT NULL DEFAULT 'utilizator',
  blocat       boolean          NOT NULL DEFAULT false,
  creat_la     timestamptz      NOT NULL DEFAULT now(),
  CONSTRAINT uq_utilizatori_email UNIQUE (email)
);

CREATE TABLE obiective (
  id             uuid                    PRIMARY KEY DEFAULT gen_random_uuid(),
  nume           varchar(255)            NOT NULL,
  tip            tip_obiectiv            NOT NULL,
  judet          varchar(100)            NOT NULL,
  descriere      text,
  stare_actuala  text,
  geom           geometry(Point, 4326)   NOT NULL
);

CREATE INDEX gist_obiective_geom ON obiective USING GIST (geom);

CREATE TABLE date_demografice (
  id           uuid     PRIMARY KEY DEFAULT gen_random_uuid(),
  obiectiv_id  uuid     NOT NULL REFERENCES obiective (id) ON DELETE CASCADE ON UPDATE CASCADE,
  an           integer  NOT NULL,
  populatie    integer  NOT NULL CHECK (populatie >= 0),
  sursa        text
);

CREATE INDEX idx_demografice_obiectiv_an ON date_demografice (obiectiv_id, an);

CREATE TABLE evenimente_istorice (
  id           uuid          PRIMARY KEY DEFAULT gen_random_uuid(),
  obiectiv_id  uuid          NOT NULL REFERENCES obiective (id) ON DELETE CASCADE ON UPDATE CASCADE,
  ordine       integer       NOT NULL,
  titlu        varchar(255)  NOT NULL,
  text         text,
  an           integer,
  imagine_url  text
);

CREATE INDEX idx_evenimente_obiectiv_ordine ON evenimente_istorice (obiectiv_id, ordine);

CREATE TABLE trasee (
  id             uuid                         PRIMARY KEY DEFAULT gen_random_uuid(),
  obiectiv_id    uuid                         NOT NULL REFERENCES obiective (id)   ON DELETE CASCADE  ON UPDATE CASCADE,
  utilizator_id  uuid                         NOT NULL REFERENCES utilizatori (id) ON DELETE RESTRICT ON UPDATE CASCADE,
  validat_de     uuid                         REFERENCES utilizatori (id)          ON DELETE SET NULL ON UPDATE CASCADE,
  status         status_traseu                NOT NULL DEFAULT 'in_asteptare',
  geom           geometry(LineString, 4326)   NOT NULL
);

CREATE INDEX idx_trasee_obiectiv    ON trasee (obiectiv_id);
CREATE INDEX gist_trasee_geom       ON trasee USING GIST (geom);


CREATE TABLE obstacole (
  id             uuid                    PRIMARY KEY DEFAULT gen_random_uuid(),
  traseu_id      uuid                    NOT NULL REFERENCES trasee (id)      ON DELETE CASCADE  ON UPDATE CASCADE,
  utilizator_id  uuid                    NOT NULL REFERENCES utilizatori (id) ON DELETE RESTRICT ON UPDATE CASCADE,
  tip            tip_obstacol            NOT NULL,
  activ          boolean                 NOT NULL DEFAULT true,
  geom           geometry(Point, 4326)   NOT NULL
);

CREATE INDEX idx_obstacole_traseu      ON obstacole (traseu_id);
CREATE INDEX gist_obstacole_geom       ON obstacole USING GIST (geom);

CREATE TABLE documentari (
  id             uuid  PRIMARY KEY DEFAULT gen_random_uuid(),
  obiectiv_id    uuid  NOT NULL REFERENCES obiective (id)   ON DELETE CASCADE  ON UPDATE CASCADE,
  utilizator_id  uuid  NOT NULL REFERENCES utilizatori (id) ON DELETE RESTRICT ON UPDATE CASCADE,
  data_vizitei   date  NOT NULL,
  stare          text
);

CREATE INDEX idx_documentari_obiectiv    ON documentari (obiectiv_id);

CREATE TABLE fotografii (
  id              uuid  PRIMARY KEY DEFAULT gen_random_uuid(),
  documentare_id  uuid  NOT NULL REFERENCES documentari (id) ON DELETE CASCADE ON UPDATE CASCADE,
  url             text  NOT NULL
);

CREATE INDEX idx_fotografii_documentare ON fotografii (documentare_id);


CREATE TABLE puncte_civilizatie (
  id    uuid                    PRIMARY KEY DEFAULT gen_random_uuid(),
  tip   tip_punct_civilizatie   NOT NULL,
  nume  varchar(255)            NOT NULL,
  geom  geometry(Point, 4326)   NOT NULL
);

CREATE INDEX gist_puncte_geom      ON puncte_civilizatie USING GIST (geom);

COMMIT;
