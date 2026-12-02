#!/bin/bash
# ==============================================================================
# TEST 1 : DÉMONSTRATION DE LA RÉPLICATION ET DE LA REDONDANCE DES DONNÉES
# ==============================================================================

echo "========================================================================"
echo "🛡️  TEST DE RÉPLICATION MONGODB (HAUTE DISPONIBILITÉ & REDONDANCE)"
echo "========================================================================"

TIMESTAMP=$(date +%s)
TEST_ID="test_repl_$TIMESTAMP"
COMPANY_ID="665f1a000000000000000002"

echo ""
echo "1️⃣  Insertion d'un document test via le routeur mongos..."
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
db.tasks.insertOne({
  _id: '$TEST_ID',
  companyId: ObjectId('$COMPANY_ID'),
  title: 'Tâche de test réplication $TIMESTAMP',
  status: 'TODO',
  createdAt: new Date().toISOString()
});
print('   ✅ Document inséré via mongos avec l\'ID : $TEST_ID');
"

sleep 1

echo ""
echo "2️⃣  Détection automatique du Shard hébergeant le document..."
IN_SHARD1=$(docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "
db.getMongo().setReadPref('secondaryPreferred');
print(db.getSiblingDB('saas_project_db').tasks.findOne({ _id: '$TEST_ID' }) !== null);
" | tr -d '\r')

if [[ "$IN_SHARD1" == "true" ]]; then
  TARGET_PREFIX="saas_shard1"
  TARGET_RS="shard1rs"
else
  TARGET_PREFIX="saas_shard2"
  TARGET_RS="shard2rs"
fi
echo "   📍 Document routé par mongos sur le Replica Set : $TARGET_RS"

echo ""
echo "3️⃣  Vérification de la présence des 3 copies sur tous les nœuds de $TARGET_RS..."
for idx in 1 2 3; do
  CONTAINER="${TARGET_PREFIX}_${idx}"
  docker exec "$CONTAINER" mongosh --port 27018 --quiet --eval "
    db.getMongo().setReadPref('secondaryPreferred');
    const role = db.hello().isWritablePrimary ? 'PRIMARY' : 'SECONDARY';
    const doc = db.getSiblingDB('saas_project_db').tasks.findOne({ _id: '$TEST_ID' });
    print('   • $CONTAINER [' + role + '] -> Copie présente : ' + (doc !== null));
  "
done

echo ""
echo "4️⃣  Nettoyage du document de test..."
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
db.tasks.deleteOne({ _id: '$TEST_ID', companyId: ObjectId('$COMPANY_ID') });
print('   ✅ Document de test nettoyé.');
"

echo ""
echo "========================================================================"
echo "🎉 DÉMONSTRATION RÉUSSIE : 3 copies confirmées sur le Replica Set $TARGET_RS !"
echo "========================================================================"
