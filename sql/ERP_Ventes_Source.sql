-- ============================================================================
-- BASE SOURCE OLTP : ERP_Ventes (Cas pratique ShopCam)
-- Compatible MySQL / MariaDB / PostgreSQL
-- ============================================================================

DROP TABLE IF EXISTS Lignes_Cmd;
DROP TABLE IF EXISTS Commandes;
DROP TABLE IF EXISTS Produits;
DROP TABLE IF EXISTS Clients;

CREATE TABLE Clients (
    id_client        INT PRIMARY KEY,
    nom              VARCHAR(100) NOT NULL,
    ville            VARCHAR(60) NOT NULL,
    quartier         VARCHAR(60) NOT NULL,
    segment          VARCHAR(30) NOT NULL, -- Standard, VIP
    date_inscription DATE NOT NULL
);

CREATE TABLE Produits (
    id_prod              INT PRIMARY KEY,
    sku                  VARCHAR(40) NOT NULL,
    libelle              VARCHAR(150) NOT NULL,
    categorie            VARCHAR(60) NOT NULL,
    sous_categorie       VARCHAR(60) NOT NULL,
    prix_achat_unitaire  DECIMAL(12,2) NOT NULL
);

CREATE TABLE Commandes (
    id_cmd          INT PRIMARY KEY,
    date_cmd        DATE NOT NULL,
    date_livraison  DATE NULL,
    id_client       INT NOT NULL,
    id_agence       INT NOT NULL, -- 1: Yaoundé, 2: Douala, 3: Bafoussam, 4: Web
    mode_paiement   VARCHAR(50) NOT NULL,
    FOREIGN KEY (id_client) REFERENCES Clients(id_client)
);

CREATE TABLE Lignes_Cmd (
    id_cmd               INT NOT NULL,
    id_prod              INT NOT NULL,
    qte                  INT NOT NULL,
    prix_unitaire_vente  DECIMAL(12,2) NOT NULL,
    remise               DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    PRIMARY KEY (id_cmd, id_prod),
    FOREIGN KEY (id_cmd) REFERENCES Commandes(id_cmd),
    FOREIGN KEY (id_prod) REFERENCES Produits(id_prod)
);

-- ============================================================================
-- INSERTION DES DONNÉES DE TEST (Prix en FCFA)
-- ============================================================================

INSERT INTO Clients (id_client, nom, ville, quartier, segment, date_inscription) VALUES
(101, 'Kamga Jean-Paul',     'Yaoundé',   'Bastos',       'VIP',      '2025-02-10'),
(102, 'Ngono Mireille',      'Yaoundé',   'Ngoa-Ekellé',  'Standard', '2025-05-18'),
(103, 'Tchouameni Boris',    'Douala',    'Bonapriso',    'VIP',      '2025-01-12'),
(104, 'Fotsing Clarisse',    'Bafoussam', 'Tamdja',       'Standard', '2025-08-03'),
(105, 'Mbarga Alain',        'Yaoundé',   'Mvan',         'Standard', '2025-11-20'),
(106, 'Ndjock Estelle',      'Douala',    'Akwa',         'VIP',      '2025-03-25'),
(107, 'Abega Rodrigue',      'Yaoundé',   'Biyem-Assi',   'Standard', '2026-01-14'),
(108, 'Kouam Sandrine',      'Bafoussam', 'Djeleng',      'Standard', '2026-02-02');

INSERT INTO Produits (id_prod, sku, libelle, categorie, sous_categorie, prix_achat_unitaire) VALUES
(1, 'ELC-TV-001', 'Téléviseur Smart LED 55 pouces',   'Électronique',   'Télévision',      210000.00),
(2, 'ELC-SM-002', 'Smartphone Galaxy A55 128Go',      'Électronique',   'Téléphonie',      165000.00),
(3, 'ELC-PC-003', 'Ordinateur Portable ProBook 15',   'Informatique',   'PC Portables',    320000.00),
(4, 'ELC-AC-004', 'Écouteurs Sans Fil Bluetooth',     'Électronique',   'Audio',            15000.00),
(5, 'ELM-FR-005', 'Réfrigérateur Combiné 300L',       'Électroménager', 'Froid',           240000.00),
(6, 'ELM-CL-006', 'Climatiseur Split 1.5 CV',         'Électroménager', 'Climatisation',   185000.00),
(7, 'ELM-CU-007', 'Micro-ondes Digital 25L',          'Électroménager', 'Cuisson',          45000.00),
(8, 'INF-IM-008', 'Imprimante Multifonction Wi-Fi',   'Informatique',   'Périphériques',    75000.00);

INSERT INTO Commandes (id_cmd, date_cmd, date_livraison, id_client, id_agence, mode_paiement) VALUES
(1001, '2026-01-10', '2026-01-12', 101, 1, 'Carte Bancaire'),
(1002, '2026-01-15', '2026-01-18', 102, 1, 'Mobile Money'),
(1003, '2026-02-04', '2026-02-05', 103, 2, 'Virement'),
(1004, '2026-02-20', '2026-02-24', 104, 3, 'Espèces'),
(1005, '2026-03-11', '2026-03-13', 105, 4, 'Mobile Money'),
(1006, '2026-04-08', '2026-04-10', 106, 2, 'Carte Bancaire'),
(1007, '2026-05-14', '2026-05-19', 107, 4, 'Mobile Money'),
(1008, '2026-06-22', '2026-06-23', 101, 1, 'Carte Bancaire'),
(1009, '2026-07-09', '2026-07-12', 108, 3, 'Espèces'),
(1010, '2026-08-17', '2026-08-19', 102, 4, 'Mobile Money'),
(1011, '2026-09-25', '2026-09-28', 103, 2, 'Virement'),
(1012, '2026-10-30', NULL,         106, 4, 'Carte Bancaire'); -- Commande en cours (non livrée)

INSERT INTO Lignes_Cmd (id_cmd, id_prod, qte, prix_unitaire_vente, remise) VALUES
(1001, 1, 1, 265000.00, 15000.00),
(1001, 4, 2,  25000.00,     0.00),
(1002, 2, 1, 205000.00,  5000.00),
(1003, 3, 2, 395000.00, 30000.00),
(1003, 8, 1,  98000.00,     0.00),
(1004, 5, 1, 295000.00, 10000.00),
(1005, 7, 1,  62000.00,  2000.00),
(1005, 4, 1,  25000.00,     0.00),
(1006, 6, 2, 235000.00, 20000.00),
(1007, 2, 1, 205000.00,     0.00),
(1008, 3, 1, 395000.00, 15000.00),
(1008, 4, 2,  25000.00,  5000.00),
(1009, 7, 2,  62000.00,  4000.00),
(1010, 1, 1, 265000.00, 10000.00),
(1011, 5, 1, 295000.00, 15000.00),
(1011, 6, 1, 235000.00,     0.00),
(1012, 2, 2, 205000.00, 20000.00);
