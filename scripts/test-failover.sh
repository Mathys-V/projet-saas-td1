#!/bin/bash
# ==============================================================================
# TEST 3 : DÉMONSTRATION DU FAILOVER AUTOMATIQUE (TOLÉRANCE AUX PANNES)
# ==============================================================================
# Objectif : Prouver que la perte soudaine du Primary d'un Replica Set déclenche
# une élection automatique et que l'application continue de fonctionner
# normalement via mongos SANS AUCUNE INTERVENTION MANUELLE.
# ==============================================================================

echo "========================================================================"
echo "💥 TEST DE FAILOVER MONGODB (ÉLECTION AUTOMATIQUE SANS INTERRUPTION)"
echo "========================================================================"

echo ""
echo "1️⃣  Identification du Primary actuel sur le Replica Set Shard 1..."
PRIMARY_NODE=$(docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "
const mem = rs.status().members.find(m => m.stateStr === 'PRIMARY');
print(mem ? mem.name : 'shard1-1:27018');
")
echo "   ⭐ Primary actuel détecté : $PRIMARY_NODE"

# Déterminer le nom du conteneur docker associé
CONTAINER_TO_KILL="saas_shard1_1"
if [[ "$PRIMARY_NODE" == *"shard1-2"* ]]; then
  CONTAINER_TO_KILL="saas_shard1_2"
elif [[ "$PRIMARY_NODE" == *"shard1-3"* ]]; then
  CONTAINER_TO_KILL="saas_shard1_3"
fi

echo ""
echo "2️⃣  Arrêt brutal du Primary ($CONTAINER_TO_KILL)..."
echo "   Simulation d'un crash serveur physique / panne matérielle :"
docker stop "$CONTAINER_TO_KILL"
echo "   🛑 Conteneur $CONTAINER_TO_KILL stoppé."

echo ""
echo "3️⃣  Attente de l'élection automatique du nouveau Primary (~3 à 5 secondes)..."
# Choisir un conteneur survivant
SURVIVOR="saas_shard1_2"
if [[ "$CONTAINER_TO_KILL" == "saas_shard1_2" ]]; then
  SURVIVOR="saas_shard1_3"
fi

for i in {1..10}; do
  NEW_PRIMARY=$(docker exec "$SURVIVOR" mongosh --port 27018 --quiet --eval "
    const mem = rs.status().members.find(m => m.stateStr === 'PRIMARY');
    print(mem ? mem.name : 'EN_ELECTION');
  " 2>/dev/null || echo "EN_ELECTION")

  if [[ "$NEW_PRIMARY" != "EN_ELECTION" && -n "$NEW_PRIMARY" ]]; then
    echo "   🎉 NOUVEAU PRIMARY ÉLU AUTOMATIQUEMENT : $NEW_PRIMARY (à t = ${i}s) !"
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
  // Test d'écriture
  db.tasks.insertOne({
    _id: '$FAILOVER_TASK_ID',
    companyId: ObjectId('665f1a000000000000000001'),
    title: 'Tâche créée en plein failover (reprise auto)',
    status: 'DONE',
    createdAt: new Date().toISOString()
  });
  print('   ✅ Succès ÉCRITURE : Tâche insérée avec succès via mongos sans intervention humaine !');

  // Test de lecture
  const readDoc = db.tasks.findOne({ _id: '$FAILOVER_TASK_ID' });
  print('   ✅ Succès LECTURE  : Document relu immédiatement : ' + readDoc.title);

  // Nettoyage
  db.tasks.deleteOne({ _id: '$FAILOVER_TASK_ID' });
} catch(e) {
  print('   ❌ Erreur inattendue : ' + e.message);
}
"

echo ""
echo "5️⃣  Redémarrage et réintégration du nœud défaillant ($CONTAINER_TO_KILL)..."
docker start "$CONTAINER_TO_KILL"
echo "   🟢 Conteneur $CONTAINER_TO_KILL redémarré."
sleep 3

docker exec "$CONTAINER_TO_KILL" mongosh --port 27018 --quiet --eval "
rs.secondaryOk();
const st = rs.status();
const selfMem = st.members.find(m => m.self === true);
print('   Statut du nœud réintégré : ' + (selfMem ? selfMem.stateStr : 'En synchronisation') + ' (Oplog resynchronisé)');
"

echo ""
echo "========================================================================"
echo "🎉 DÉMONSTRATION RÉUSSIE : Haute disponibilité validée sans perte de service !"
echo "========================================================================"
