#!/bin/bash
# ==============================================================================
# AUDIT & SANTÉ DU CLUSTER MONGODB DISTRIBUÉ (Partie II)
# ==============================================================================

echo "========================================================================"
echo "🩺 RAPPORT DE SANTÉ COMPLET DU CLUSTER MONGODB DISTRIBUÉ"
echo "========================================================================"

echo ""
echo "1. ÉTAT DES CONTENEURS DOCKER"
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" | grep -E "saas_"

echo ""
echo "2. CONFIG REPLICA SET (configrs) :"
docker exec saas_configsvr1 mongosh --port 27019 --quiet --eval "
rs.secondaryOk();
const mem = rs.status().members;
mem.forEach(m => print('   • ' + m.name + ' -> ' + m.stateStr + ' (Santé: ' + m.health + ')'));
"

echo ""
echo "3. SHARD 1 REPLICA SET (shard1rs) :"
docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "
rs.secondaryOk();
const mem = rs.status().members;
mem.forEach(m => print('   • ' + m.name + ' -> ' + m.stateStr + ' (Santé: ' + m.health + ')'));
"

echo ""
echo "4. SHARD 2 REPLICA SET (shard2rs) :"
docker exec saas_shard2_1 mongosh --port 27018 --quiet --eval "
rs.secondaryOk();
const mem = rs.status().members;
mem.forEach(m => print('   • ' + m.name + ' -> ' + m.stateStr + ' (Santé: ' + m.health + ')'));
"

echo ""
echo "5. ROUTEUR MONGOS & SHARDING :"
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
print('   Shards connectés :');
db.adminCommand({ listShards: 1 }).shards.forEach(s => print('     • ' + s._id + ' [' + s.host + ']'));

print('\n   Répartition des tâches entre les shards :');
const s1 = new Mongo('shard1-1:27018').getDB('saas_project_db').tasks.countDocuments();
const s2 = new Mongo('shard2-1:27018').getDB('saas_project_db').tasks.countDocuments();
const total = db.tasks.countDocuments();
print('     • Shard 1 : ' + s1 + ' tâches');
print('     • Shard 2 : ' + s2 + ' tâches');
print('     • Total   : ' + total + ' tâches');
"

echo ""
echo "========================================================================"
echo "✅ Audit terminé avec succès !"
echo "========================================================================"
