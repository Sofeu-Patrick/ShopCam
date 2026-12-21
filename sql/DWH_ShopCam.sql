-- ============================================================================
-- PROJET D'ENTREPÔT DE DONNÉES : CAS SHOPCAM
-- Phase 3 : Script DDL de l'entrepôt cible DWH_ShopCam + 3 requêtes OLAP
-- Auteur  : SOFEU TAGNE Patrick Stéphane
-- SGBD    : MySQL 8.0 ou plus / MariaDB 10.5 ou plus (moteur InnoDB)
--
-- Modèle  : constellation de 2 tables de faits (Fact_Ventes, Fact_Livraisons)
--           et 6 dimensions (Temps, Client, Produit, Agence, Paiement, Transport).
--           Dimensions conformes : Dim_Temps, Dim_Client, Dim_Agence.
-- Conventions :
--   _sk = clé de substitution (surrogate key), générée par l'entrepôt
--   _nk = clé naturelle (natural key), reprise du système source
--   _dd = dimension dégénérée (identifiant conservé dans la table de faits)
-- ============================================================================

CREATE DATABASE IF NOT EXISTS DWH_ShopCam
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE DWH_ShopCam;
SET NAMES utf8mb4;   -- évite les problèmes d'accents (é) entre le client et le serveur

-- Suppression dans l'ordre inverse des dépendances (faits puis dimensions)
DROP TABLE IF EXISTS Fact_Livraisons;
DROP TABLE IF EXISTS Fact_Ventes;
DROP TABLE IF EXISTS Dim_Transport;
DROP TABLE IF EXISTS Dim_Paiement;
DROP TABLE IF EXISTS Dim_Agence;
DROP TABLE IF EXISTS Dim_Produit;
DROP TABLE IF EXISTS Dim_Client;
DROP TABLE IF EXISTS Dim_Temps;

-- ============================================================================
-- 1. TABLES DE DIMENSION
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Dim_Temps : générée par l'ETL (365 jours de 2026), clé au format AAAAMMJJ.
-- Hiérarchie : annee > trimestre > mois > jour.
-- Dimension à rôles multiples (date de commande, date de livraison).
-- ----------------------------------------------------------------------------
CREATE TABLE Dim_Temps (
    id_temps_sk      INT          NOT NULL,            -- ex. 20260110 ; -1 = date inconnue
    date_complete    DATE         NULL,
    jour             TINYINT      NULL,
    mois             TINYINT      NULL,
    nom_mois         VARCHAR(12)  NULL,
    trimestre        TINYINT      NULL,
    annee            SMALLINT     NULL,
    jour_semaine     TINYINT      NULL,                -- 1 = lundi ... 7 = dimanche
    nom_jour         VARCHAR(10)  NULL,
    est_weekend      TINYINT(1)   NOT NULL DEFAULT 0,
    libelle          VARCHAR(30)  NOT NULL,            -- ex. '10/01/2026' ou 'Date inconnue'
    CONSTRAINT pk_dim_temps     PRIMARY KEY (id_temps_sk),
    CONSTRAINT uq_dim_temps_dt  UNIQUE (date_complete),
    CONSTRAINT ck_temps_mois    CHECK (mois IS NULL OR mois BETWEEN 1 AND 12),
    CONSTRAINT ck_temps_trim    CHECK (trimestre IS NULL OR trimestre BETWEEN 1 AND 4),
    CONSTRAINT ck_temps_jour    CHECK (jour IS NULL OR jour BETWEEN 1 AND 31)
) ENGINE = InnoDB;

-- Membre « inconnu » : utilisé pour la date de livraison d'une commande
-- non encore livrée (cas de la commande 1012), afin d'éviter une clé NULL.
INSERT INTO Dim_Temps (id_temps_sk, libelle) VALUES (-1, 'Date inconnue');

-- ----------------------------------------------------------------------------
-- Dim_Client : SCD de type 2 (gérée par l'étape PDI « Dimension lookup/update »).
-- Attributs suivis en type 2 : segment, ville, quartier.
-- Attributs en type 1 (écrasés) : nom, date_inscription.
-- Hiérarchie géographique : ville > quartier > client.
-- ----------------------------------------------------------------------------
CREATE TABLE Dim_Client (
    id_client_sk     INT          NOT NULL AUTO_INCREMENT,
    id_client_nk     INT          NOT NULL,            -- Clients.id_client
    nom              VARCHAR(100) NULL,
    ville            VARCHAR(60)  NULL,
    quartier         VARCHAR(60)  NULL,
    segment          VARCHAR(30)  NULL,                -- Standard, VIP
    date_inscription DATE         NULL,
    version          INT          NOT NULL DEFAULT 1,  -- n° de version de la ligne
    date_debut       DATETIME     NOT NULL,            -- début de validité
    date_fin         DATETIME     NOT NULL,            -- fin de validité (2199-12-31 = ligne active)
    CONSTRAINT pk_dim_client       PRIMARY KEY (id_client_sk),
    CONSTRAINT uq_client_version   UNIQUE (id_client_nk, version),
    CONSTRAINT ck_client_validite  CHECK (date_fin >= date_debut),
    CONSTRAINT ck_client_segment   CHECK (segment IS NULL OR segment IN ('Standard', 'VIP'))
) ENGINE = InnoDB;

CREATE INDEX ix_client_nk_dates ON Dim_Client (id_client_nk, date_debut, date_fin);

-- ----------------------------------------------------------------------------
-- Dim_Produit : SCD de type 1 (étape PDI « Insert / Update » sur id_produit_nk).
-- Hiérarchie : categorie > sous_categorie > produit.
-- ----------------------------------------------------------------------------
CREATE TABLE Dim_Produit (
    id_produit_sk        INT           NOT NULL AUTO_INCREMENT,
    id_produit_nk        INT           NOT NULL,       -- Produits.id_prod
    sku                  VARCHAR(40)   NOT NULL,
    libelle              VARCHAR(150)  NOT NULL,
    sous_categorie       VARCHAR(60)   NOT NULL,
    categorie            VARCHAR(60)   NOT NULL,       -- casse normalisée par l'ETL
    prix_achat_unitaire  DECIMAL(12,2) NOT NULL,       -- FCFA
    CONSTRAINT pk_dim_produit    PRIMARY KEY (id_produit_sk),
    CONSTRAINT uq_produit_nk     UNIQUE (id_produit_nk),
    CONSTRAINT uq_produit_sku    UNIQUE (sku),
    CONSTRAINT ck_produit_prix   CHECK (prix_achat_unitaire >= 0)
) ENGINE = InnoDB;

-- ----------------------------------------------------------------------------
-- Dim_Agence : référentiel construit par l'ETL (pas de table source).
-- Hiérarchie : type_agence > ville > agence.
-- ----------------------------------------------------------------------------
CREATE TABLE Dim_Agence (
    id_agence_sk     INT          NOT NULL AUTO_INCREMENT,
    id_agence_nk     INT          NOT NULL,            -- Commandes.id_agence (1 à 4)
    nom_agence       VARCHAR(60)  NOT NULL,
    ville            VARCHAR(60)  NOT NULL,            -- 'En ligne' pour le site web
    type_agence      VARCHAR(20)  NOT NULL,            -- Physique, En ligne
    CONSTRAINT pk_dim_agence     PRIMARY KEY (id_agence_sk),
    CONSTRAINT uq_agence_nk      UNIQUE (id_agence_nk),
    CONSTRAINT ck_agence_type    CHECK (type_agence IN ('Physique', 'En ligne'))
) ENGINE = InnoDB;

-- ----------------------------------------------------------------------------
-- Dim_Paiement : valeurs distinctes de Commandes.mode_paiement.
-- Hiérarchie : famille_paiement > mode_paiement.
-- ----------------------------------------------------------------------------
CREATE TABLE Dim_Paiement (
    id_paiement_sk   INT          NOT NULL AUTO_INCREMENT,
    mode_paiement    VARCHAR(50)  NOT NULL,            -- clé naturelle
    famille_paiement VARCHAR(30)  NOT NULL,            -- Bancaire, Mobile, Espèces
    CONSTRAINT pk_dim_paiement   PRIMARY KEY (id_paiement_sk),
    CONSTRAINT uq_paiement_mode  UNIQUE (mode_paiement)
) ENGINE = InnoDB;

-- ----------------------------------------------------------------------------
-- Dim_Transport : couples distincts (transporteur, statut_livraison)
-- extraits de Logistique.csv.
-- ----------------------------------------------------------------------------
CREATE TABLE Dim_Transport (
    id_transport_sk  INT          NOT NULL AUTO_INCREMENT,
    transporteur     VARCHAR(60)  NOT NULL,
    statut_livraison VARCHAR(30)  NOT NULL,            -- Livrée, En transit
    CONSTRAINT pk_dim_transport  PRIMARY KEY (id_transport_sk),
    CONSTRAINT uq_transport      UNIQUE (transporteur, statut_livraison)
) ENGINE = InnoDB;

-- ============================================================================
-- 2. TABLES DE FAITS
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Fact_Ventes — grain : un produit dans une commande (une ligne de Lignes_Cmd).
-- Mesures additives en FCFA ; marge_nette = montant_ca_net - cout_achat_total.
-- ----------------------------------------------------------------------------
CREATE TABLE Fact_Ventes (
    id_cmd_dd            INT           NOT NULL,       -- n° de commande (dimension dégénérée)
    id_produit_sk        INT           NOT NULL,
    id_date_cmd_sk       INT           NOT NULL,
    id_client_sk         INT           NOT NULL,       -- version du client valide à la date de commande
    id_agence_sk         INT           NOT NULL,
    id_paiement_sk       INT           NOT NULL,
    qte                  INT           NOT NULL,
    prix_unitaire_vente  DECIMAL(12,2) NOT NULL,
    montant_brut         DECIMAL(14,2) NOT NULL,       -- qte * prix_unitaire_vente
    remise               DECIMAL(14,2) NOT NULL DEFAULT 0,
    montant_ca_net       DECIMAL(14,2) NOT NULL,       -- montant_brut - remise
    cout_achat_total     DECIMAL(14,2) NOT NULL,       -- qte * prix_achat_unitaire
    marge_nette          DECIMAL(14,2) NOT NULL,       -- montant_ca_net - cout_achat_total
    CONSTRAINT pk_fact_ventes       PRIMARY KEY (id_cmd_dd, id_produit_sk),
    CONSTRAINT fk_fv_produit        FOREIGN KEY (id_produit_sk)  REFERENCES Dim_Produit  (id_produit_sk),
    CONSTRAINT fk_fv_date_cmd       FOREIGN KEY (id_date_cmd_sk) REFERENCES Dim_Temps    (id_temps_sk),
    CONSTRAINT fk_fv_client         FOREIGN KEY (id_client_sk)   REFERENCES Dim_Client   (id_client_sk),
    CONSTRAINT fk_fv_agence         FOREIGN KEY (id_agence_sk)   REFERENCES Dim_Agence   (id_agence_sk),
    CONSTRAINT fk_fv_paiement       FOREIGN KEY (id_paiement_sk) REFERENCES Dim_Paiement (id_paiement_sk),
    CONSTRAINT ck_fv_qte            CHECK (qte > 0),
    CONSTRAINT ck_fv_remise         CHECK (remise >= 0 AND remise <= montant_brut),
    CONSTRAINT ck_fv_ca_net         CHECK (montant_ca_net = montant_brut - remise)
) ENGINE = InnoDB;

CREATE INDEX ix_fv_date    ON Fact_Ventes (id_date_cmd_sk);
CREATE INDEX ix_fv_client  ON Fact_Ventes (id_client_sk);
CREATE INDEX ix_fv_agence  ON Fact_Ventes (id_agence_sk);

-- ----------------------------------------------------------------------------
-- Fact_Livraisons — grain : une commande.
-- delai_livraison_jours = date_livraison - date_cmd (NULL si non livrée :
-- mesure non additive, analysée en moyenne / min / max).
-- ----------------------------------------------------------------------------
CREATE TABLE Fact_Livraisons (
    id_cmd_dd              INT           NOT NULL,     -- n° de commande (dimension dégénérée)
    id_date_cmd_sk         INT           NOT NULL,     -- rôle 1 de Dim_Temps
    id_date_livraison_sk   INT           NOT NULL,     -- rôle 2 de Dim_Temps (-1 si non livrée)
    id_client_sk           INT           NOT NULL,
    id_agence_sk           INT           NOT NULL,
    id_transport_sk        INT           NOT NULL,
    cout_livraison         DECIMAL(12,2) NOT NULL,     -- FCFA
    delai_livraison_jours  INT           NULL,         -- jours
    CONSTRAINT pk_fact_livraisons   PRIMARY KEY (id_cmd_dd),
    CONSTRAINT fk_fl_date_cmd       FOREIGN KEY (id_date_cmd_sk)       REFERENCES Dim_Temps     (id_temps_sk),
    CONSTRAINT fk_fl_date_livr      FOREIGN KEY (id_date_livraison_sk) REFERENCES Dim_Temps     (id_temps_sk),
    CONSTRAINT fk_fl_client         FOREIGN KEY (id_client_sk)         REFERENCES Dim_Client    (id_client_sk),
    CONSTRAINT fk_fl_agence         FOREIGN KEY (id_agence_sk)         REFERENCES Dim_Agence    (id_agence_sk),
    CONSTRAINT fk_fl_transport      FOREIGN KEY (id_transport_sk)      REFERENCES Dim_Transport (id_transport_sk),
    CONSTRAINT ck_fl_cout           CHECK (cout_livraison >= 0),
    CONSTRAINT ck_fl_delai          CHECK (delai_livraison_jours IS NULL OR delai_livraison_jours >= 0)
) ENGINE = InnoDB;

CREATE INDEX ix_fl_date_livr ON Fact_Livraisons (id_date_livraison_sk);
CREATE INDEX ix_fl_transport ON Fact_Livraisons (id_transport_sk);


-- ============================================================================
-- 3. REQUÊTES OLAP DE VALIDATION
--    (à exécuter après le chargement de l'entrepôt par les traitements PDI)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Requête 1 — Performance commerciale :
-- CA net, remises et marge par catégorie de produit et par agence,
-- avec sous-totaux par catégorie et total général (ROLLUP).
-- ----------------------------------------------------------------------------
SELECT
    COALESCE(p.categorie, 'TOTAL GÉNÉRAL')                           AS categorie,
    COALESCE(a.nom_agence, IF(p.categorie IS NULL, '', 'Sous-total')) AS agence,
    SUM(f.qte)                                                       AS quantite,
    SUM(f.montant_ca_net)                                            AS ca_net_fcfa,
    SUM(f.remise)                                                    AS remises_fcfa,
    SUM(f.marge_nette)                                               AS marge_fcfa,
    ROUND(100 * SUM(f.marge_nette) / SUM(f.montant_ca_net), 1)       AS taux_marge_pct
FROM Fact_Ventes f
JOIN Dim_Produit p ON p.id_produit_sk = f.id_produit_sk
JOIN Dim_Agence  a ON a.id_agence_sk  = f.id_agence_sk
GROUP BY p.categorie, a.nom_agence WITH ROLLUP;

-- ----------------------------------------------------------------------------
-- Requête 2 — Qualité logistique :
-- par transporteur, nombre de commandes, part livrée, délai moyen et maximal,
-- coût total et coût moyen de transport.
-- Le délai (non additif) est moyenné ; les commandes non livrées (délai NULL)
-- sont automatiquement exclues du calcul de AVG et MAX.
-- ----------------------------------------------------------------------------
SELECT
    COALESCE(t.transporteur, 'TOUS TRANSPORTEURS')                   AS transporteur,
    COUNT(*)                                                         AS nb_commandes,
    SUM(t.statut_livraison = 'Livrée')                               AS nb_livrees,
    ROUND(AVG(f.delai_livraison_jours), 2)                           AS delai_moyen_jours,
    MAX(f.delai_livraison_jours)                                     AS delai_max_jours,
    SUM(f.cout_livraison)                                            AS cout_total_fcfa,
    ROUND(AVG(f.cout_livraison), 0)                                  AS cout_moyen_fcfa
FROM Fact_Livraisons f
JOIN Dim_Transport t ON t.id_transport_sk = f.id_transport_sk
GROUP BY t.transporteur WITH ROLLUP;

-- ----------------------------------------------------------------------------
-- Requête 3 — Évolution de la clientèle (exploite l'historique SCD 2) :
-- CA net par trimestre et par segment du client AU MOMENT DE L'ACHAT,
-- avec la part de chaque segment dans le trimestre (fonction fenêtrée)
-- et le CA cumulé depuis le début de l'année.
-- ----------------------------------------------------------------------------
SELECT
    d.trimestre,
    c.segment                                                        AS segment_au_moment_achat,
    COUNT(DISTINCT f.id_cmd_dd)                                      AS nb_commandes,
    SUM(f.montant_ca_net)                                            AS ca_net_fcfa,
    ROUND(100 * SUM(f.montant_ca_net)
          / SUM(SUM(f.montant_ca_net)) OVER (PARTITION BY d.trimestre), 1) AS part_trimestre_pct,
    SUM(SUM(f.montant_ca_net)) OVER (ORDER BY d.trimestre, c.segment
                                     ROWS UNBOUNDED PRECEDING)       AS ca_cumule_fcfa
FROM Fact_Ventes f
JOIN Dim_Temps  d ON d.id_temps_sk  = f.id_date_cmd_sk
JOIN Dim_Client c ON c.id_client_sk = f.id_client_sk
GROUP BY d.trimestre, c.segment
ORDER BY d.trimestre, c.segment;

-- ============================================================================
-- Fin du script
-- ============================================================================
