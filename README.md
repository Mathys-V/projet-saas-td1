# MultiTask SaaS - Application de Gestion de Projet Multi-Entreprises
## TD1 : Architecture Distribuée MongoDB (Partie I & Partie II)

Application SaaS de gestion de projet (inspirée de Notion, ClickUp et Trello) reposant sur une **architecture MongoDB distribuée haute disponibilité** intégrant **Sharding horizontal**, **Replica Sets avec élection automatique (Failover)**, **routeur `mongos` unique** et **isolation multi-tenant stricte (RG-01)** sous Docker Compose.

---

## 🚀 Démarrage Rapide en Une Seule Commande

Conformément au sujet, **aucune installation locale (Node.js, npm, MongoDB) n'est requise**. L'ensemble du cluster distribué de **12 conteneurs** (10 nœuds MongoDB + 1 conteneur d'initialisation éphémère + 1 application Next.js) s'orchestre automatiquement via :

```bash
docker compose up -d --build
```

### 🌐 Accès aux Services :
- **Application Web SaaS** : **[http://localhost:3000](http://localhost:3000)**
- **Routeur MongoDB `mongos`** : `mongodb://localhost:27017`
- **Shard 1 (`shard1-1`)** : `localhost:27018` *(exposé pour inspection)*
- **Shard 2 (`shard2-1`)** : `localhost:27028` *(exposé pour inspection)*
- **Config Server 1 (`configsvr1`)** : `localhost:27019` *(exposé pour inspection)*

Pour arrêter les conteneurs :
```bash
docker compose down
```

Pour repartir d'une base vierge (supprime aussi les volumes) :
```bash
docker compose down -v
```

---

## 🏛️ Architecture Technique Distribuée (Partie II)

Le système implémente l'architecture officielle MongoDB Sharded Cluster sur le réseau privé Docker **`saas_mongo_net`** (`driver: bridge`) :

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
3. **Deux Shards physiques (`shard1rs` et `shard2rs`)** : Chacun configuré en Replica Set de 3 nœuds (1 Primary + 2 Secondaries) avec volumes Docker persistants.
4. **Initialisation 100 % Automatisée (`saas_cluster_init`)** :
   - Initialise les 3 Replica Sets (`configrs`, `shard1rs`, `shard2rs`).
   - Rattache les shards au cluster via `sh.addShard()`.
   - Active le sharding sur `saas_project_db` et sharde les collections `tasks`, `activity_logs` et `projects` sur `{ companyId: "hashed" }`.
   - Injecte automatiquement les fixtures multi-tenants (`scripts/fixtures.js`).
   - L'application démarre uniquement une fois le cluster prêt (`condition: service_completed_successfully`).

---

## 🔑 Stratégie & Justification de la Clé de Sharding

### Clé choisie : `{ companyId: "hashed" }`

```javascript
sh.shardCollection("saas_project_db.tasks", { companyId: "hashed" });
sh.shardCollection("saas_project_db.activity_logs", { companyId: "hashed" });
sh.shardCollection("saas_project_db.projects", { companyId: "hashed" });
```

### Justification :
1. **Éradication des Hotspots d'Écriture** : Le hachage disperse uniformément les organisations sur les shards disponibles (équilibrage mesuré **50 % / 50 %** sur 500 documents).
2. **Routage Ciblé (*Targeted Query*) vs *Scatter-Gather*** : Toutes les requêtes applicatives filtrent obligatoirement par `companyId` (RG-01). Le routeur `mongos` route chaque requête vers l'unique shard concerné.
3. **Colocalisation des Données d'une Organisation** : Toutes les tâches d'une entreprise résident sur le même shard, permettant des agrégations locales rapides (`aggregate()` + `$facet`).
4. **Intégrité des Index Uniques** : Les collections de métadonnées avec contraintes d'unicité (`users`, `companies`) restent non shardées sur le shard primaire.
5. **Limite & évolution future** : En très grande échelle (risque de *jumbo chunk* pour un très gros client), la clé peut évoluer vers une clé composée `{ companyId: "hashed", _id: 1 }`.

---

## 🧪 Scripts de Démonstration & Validation

Des scripts automatisés prêts à l'emploi (Linux/macOS et Windows PowerShell) sont fournis dans `scripts/` :

### 1. Audit Global de Santé du Cluster
```bash
# Linux / macOS :
./scripts/verify-cluster.sh

# Windows PowerShell :
powershell -ExecutionPolicy Bypass -File scripts\verify-cluster.ps1
```

### 2. Démonstration de la Réplication (3 copies)
```bash
# Linux / macOS :
./scripts/test-replication.sh

# Windows PowerShell :
powershell -ExecutionPolicy Bypass -File scripts\test-replication.ps1
```
*Résultat observé* : Le document inséré via `mongos` est automatiquement détecté sur son shard cible et confirmé présent sur les **3 membres** (1 Primary + 2 Secondaries).

### 3. Démonstration du Sharding (Répartition effective)
```bash
# Linux / macOS :
./scripts/test-sharding.sh

# Windows PowerShell :
powershell -ExecutionPolicy Bypass -File scripts\test-sharding.ps1
```
*Résultat observé* : Les 11 tâches des fixtures sont réparties entre `shard1rs` (**4 tâches — 36,36 %**, 2 chunks) et `shard2rs` (**7 tâches — 63,63 %**, 2 chunks).

### 4. Démonstration du Failover Automatique (Tolérance aux pannes)
```bash
# Linux / macOS :
./scripts/test-failover.sh

# Windows PowerShell :
powershell -ExecutionPolicy Bypass -File scripts\test-failover.ps1
```
*Résultat observé* :
1. Arrêt brutal du Primary `saas_shard1_1` (`docker stop`).
2. Élection automatique d'un nouveau Primary (`shard1-2:27018`) en **~13,5 s** sans intervention humaine.
3. Écriture/lecture via `mongos` et appel HTTP `http://localhost:3000/api/tasks` en **HTTP 200** (grâce à `serverSelectionTimeoutMS: 15000`, `retryWrites: true`, `retryReads: true`).
4. Redémarrage de `saas_shard1_1` : réintégration automatique en tant que `SECONDARY` avec resynchronisation de l'oplog.

### 5. Benchmark de Performances & Disponibilité
```bash
# Linux / macOS :
./scripts/test-performance.sh

# Windows PowerShell :
powershell -ExecutionPolicy Bypass -File scripts\test-performance.ps1
```
*Résultats observés* :
- Insertion de 500 tâches réparties sur 4 entreprises : **250 docs (50 %) sur Shard 1 / 250 docs (50 %) sur Shard 2**.
- Latence `/api/tasks` (Targeted Query) : **85,2 ms** en moyenne (20/20 HTTP 200).
- Latence `/api/analytics` (Pipeline `$facet`) : **28,9 ms** en moyenne (10/10 HTTP 200).
- Disponibilité HTTP lors de l'extinction du Primary : **15/15 requêtes HTTP 200 (100 %)**.

---

## 🏢 Comptes & Données de Démonstration (Multi-Tenant)

Le cluster est initialisé avec 4 organisations multi-tenants (mot de passe commun : `password123`) :

| Entreprise | Collaborateur | E-mail | Rôle |
| :--- | :--- | :--- | :--- |
| **TechNova Solutions** | Alice Martin | `alice.martin@technova.io` | **ADMIN** |
| **TechNova Solutions** | Lucas Bernard | `lucas.bernard@technova.io` | **MANAGER** |
| **TechNova Solutions** | Chloé Dubois | `chloe.dubois@technova.io` | **MEMBER** |
| **GreenLogistique** | Marc Lefèvre | `marc.lefevre@greenlog.fr` | **ADMIN** |
| **GreenLogistique** | Sarah Koné | `sarah.kone@greenlog.fr` | **MEMBER** |
| **CloudSphere Systems** | Julien Mercier | `julien.mercier@cloudsphere.com` | **ADMIN** |
| **BioData Analytics** | Elena Rostova | `elena.rostova@biodata.eu` | **ADMIN** |

> 💡 **Mode Démo** : Un bouton « Mode Démo » sur la page de connexion permet de basculer instantanément d'une organisation à l'autre pour tester le cloisonnement multi-tenant (RG-01).
