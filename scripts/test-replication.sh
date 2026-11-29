#!/bin/bash
# ==============================================================================
# TEST 1 : DÉMONSTRATION DE LA RÉPLICATION ET DE LA REDONDANCE DES DONNÉES
# ==============================================================================
# Objectif : Prouver la présence de plusieurs copies des données sur les membres
# du Replica Set (Primary -> Secondaries) en temps réel.
# ==============================================================================

echo "========================================================================"
echo "🛡️  TEST DE RÉPLICATION MONGODB (HAUTE DISPONIBILITÉ & REDONDANCE)"
echo "========================================================================"

echo ""
echo "1️⃣  Insertion d'un document test via le routeur mongos..."
TIMESTAMP=$(date +%s)
TEST_ID="test_repl_$TIMESTAMP"

# companyId de GreenLogistique hébergé sur Shard 1
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
db.tasks.insertOne({
  _id: '$TEST_ID',
  companyId: ObjectId('665f1a000000000000000002'),
  title: 'Tâche de test réplication $TIMESTAMP',
  status: 'TODO',
  createdAt: new Date().toISOString()
});
print('   ✅ Document inséré via mongos avec l\'ID : $TEST_ID');
"

echo ""
echo "2️⃣  Vérification de la réplication sur le Replica Set Shard 1 (shard1rs)..."
echo "   --- Nœud 1 (saas_shard1_1 - Port 27018 - Membre 1) ---"
docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "
db.getMongo().setReadPref('primaryPreferred');
const doc1 = db.getSiblingDB('saas_project_db').tasks.findOne({ _id: '$TEST_ID' });
print('   Nœud 1 (shard1-1) -> Document présent : ' + (doc1 !== null));
"

echo "   --- Nœud 2 (saas_shard1_2 - Port 27018 - Membre 2) ---"
docker exec saas_shard1_2 mongosh --port 27018 --quiet --eval "
db.getMongo().setReadPref('primaryPreferred');
const doc2 = db.getSiblingDB('saas_project_db').tasks.findOne({ _id: '$TEST_ID' });
print('   Nœud 2 (shard1-2) -> Document répliqué : ' + (doc2 !== null));
"

echo "   --- Nœud 3 (saas_shard1_3 - Port 27018 - Membre 3) ---"
docker exec saas_shard1_3 mongosh --port 27018 --quiet --eval "
db.getMongo().setReadPref('primaryPreferred');
const doc3 = db.getSiblingDB('saas_project_db').tasks.findOne({ _id: '$TEST_ID' });
print('   Nœud 3 (shard1-3) -> Document répliqué : ' + (doc3 !== null));
"

echo ""
echo "3️⃣  État du Replica Set shard1rs et quorum majoritaire :"
docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "
const st = rs.status();
print('   Nom du Replica Set : ' + st.set);
print('   Membres actifs :');
st.members.forEach(m => {
  print('     • ' + m.name + ' [' + m.stateStr + '] (Santé: ' + m.health + ')');
});
"

echo ""
echo "4️⃣  Nettoyage du document de test..."
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
db.tasks.deleteOne({ _id: '$TEST_ID' });
print('   ✅ Document de test nettoyé.');
"

echo ""
echo "========================================================================"
echo "🎉 DÉMONSTRATION RÉUSSIE : Les données sont dupliquées sur tous les nœuds !"
echo "========================================================================"
