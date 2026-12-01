-- Lab 7 : Transactions, Verrouillage et Sécurité
DROP DATABASE IF EXISTS lab7_transactions;
CREATE DATABASE lab7_transactions;
USE lab7_transactions;

-- Tables de l'énoncé du Lab 7
CREATE TABLE comptes (
    id_compte INT PRIMARY KEY,
    id INT,
    solde DECIMAL(10,2)
);

CREATE TABLE clients (
    id INT PRIMARY KEY,
    nom VARCHAR(100),
    dernier_achat DATETIME
);

CREATE TABLE commandes (
    id INT PRIMARY KEY AUTO_INCREMENT,
    id_client INT,
    montant DECIMAL(10,2),
    date_commande DATE
);

-- Exemple d'atomicité (ACID)
START TRANSACTION;
INSERT INTO commandes (id_client, montant) VALUES (1, 500);
UPDATE stock SET quantite = quantite - 1 WHERE id_produit = 10;
COMMIT;

-- Vérification des résultats
SELECT * FROM commandes;
SELECT * FROM stock;
CREATE TABLE stock (
    id_produit INT PRIMARY KEY,
    quantite INT
);

CREATE TABLE produits (
    id INT PRIMARY KEY,
    nom VARCHAR(100),
    prix DECIMAL(10,2)
);

-- Données initiales
INSERT INTO comptes (id_compte, id, solde) VALUES (1, 1, 500.00), (2, 2, 300.00);
INSERT INTO clients (id, nom) VALUES (1, 'Client Test');
INSERT INTO stock (id_produit, quantite) VALUES (10, 50);
INSERT INTO produits (id, nom, prix) VALUES (1, 'Produit A', 100.00);

-- Début de la transaction (Virement bancaire)
START TRANSACTION;

-- Opérations
UPDATE comptes SET solde = solde - 100 WHERE id_compte = 1;
UPDATE comptes SET solde = solde + 100 WHERE id_compte = 2;

-- Confirmation
COMMIT;

SELECT * FROM comptes; 

-- Exemple concret : gestion des erreurs et ROLLBACK
START TRANSACTION;

-- Vérification préalable
SELECT COUNT(*) INTO @v_count FROM clients WHERE id = 1;

-- Opérations principales
INSERT INTO commandes (id_client, date_commande) VALUES (1, NOW());
UPDATE clients SET dernier_achat = NOW() WHERE id = 1;

-- Simulation d'une erreur : on annule la transaction
ROLLBACK;

-- Vérification que l'insertion a bien été annulée
SELECT * FROM commandes;
SELECT * FROM clients; 

-- Configuration du niveau d'isolation READ COMMITTED
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

START TRANSACTION;
SELECT solde FROM comptes WHERE id = 1;
COMMIT; 

-- Configuration du niveau Read Uncommitted
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

START TRANSACTION;
SELECT solde FROM comptes WHERE id = 1; -- Lit 400.00

-- Simulation d'une modification non commitée suivie d'un ROLLBACK
UPDATE comptes SET solde = 200 WHERE id = 1;
SELECT solde FROM comptes WHERE id = 1; -- Valeur temporaire non validée : 200.00
ROLLBACK; -- Annulation : la valeur revient à 400.00

SELECT solde FROM comptes WHERE id = 1; 


-- Exemple avec Repeatable Read (sujet aux phantom reads dans le standard SQL)
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;

START TRANSACTION;
SELECT * FROM commandes WHERE date_commande > '2023-01-01';
COMMIT;

-- Solution : Passage au niveau le plus strict SERIALIZABLE
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

START TRANSACTION;
INSERT INTO commandes (id_client, montant, date_commande) VALUES (1, 250.00, '2023-02-01');
SELECT * FROM commandes WHERE date_commande > '2023-01-01';
COMMIT; 

-- Verrou explicite
START TRANSACTION;

-- Verrou partagé pour lecture (Shared Lock - S)
SELECT * FROM comptes WHERE id = 1 FOR SHARE;

-- Verrou exclusif pour écriture (Exclusive Lock - X)
SELECT * FROM comptes WHERE id = 1 FOR UPDATE;

-- Modifie la ligne verrouillée
UPDATE comptes SET solde = solde - 50 WHERE id = 1;

COMMIT; -- Libère le verrou

SELECT * FROM comptes WHERE id = 1; 


-- Stratégie de prévention des deadlocks : accès ordonné par id croissant
START TRANSACTION;

-- Toujours traiter les comptes dans le même ordre (id = 1 puis id = 2)
UPDATE comptes SET solde = solde - 10 WHERE id = 1;
UPDATE comptes SET solde = solde + 10 WHERE id = 2;

COMMIT;

SELECT * FROM comptes;

USE lab7_transactions;

-- Sécurité : créer la table produits si elle n'existe pas encore
CREATE TABLE IF NOT EXISTS produits (
    id INT PRIMARY KEY,
    nom VARCHAR(100),
    prix DECIMAL(10,2)
);

INSERT IGNORE INTO produits (id, nom, prix) VALUES (1, 'Produit A', 100.00);

USE lab7_transactions;

-- Sécurité : créer la table produits si elle n'existe pas encore
CREATE TABLE IF NOT EXISTS produits (
    id INT PRIMARY KEY,
    nom VARCHAR(100),
    prix DECIMAL(10,2)
);

INSERT IGNORE INTO produits (id, nom, prix) VALUES (1, 'Produit A', 100.00);

-- 1. Lecture et calcul métier hors transaction (transaction courte)
SELECT prix INTO @ancien_prix FROM produits WHERE id = 1;
SET @nouveau_prix = @ancien_prix + 20.00;

-- 2. Transaction courte avec SAVEPOINT
START TRANSACTION;

UPDATE produits SET prix = @nouveau_prix WHERE id = 1;
SAVEPOINT sp1;

-- Opération risquée simulée
UPDATE produits SET prix = 999.00 WHERE id = 1;

-- En cas d'erreur, retour au point de sauvegarde sp1
ROLLBACK TO sp1;

COMMIT;

SELECT * FROM produits; 

USE lab7_transactions;

-- Nettoyage préalable si re-exécution
DROP USER IF EXISTS 'app_user'@'localhost', 'report_user'@'localhost';
DROP ROLE IF EXISTS 'role_lecteur', 'role_ecrivain';

-- 1. Création des utilisateurs
CREATE USER 'app_user'@'localhost' IDENTIFIED BY 'MotDePasseFort1!';
CREATE USER 'report_user'@'localhost' IDENTIFIED BY 'MotDePasseFort2!';

-- 2. Création des rôles
CREATE ROLE 'role_lecteur', 'role_ecrivain';

-- 3. Attribution des privilèges aux rôles
GRANT SELECT ON lab7_transactions.* TO 'role_lecteur';
GRANT SELECT, INSERT, UPDATE ON lab7_transactions.* TO 'role_ecrivain';

-- 4. Affectation des rôles aux utilisateurs
GRANT 'role_lecteur' TO 'report_user'@'localhost';
GRANT 'role_ecrivain' TO 'app_user'@'localhost';

-- Vérification des utilisateurs et rôles créés
SELECT User, Host FROM mysql.user WHERE User IN ('app_user', 'report_user', 'role_lecteur', 'role_ecrivain'); 


USE lab7_transactions;

-- 1. Attribution granulaire des privilèges sur des tables spécifiques
GRANT SELECT ON lab7_transactions.clients TO 'app_user'@'localhost';
GRANT SELECT, INSERT, UPDATE ON lab7_transactions.commandes TO 'app_user'@'localhost';

-- 2. Retirer un privilège spécifique (REVOKE)
REVOKE INSERT ON lab7_transactions.commandes FROM 'app_user'@'localhost';

-- 3. Audit : Consultation des privilèges accordés
SHOW GRANTS FOR 'app_user'@'localhost';
SHOW GRANTS FOR 'report_user'@'localhost'; 