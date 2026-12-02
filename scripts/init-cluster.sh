#!/bin/bash
set -e

echo "=========================================================="
echo "🚀 INITIALISATION AUTOMATIQUE DU CLUSTER MONGODB DISTRIBUÉ"
echo "=========================================================="

wait_for_node() {
  local host=$1
  local port=$2
  until mongosh --host "$host" --port "$port" --eval "db.adminCommand('ping')" --quiet >/dev/null 2>&1; do
    echo "   ⏳ En attente de $host:$port..."
    sleep 1
  done
  echo "   ✅ $host:$port est accessible."
}

echo ""
echo "1️⃣  Vérification de l'accessibilité réseau des 9 instances MongoDB..."
wait_for_node configsvr1 27019
wait_for_node configsvr2 27019
wait_for_node configsvr3 27019

wait_for_node shard1-1 27018
wait_for_node shard1-2 27018
wait_for_node shard1-3 27018

wait_for_node shard2-1 27018
wait_for_node shard2-2 27018
wait_for_node shard2-3 27018

echo ""
echo "2️⃣  Initialisation des Replica Sets..."

# 2.1 Config Server Replica Set
echo "   ⚙️  Initialisation de configrs (Config Servers)..."
mongosh --host configsvr1:27019 --quiet --eval '
try {
  const status = rs.status();
  if (status.ok === 1) {
    print("      ℹ️ configrs est déjà initialisé.");
  }
} catch(e) {
  rs.initiate({
    _id: "configrs",
    configsvr: true,
    members: [
      { _id: 0, host: "configsvr1:27019", priority: 2 },
      { _id: 1, host: "configsvr2:27019", priority: 1 },
      { _id: 2, host: "configsvr3:27019", priority: 1 }
    ]
  });
  print("      ✅ configrs initialisé avec succès (3 nœuds).");
}
'

# 2.2 Shard 1 Replica Set
echo "   ⚙️  Initialisation de shard1rs (Shard 1)..."
mongosh --host shard1-1:27018 --quiet --eval '
try {
  const status = rs.status();
  if (status.ok === 1) {
    print("      ℹ️ shard1rs est déjà initialisé.");
  }
} catch(e) {
  rs.initiate({
    _id: "shard1rs",
    members: [
      { _id: 0, host: "shard1-1:27018", priority: 2 },
      { _id: 1, host: "shard1-2:27018", priority: 1 },
      { _id: 2, host: "shard1-3:27018", priority: 1 }
    ]
  });
  print("      ✅ shard1rs initialisé avec succès (3 nœuds).");
}
'

# 2.3 Shard 2 Replica Set
echo "   ⚙️  Initialisation de shard2rs (Shard 2)..."
mongosh --host shard2-1:27018 --quiet --eval '
try {
  const status = rs.status();
  if (status.ok === 1) {
    print("      ℹ️ shard2rs est déjà initialisé.");
  }
} catch(e) {
  rs.initiate({
    _id: "shard2rs",
    members: [
      { _id: 0, host: "shard2-1:27018", priority: 2 },
      { _id: 1, host: "shard2-2:27018", priority: 1 },
      { _id: 2, host: "shard2-3:27018", priority: 1 }
    ]
  });
  print("      ✅ shard2rs initialisé avec succès (3 nœuds).");
}
'

echo ""
echo "3️⃣  Attente de l'élection des nœuds Primary dans chaque Replica Set..."
until mongosh --host configsvr1:27019 --quiet --eval "db.hello().isWritablePrimary" 2>/dev/null | grep -q "true"; do
  sleep 1
done
echo "   ✅ Primary configrs élu."

until mongosh --host shard1-1:27018 --quiet --eval "db.hello().isWritablePrimary" 2>/dev/null | grep -q "true"; do
  sleep 1
done
echo "   ✅ Primary shard1rs élu."

until mongosh --host shard2-1:27018 --quiet --eval "db.hello().isWritablePrimary" 2>/dev/null | grep -q "true"; do
  sleep 1
done
echo "   ✅ Primary shard2rs élu."

echo ""
echo "4️⃣  Connexion au routeur mongos..."
until mongosh --host mongos --port 27017 --eval "db.adminCommand('ping')" --quiet >/dev/null 2>&1; do
  echo "   ⏳ En attente du démarrage de mongos:27017..."
  sleep 1
done
echo "   ✅ Routeur mongos:27017 opérationnel."

echo ""
echo "5️⃣  Configuration du Sharding sur le cluster via mongos..."
mongosh --host mongos:27017 --quiet --eval '
// 1. Enregistrement des Shards
try {
  sh.addShard("shard1rs/shard1-1:27018,shard1-2:27018,shard1-3:27018");
  print("   ✅ Shard 1 (shard1rs) rattaché au cluster.");
} catch(e) {
  print("   ℹ️ Shard 1 info : " + e.message);
}

try {
  sh.addShard("shard2rs/shard2-1:27018,shard2-2:27018,shard2-3:27018");
  print("   ✅ Shard 2 (shard2rs) rattaché au cluster.");
} catch(e) {
  print("   ℹ️ Shard 2 info : " + e.message);
}

// 2. Activation du sharding sur la base SaaS
try {
  sh.enableSharding("saas_project_db");
  print("   ✅ Sharding activé pour la base \"saas_project_db\".");
} catch(e) {
  print("   ℹ️ Base sharding info : " + e.message);
}

// 3. Sharding de la collection "tasks" sur la clé { companyId: "hashed" }
try {
  sh.shardCollection("saas_project_db.tasks", { companyId: "hashed" });
  print("   ✅ Collection tasks shardée sur { companyId: \"hashed\" }.");
} catch(e) {
  print("   ℹ️ tasks shard info : " + e.message);
}

// 4. Sharding de la collection "activity_logs" sur la clé { companyId: "hashed" }
try {
  sh.shardCollection("saas_project_db.activity_logs", { companyId: "hashed" });
  print("   ✅ Collection activity_logs shardée sur { companyId: \"hashed\" }.");
} catch(e) {
  print("   ℹ️ activity_logs shard info : " + e.message);
}

// 5. Sharding de la collection "projects" sur la clé { companyId: "hashed" }
try {
  sh.shardCollection("saas_project_db.projects", { companyId: "hashed" });
  print("   ✅ Collection projects shardée sur { companyId: \"hashed\" }.");
} catch(e) {
  print("   ℹ️ projects shard info : " + e.message);
}
'

echo ""
echo "6️⃣  Chargement automatisé des Fixtures (Données de test)..."
mongosh --host mongos:27017 /scripts/fixtures.js

echo ""
echo "7️⃣  Vérification de l'état du cluster et de la répartition effective..."
mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval '
print("==========================================================");
print("📊 BILAN DU CLUSTER MONGODB DISTRIBUÉ");
print("==========================================================");
const shards = db.adminCommand({ listShards: 1 }).shards;
print("Nombre de shards actifs : " + shards.length);
shards.forEach(s => print("  • " + s._id + " -> " + s.host));

print("\nRépartition de la collection tasks :");
const c1 = new Mongo("shard1-1:27018"); c1.setReadPref("secondaryPreferred");
const s1Count = c1.getDB("saas_project_db").tasks.countDocuments();
const c2 = new Mongo("shard2-1:27018"); c2.setReadPref("secondaryPreferred");
const s2Count = c2.getDB("saas_project_db").tasks.countDocuments();
const total = db.tasks.countDocuments();

print("  • Shard 1 (shard1rs) : " + s1Count + " tâches");
print("  • Shard 2 (shard2rs) : " + s2Count + " tâches");
print("  • Total via mongos   : " + total + " tâches");
print("==========================================================");
'

echo ""
echo "🎉 INITIALISATION DU CLUSTER TERMINÉE AVEC SUCCÈS !"
exit 0
