# Spécification Technique d'Architecture Distribuée MongoDB (Partie II)
## Plateforme SaaS Multi-Tenant : Haute Disponibilité, Sharding & Tolérance aux Pannes

---

## 1. Contexte & Enjeux Scale-Up

Dans le cadre du passage à l'échelle (scale-up) de notre plateforme SaaS de gestion de projets, les volumes de données et le nombre d'organisations clientes augmentent significativement. Deux problématiques d'infrastructure majeures ont été résolues :
1. **La Haute Disponibilité (High Availability)** : Éliminer tout point unique de défaillance (*Single Point of Failure* - SPoF). Le service doit absorber la perte d'un serveur physique sans interruption de service et sans perte de données.
2. **La Montée en Charge Horizontale (Scalability)** : Répartir les volumes de données et le débit de requêtes de lecture/écriture sur plusieurs serveurs physiques via le partitionnement horizontal (*Sharding*).

L'architecture applicative développée en Partie I est **préservée à 100%**, la couche de persistance évoluant vers un **cluster MongoDB distribué de 10 instances conteneurisées**.

---

## 2. Architecture Globale du Cluster Distribué

Le cluster s'articule autour de 4 composants distribués standard de MongoDB :

```mermaid
flowchart TD
    subgraph Client["Application Web & Clients"]
        App["Conteneur SaaS Next.js<br/>(Port 3000)"]
        Compass["MongoDB Compass / mongosh<br/>(Port 27017 hôte)"]
    end

    subgraph Routing["Point d'Entrée Unique"]
        Mongos["Routeur mongos<br/>(Port 27017)"]
    end

    subgraph Metadata["Metadata & Topology : configrs"]
        CFG1["configsvr1 (Primary)<br/>Port 27019"]
        CFG2["configsvr2 (Secondary)<br/>Port 27019"]
        CFG3["configsvr3 (Secondary)<br/>Port 27019"]
    end

    subgraph Shard1["Shard 1 : shard1rs (3 Nœuds)"]
        S1_1["shard1-1 (Primary)<br/>Port 27018"]
        S1_2["shard1-2 (Secondary)<br/>Port 27018"]
        S1_3["shard1-3 (Secondary)<br/>Port 27018"]
    end

    subgraph Shard2["Shard 2 : shard2rs (3 Nœuds)"]
        S2_1["shard2-1 (Primary)<br/>Port 27018"]
        S2_2["shard2-2 (Secondary)<br/>Port 27018"]
        S2_3["shard2-3 (Secondary)<br/>Port 27018"]
    end

    App -->|Requêtes NoSQL| Mongos
    Compass -->|Inspection hôte| Mongos

    Mongos -.->|Cache Métadonnées & Routing| CFG1
    CFG1 <-->|Heartbeats & Sync Oplog| CFG2
    CFG2 <-->|Heartbeats & Sync Oplog| CFG3
    CFG1 <-->|Heartbeats & Sync Oplog| CFG3

    Mongos ===|Écritures / Lectures ciblées| S1_1
    Mongos ===|Écritures / Lectures ciblées| S2_1

    S1_1 <-->|Heartbeats & Sync Oplog| S1_2
    S1_2 <-->|Heartbeats & Sync Oplog| S1_3
    S1_1 <-->|Heartbeats & Sync Oplog| S1_3

    S2_1 <-->|Heartbeats & Sync Oplog| S2_2
    S2_2 <-->|Heartbeats & Sync Oplog| S2_3
    S2_1 <-->|Heartbeats & Sync Oplog| S2_3
```

### Rôle des Composants

1. **Routeur `mongos` (Port `27017`)** :
   - Point d'entrée unique et transparent pour l'application SaaS.
   - Ne stocke aucune donnée persistante : il maintient en cache la table de routage des chunks et dirige les requêtes directement vers les shards appropriés.
   - Masque complètement la complexité topologique du cluster à l'application.

2. **Serveurs de Configuration `configrs` (Port `27019`)** :
   - Replica Set dédié de **3 nœuds** (`configsvr1`, `configsvr2`, `configsvr3`).
   - Stocke l'annuaire des métadonnées du cluster : liste des shards, plages de valeurs des chunks (*chunk ranges*), état du sharding et verrous du balanceur.

3. **Shards de Données (`shard1rs` et `shard2rs` - Port `27018`)** :
   - Deux shards de stockage indépendants, chacun configuré en **Replica Set de 3 membres** (1 Primary + 2 Secondaries).
   - Assurent le stockage effectif des documents partitionnés et la redondance locale.

---

## 3. Matrice d'Adressage et Flux Réseaux

Tous les conteneurs communiquent au sein d'un sous-réseau Docker bridge dédié (`saas_net`).

| Service | Conteneur | Port Interne | Port Hôte | Rôle / Replica Set |
| :--- | :--- | :--- | :--- | :--- |
| **Routeur** | `saas_mongos` | `27017` | `27017` | Point d'entrée unique du cluster |
| **Config 1** | `saas_configsvr1` | `27019` | `27019` | Config Server Replica Set (`configrs`) |
| **Config 2** | `saas_configsvr2` | `27019` | - | Config Server Replica Set (`configrs`) |
| **Config 3** | `saas_configsvr3` | `27019` | - | Config Server Replica Set (`configrs`) |
| **Shard 1-1** | `saas_shard1_1` | `27018` | `27018` | Shard 1 Replica Set (`shard1rs`) |
| **Shard 1-2** | `saas_shard1_2` | `27018` | - | Shard 1 Replica Set (`shard1rs`) |
| **Shard 1-3** | `saas_shard1_3` | `27018` | - | Shard 1 Replica Set (`shard1rs`) |
| **Shard 2-1** | `saas_shard2_1` | `27018` | `27028` | Shard 2 Replica Set (`shard2rs`) |
| **Shard 2-2** | `saas_shard2_2` | `27018` | - | Shard 2 Replica Set (`shard2rs`) |
| **Shard 2-3** | `saas_shard2_3` | `27018` | - | Shard 2 Replica Set (`shard2rs`) |
| **Init** | `saas_cluster_init`| - | - | Initialisation automatisée & fixtures |
| **App Web** | `saas_app` | `3000` | `3000` | Interface utilisateur Next.js SaaS |

---

## 4. Stratégie de Partitionnement & Justification de la Clé de Sharding

### 4.1 Clé Retenue : `{ companyId: "hashed" }`

Pour la collection centrale `tasks` (ainsi que `activity_logs` et `projects`), la clé de partitionnement retenue est le **hachage de l'identifiant d'organisation (`companyId`)** :

```javascript
sh.shardCollection("saas_project_db.tasks", { companyId: "hashed" });
```

### 4.2 Justification Approfondie du Choix

1. **Éradication des Hotspots d'Écriture (Write Hotspots)** :
   - Dans une application SaaS, de nouvelles organisations sont créées continuellement. Si une clé par plage monotone (ex : `{ createdAt: 1 }` ou `{ _id: 1 }`) avait été choisie, toutes les nouvelles écritures convergeraient systématiquement vers l'unique shard détenant le chunk supérieur (`MaxKey`).
   - La fonction de hachage de MongoDB disperse uniformément les organisations sur l'ensemble de l'espace des valeurs (de `MinKey` à `MaxKey`), assurant une répartition 50/50 parfaite de la charge d'écriture sur les deux shards.

2. **Routage Ciblé (*Targeted Query*) vs Éparpillement (*Scatter-Gather*)** :
   - Conformément à la règle de cloisonnement strict RG-01 de notre SaaS, **99% des requêtes applicatives filtrent impérativement par `companyId`** (`find({ companyId })`, Kanban, Dashboard).
   - En intégrant `companyId` comme clé de sharding, le routeur `mongos` calcule immédiatement le hash MD5 interne du `companyId` et **achemine la requête exclusivement vers le shard hébergeant ce tenant**.
   - Aucun autre shard n'est sollicité, ce qui élimine les opérations de *scatter-gather* coûteuses et garantit une latence constante, quel que soit le nombre de shards ajoutés à l'avenir.

3. **Colocalisation des Données d'une Entreprise** :
   - Toutes les tâches, sous-tâches et historiques d'une même organisation partagent la même valeur de `companyId` : elles résident donc physiquement sur le **même shard**.
   - Le moteur d'agrégation du Dashboard (`$aggregate + $facet + $group`) s'exécute localement à 100% sur un seul shard sans transfert inter-serveurs sur le réseau.

4. **Gestion des Collections Non-Shardées (`companies`, `users`)** :
   - Les collections à faible volume et à contrainte d'unicité stricte (ex : email unique par organisation `{ companyId: 1, email: 1 }` sur `users`) sont conservées sur le shard primaire.
   - Cela respecte la règle stricte de MongoDB interdisant les index uniques secondaires sur les collections shardées avec clé hachée, tout en garantissant l'intégrité référentielle.

---

## 5. Haute Disponibilité & Tolérance aux Pannes (Failover)

### 5.1 Protocole de Consensus et Quorum Majoritaire

Chaque Replica Set (`configrs`, `shard1rs`, `shard2rs`) est composé de **3 membres avec droit de vote**.
- Quorum requis pour élire un Primary : $Q = \lfloor 3/2 \rfloor + 1 = \mathbf{2 \text{ voix}}$.
- Si un nœud Primary subit une panne matérielle ou réseau :
  1. Les deux Secondaries restants constatent l'absence de heartbeat après 1 à 2 secondes.
  2. Les 2 Secondaries constituent la majorité stricte ($2/3 > 50\%$) et lancent une élection de Primary (protocole Raft).
  3. Le Secondary disposant de l'oplog le plus à jour est élu **Primary** en moins de **3 secondes**.

### 5.2 Résilience Côté Application (`config/database.config.json`)

Le client Node.js / Next.js a été configuré avec la reprise automatique sur panne :

```json
{
  "database": {
    "uri": "mongodb://mongos:27017",
    "dbName": "saas_project_db",
    "options": {
      "maxPoolSize": 50,
      "serverSelectionTimeoutMS": 5000,
      "retryWrites": true,
      "retryReads": true
    }
  }
}
```

- **`retryWrites: true`** : Si une écriture échoue en plein basculement d'élection de Primary, le driver MongoDB interroge `mongos` et réessaie automatiquement l'écriture sur le nouveau Primary sans lever d'exception côté interface web.
- **`retryReads: true`** : Les requêtes de lecture sont réacheminées de manière transparente.

---

## 6. Automatisation Complète du Déploiement

Aucune commande manuelle n'est requise. Le service `cluster-init` orchestre automatiquement :
1. L'attente de disponibilité des 9 instances MongoDB.
2. L'initialisation des 3 Replica Sets (`rs.initiate()`).
3. L'attente de l'élection des Primaries.
4. L'attente du démarrage du routeur `mongos`.
5. L'enregistrement des shards (`sh.addShard()`).
6. L'activation du sharding (`sh.enableSharding()`) et le découpage des collections (`sh.shardCollection()`).
7. L'injection complète des données de test multi-tenants (`fixtures.js`).
8. Le démarrage final de l'application Next.js (`app`) une fois le cluster certifié opérationnel.
