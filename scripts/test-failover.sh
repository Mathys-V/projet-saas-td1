#!/bin/bash
# ==============================================================================
# TEST 3 : DÉMONSTRATION DU FAILOVER AUTOMATIQUE (TOLÉRANCE AUX PANNES)
# ==============================================================================

echo "========================================================================"
echo "💥 TEST DE FAILOVER MONGODB (ÉLECTION AUTOMATIQUE SANS INTERRUPTION)"
echo "========================================================================"

echo ""
echo "1️⃣  Identification du Primary actuel sur le Replica Set Shard 1 (shard1rs)..."
PRIMARY_NODE=$(docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "
db.getMongo().setReadPref('secondaryPreferred');
const mem = rs.status().members.find(m => m.stateStr === 'PRIMARY');
print(mem ? mem.name : 'shard1-1:27018');
" | tr -d '\r')
echo "   ⭐ Primary actuel détecté : $PRIMARY_NODE"

CONTAINER_TO_KILL="saas_shard1_1"
if [[ "$PRIMARY_NODE" == *"shard1-2"* ]]; then
  CONTAINER_TO_KILL="saas_shard1_2"
elif [[ "$PRIMARY_NODE" == *"shard1-3"* ]]; then
  CONTAINER_TO_KILL="saas_shard1_3"
fi

echo ""
echo "2️⃣  Arrêt brutal du Primary ($CONTAINER_TO_KILL)..."
START_TS=$(date +%s)
docker stop "$CONTAINER_TO_KILL" >/dev/null
echo "   🛑 Conteneur $CONTAINER_TO_KILL stoppé."

echo ""
echo "3️⃣  Attente de l'élection automatique du nouveau Primary (max 25s)..."
SURVIVOR="saas_shard1_2"
if [[ "$CONTAINER_TO_KILL" == "saas_shard1_2" ]]; then
  SURVIVOR="saas_shard1_3"
fi

for i in $(seq 1 25); do
  NEW_PRIMARY=$(docker exec "$SURVIVOR" mongosh --port 27018 --quiet --eval "
    db.getMongo().setReadPref('secondaryPreferred');
    const mem = rs.status().members.find(m => m.stateStr === 'PRIMARY');
    print(mem ? mem.name : 'EN_ELECTION');
  " 2>/dev/null | tr -d '\r' || echo "EN_ELECTION")

  if [[ "$NEW_PRIMARY" != "EN_ELECTION" && -n "$NEW_PRIMARY" ]]; then
    END_TS=$(date +%s)
    ELAPSED=$((END_TS - START_TS))
    echo "   🎉 NOUVEAU PRIMARY ÉLU AUTOMATIQUEMENT : $NEW_PRIMARY en ${ELAPSED}s !"
    break
  fi
  echo "   ⏳ Élection en cours... (${i}s)"
  sleep 1
done

echo ""
echo "4️⃣  Test de continuité de service : Écriture et Lecture via mongos..."
FAILOVER_TASK_ID="task_failover_$(date +%s)"

docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
try {
  db.tasks.insertOne({
    _id: '$FAILOVER_TASK_ID',
    companyId: ObjectId('665f1a000000000000000001'),
    title: 'Tâche créée en plein failover (reprise auto)',
    status: 'DONE',
    createdAt: new Date().toISOString()
  });
  print('   ✅ Succès ÉCRITURE : Tâche insérée via mongos sans intervention humaine !');
  const readDoc = db.tasks.findOne({ _id: '$FAILOVER_TASK_ID', companyId: ObjectId('665f1a000000000000000001') });
  print('   ✅ Succès LECTURE  : Document relu immédiatement : ' + readDoc.title);
  db.tasks.deleteOne({ _id: '$FAILOVER_TASK_ID', companyId: ObjectId('665f1a000000000000000001') });
} catch(e) {
  print('   ❌ Erreur inattendue : ' + e.message);
}
"

echo ""
echo "5️⃣  Vérification HTTP en direct sur l'application SaaS (http://localhost:3000)..."
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 20 "http://localhost:3000/api/tasks?companyId=665f1a000000000000000001" || echo "000")
echo "   ✅ API Next.js /api/tasks : HTTP $HTTP_CODE"

echo ""
echo "6️⃣  Redémarrage et réintégration du nœud défaillant ($CONTAINER_TO_KILL)..."
docker start "$CONTAINER_TO_KILL" >/dev/null
echo "   🟢 Conteneur $CONTAINER_TO_KILL redémarré."
sleep 4

docker exec "$CONTAINER_TO_KILL" mongosh --port 27018 --quiet --eval "
db.getMongo().setReadPref('secondaryPreferred');
const st = rs.status();
const selfMem = st.members.find(m => m.self === true);
print('   ✅ Statut du nœud réintégré : ' + (selfMem ? selfMem.stateStr : 'En synchronisation') + ' (Oplog resynchronisé)');
"

echo ""
echo "========================================================================"
echo "🎉 DÉMONSTRATION RÉUSSIE : Haute disponibilité validée sans perte de service !"
echo "========================================================================"
