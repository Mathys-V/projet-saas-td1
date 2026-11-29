# MultiTask SaaS - Application de Gestion de Projet Multi-Entreprises
## TD1 : Architecture Distribuée MongoDB (Partie I & Partie II)

Application SaaS de gestion de projet (inspirée de Notion, ClickUp et Trello) reposant sur une **architecture MongoDB distribuée haute disponibilité** intégrant **Sharding horizontal**, **Replica Sets avec élection automatique (Failover)**, **routeur mongos unique** et **isolation multi-tenant stricte (RG-01)** sous Docker Compose.

---

## 🚀 Démarrage Rapide en Une Seule Commande

Conformément au sujet, **aucune installation locale (Node.js, npm, MongoDB) n'est requise**. L'ensemble du cluster distribué de 10 conteneurs s'orchestre automatiquement via :

```bash
docker compose up -d --build
```

### 🌐 Accès aux Services :
- **Application Web SaaS** : **[http://localhost:3000](http://localhost:3000)**
- **Routeur MongoDB mongos** : `mongodb://localhost:27017`
- **Shard 1 (shard1-1 Primary)** : `localhost:27018`
- **Shard 2 (shard2-1 Primary)** : `localhost:27028`
- **Config Server 1** : `localhost:27019`

Pour arrêter et nettoyer les conteneurs :
```bash
docker compose down
```

---

## 🏛️ Architecture Technique Distribuée (Partie II)

Le système implémente l'architecture officielle MongoDB Sharded Cluster :

```
                  ┌──────────────────────────────────────────────┐
                  │          Application Web Next.js             │
                  │             (saas_app : 3000)                │
                  └──────────────────────┬───────────────────────┘
                                         │  (mongodb://mongos:27017)
                                         ▼
                  ┌──────────────────────────────────────────────┐
                  │           Routeur Unique mongos              │
                  │           (saas_mongos : 27017)              │
                  └───────┬──────────────┬──────────────┬────────┘
                          │              │              │
       ┌──────────────────┘              │              └──────────────────┐
       ▼                                 ▼                                 ▼
┌────────────────────────┐    ┌────────────────────────┐    ┌────────────────────────┐
│ Config Replica Set     │    │ Shard 1 Replica Set    │    │ Shard 2 Replica Set    │
│ (configrs - 3 nœuds)   │    │ (shard1rs - 3 nœuds)   │    │ (shard2rs - 3 nœuds)   │
├────────────────────────┤    ├────────────────────────┤    ├────────────────────────┤
│ • configsvr1 (Primary) │    │ • shard1-1 (Primary)   │    │ • shard2-1 (Primary)   │
│ • configsvr2 (Second.) │    │ • shard1-2 (Second.)   │    │ • shard2-2 (Second.)   │
│ • configsvr3 (Second.) │    │ • shard1-3 (Second.)   │    │ • shard2-3 (Second.)   │
└────────────────────────┘    └────────────────────────┘    └────────────────────────┘
```

1. **Routeur `mongos`** : Point d'entrée unique de l'application SaaS, gère le routage transparent des requêtes.
2. **Serveurs de configuration (`configrs`)** : Replica Set de 3 membres hébergeant les métadonnées et la topologie des chunks.
3. **Deux Shards physiques (`shard1rs` et `shard2rs`)** : Chacun configuré en Replica Set de 3 nœuds (1 Primary + 2 Secondaries) pour la redondance et la montée en charge horizontale.
4. **Initialisation 100% Automatisée (`saas_cluster_init`)** :
   - Initialise les 3 Replica Sets (`configrs`, `shard1rs`, `shard2rs`).
   - Connecte les shards au cluster via `sh.addShard()`.
   - Active le sharding sur `saas_project_db`.
   - Sharde les collections clés (`tasks`, `activity_logs`, `projects`).
   - Injecte automatiquement le jeu d'essai multi-tenants (`fixtures.js`).
   - L'application démarre uniquement lorsque le cluster est prêt (`service_completed_successfully`).

---

## 🔑 Stratégie & Justification de la Clé de Sharding

### Clé choisie : `{ companyId: "hashed" }`

```javascript
sh.shardCollection("saas_project_db.tasks", { companyId: "hashed" });
```

### Justification :
1. **Éradication des Hotspots d'Écriture** : Le hachage disperse uniformément les nouvelles organisations sur l'ensemble de l'espace de hachage (distribution 50/50 entre `shard1rs` et `shard2rs`).
2. **Routage Ciblé (*Targeted Query*) vs Éparpillement (*Scatter-Gather*)** : Toutes les requêtes de notre SaaS filtrent par `companyId` (conformité RG-01). Le routeur `mongos` achemine ainsi chaque requête directement vers l'unique shard détenant les données du client sans interroger les autres shards.
3. **Colocalisation des Données d'une Organisation** : Toutes les tâches d'un client partagent le même hash et résident sur le même shard, permettant des agrégations NoSQL locales très rapides (`$facet`, `$group`).
4. **Intégrité Référentielle** : Les collections de métadonnées avec index uniques complexes (`users`, `companies`) sont conservées sur le shard primaire pour préserver la contrainte d'unicité de l'e-mail.

---

## 🧪 Protocoles de Démonstration (Évaluation du TD)

Des scripts automatisés prêts à l'emploi sont fournis pour valider instantanément tous les critères du sujet :

### 1. Démonstration de la Réplication (Redondance sur 3 Nœuds)
Prouve que les données insérées via `mongos` sont répliquées en temps réel sur les 3 nœuds du Replica Set :
```bash
# Sous Linux / macOS / Git Bash :
./scripts/test-replication.sh

# Sous Windows PowerShell :
powershell -ExecutionPolicy Bypass -File scripts\test-replication.ps1
```
*Résultat observé* : Le document inséré via `mongos` est immédiatement présent sur `shard1-1` (Primary), `shard1-2` (Secondary) et `shard1-3` (Secondary) avec `rs.secondaryOk()`.

---

### 2. Démonstration du Sharding (Répartition sur les 2 Shards)
Prouve la distribution effective des documents et l'efficacité des requêtes ciblées :
```bash
# Sous Linux / macOS / Git Bash :
./scripts/test-sharding.sh

# Sous Windows PowerShell :
powershell -ExecutionPolicy Bypass -File scripts\test-sharding.ps1
```
*Résultat observé* :
- `sh.status()` affiche les 2 shards rattachés.
- Les documents de `tasks` sont répartis entre `shard1rs` (6 tâches) et `shard2rs` (5 tâches).
- L'analyse d'exécution (`explain()`) confirme que les requêtes par `companyId` ciblent uniquement le shard concerné.

---

### 3. Démonstration de la Tolérance aux Pannes (Failover Automatique)
Prouve l'élection automatique d'un nouveau Primary après un crash et la reprise transparente des requêtes sans intervention manuelle :
```bash
# Sous Linux / macOS / Git Bash :
./scripts/test-failover.sh

# Sous Windows PowerShell :
powershell -ExecutionPolicy Bypass -File scripts\test-failover.ps1
```
*Résultat observé* :
1. Le Primary actuel de `shard1rs` est identifié et stoppé brutalement (`docker stop`).
2. Les deux Secondaries restants constatent la perte et élisent un **nouveau Primary en moins de 3 secondes**.
3. Une requête d'écriture et de lecture est envoyée via `mongos` : elle aboutit avec succès sans aucune interruption grâce à `retryWrites: true`.
4. Le conteneur stoppé est relancé : il réintègre le cluster en tant que `SECONDARY` et synchronise son oplog.

---

### 4. Audit Global de Santé du Cluster
Vérifie en un coup d'œil l'état de l'intégralité des 10 conteneurs :
```bash
# Sous Linux / macOS / Git Bash :
./scripts/verify-cluster.sh

# Sous Windows PowerShell :
powershell -ExecutionPolicy Bypass -File scripts\test-verify-cluster.ps1
```

---

## 📑 Livrables Inclus dans le Projet

1. **Spécification Technique Complète** :  
   👉 [`docs/SPECIFICATION_TECHNIQUE_PARTIE_2.md`](file:///c:/Users/Ethan/Documents/BUT-3-semestre-5/Base%20de%20Donn%C3%A9es/THIBAULT/projet-saas-mongodb/docs/SPECIFICATION_TECHNIQUE_PARTIE_2.md)  
   *Architecture détaillée, flux réseaux, protocole de consensus, justification de la clé de sharding et matrice des ports.*

2. **Courte Analyse des Résultats & Observations** :  
   👉 [`docs/ANALYSE_RESULTATS_PARTIE_2.md`](file:///c:/Users/Ethan/Documents/BUT-3-semestre-5/Base%20de%20Donn%C3%A9es/THIBAULT/projet-saas-mongodb/docs/ANALYSE_RESULTATS_PARTIE_2.md)  
   *Résultats réels mesurés lors des tests de réplication, de distribution des shards et de bascule lors d'une panne.*

3. **Archive ZIP Prête pour Rendu** :  
   👉 `projet-saas-mongodb-partie2.zip` (générée via `scripts/package-zip.ps1`).

---

## 🏢 Comptes & Données de Démonstration (Multi-Tenant)

Le cluster est initialisé avec 4 organisations réparties sur les 2 shards :

| Entreprise | Shard de Stockage | Collaborateur | E-mail | Rôle | Mot de passe |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **TechNova Solutions** | **Shard 1** | Alice Martin | `alice.martin@technova.io` | **ADMIN** | `password123` |
| **TechNova Solutions** | **Shard 1** | Lucas Bernard | `lucas.bernard@technova.io` | **MANAGER** | `password123` |
| **TechNova Solutions** | **Shard 1** | Chloé Dubois | `chloe.dubois@technova.io` | **MEMBER** | `password123` |
| **GreenLogistique** | **Shard 2** | Marc Lefèvre | `marc.lefevre@greenlog.fr` | **ADMIN** | `password123` |
| **GreenLogistique** | **Shard 2** | Sarah Koné | `sarah.kone@greenlog.fr` | **MEMBER** | `password123` |
| **CloudSphere Systems**| **Shard 2** | Julien Mercier | `julien.mercier@cloudsphere.com`| **ADMIN** | `password123` |
| **BioData Analytics** | **Shard 1** | Elena Rostova | `elena.rostova@biodata.eu` | **ADMIN** | `password123` |

> 💡 **Mode Démo** : Un bouton « Mode Démo » sur la page de connexion permet de basculer instantanément d'une organisation à l'autre pour tester le cloisonnement et voir les données distribuées sur les shards.
