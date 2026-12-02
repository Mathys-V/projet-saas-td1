#!/bin/bash
# ==============================================================================
# TEST 4 : BENCHMARK DE PERFORMANCE, SHARDING & DISPONIBILITÉ (Bash)
# ==============================================================================

echo "========================================================================"
echo "📊 BENCHMARK PERFORMANCE & DISPONIBILITÉ — CLUSTER MONGODB SHARDÉ"
echo "========================================================================"

BENCH_TAG="perf_bench_$(date +%s)"

echo ""
echo "1️⃣  Test A — Insertion en masse de 500 tâches réparties sur 4 entreprises..."
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
const companies = [
  ObjectId('665f1a000000000000000001'),
  ObjectId('665f1a000000000000000002'),
  ObjectId('665f1a000000000000000003'),
  ObjectId('665f1a000000000000000004')
];
const docs = [];
const now = new Date().toISOString();
for (let i = 0; i < 500; i++) {
  docs.push({
    companyId: companies[i % companies.length],
    projectId: ObjectId('665f1c000000000000000100'),
    title: 'Benchmark Task #' + i,
    description: 'Charge de test performance MongoDB sharding',
    status: ['TODO', 'IN_PROGRESS', 'IN_REVIEW', 'DONE'][i % 4],
    priority: ['LOW', 'MEDIUM', 'HIGH', 'CRITICAL'][i % 4],
    tags: ['$BENCH_TAG'],
    subtasks: [],
    comments: [],
    createdAt: now,
    updatedAt: now
  });
}

const t0 = Date.now();
db.tasks.insertMany(docs);
const dt = Date.now() - t0;
const throughput = Math.round((500 / (dt / 1000)));
print('   ⏱️  Durée insertion (500 docs) : ' + dt + ' ms (' + throughput + ' docs/sec)');

const c1 = new Mongo('shard1-1:27018'); c1.setReadPref('secondaryPreferred');
const c2 = new Mongo('shard2-1:27018'); c2.setReadPref('secondaryPreferred');
const s1 = c1.getDB('saas_project_db').tasks.countDocuments({ tags: '$BENCH_TAG' });
const s2 = c2.getDB('saas_project_db').tasks.countDocuments({ tags: '$BENCH_TAG' });
print('   📦 Répartition du batch : Shard 1 = ' + s1 + ' docs (' + Math.round(s1/5) + '%) | Shard 2 = ' + s2 + ' docs (' + Math.round(s2/5) + '%)');
"

echo ""
echo "2️⃣  Test B — Latence applicative (20 requêtes /api/tasks + 10 /api/analytics)..."
OK_TASKS=0
for i in $(seq 1 20); do
  CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 15 "http://localhost:3000/api/tasks?companyId=665f1a000000000000000001" || echo "000")
  if [[ "$CODE" == "200" ]]; then OK_TASKS=$((OK_TASKS + 1)); fi
done
echo "   ⚡ /api/tasks : $OK_TASKS/20 requêtes HTTP 200"

OK_AGG=0
for i in $(seq 1 10); do
  CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 15 "http://localhost:3000/api/analytics?companyId=665f1a000000000000000001" || echo "000")
  if [[ "$CODE" == "200" ]]; then OK_AGG=$((OK_AGG + 1)); fi
done
echo "   📈 /api/analytics : $OK_AGG/10 requêtes HTTP 200"

echo ""
echo "3️⃣  Test C — Disponibilité HTTP pendant l'extinction brutale du Primary (shard1rs)..."
PRIMARY_NODE=$(docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "
db.getMongo().setReadPref('secondaryPreferred');
const mem = rs.status().members.find(m => m.stateStr === 'PRIMARY');
print(mem ? mem.name : 'shard1-1:27018');
" | tr -d '\r')

CONTAINER_TO_KILL="saas_shard1_1"
if [[ "$PRIMARY_NODE" == *"shard1-2"* ]]; then CONTAINER_TO_KILL="saas_shard1_2"; fi
if [[ "$PRIMARY_NODE" == *"shard1-3"* ]]; then CONTAINER_TO_KILL="saas_shard1_3"; fi

echo "   🛑 Arrêt de $CONTAINER_TO_KILL et envoi de 15 requêtes HTTP successives..."
docker stop "$CONTAINER_TO_KILL" >/dev/null

OK_FAILOVER=0
for i in $(seq 1 15); do
  CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 20 "http://localhost:3000/api/tasks?companyId=665f1a000000000000000001" || echo "000")
  if [[ "$CODE" == "200" ]]; then OK_FAILOVER=$((OK_FAILOVER + 1)); fi
  sleep 0.5
done
echo "   🛡️  Disponibilité pendant failover : $OK_FAILOVER/15 requêtes HTTP 200"

echo "   🔄 Redémarrage de $CONTAINER_TO_KILL..."
docker start "$CONTAINER_TO_KILL" >/dev/null
sleep 3

echo ""
echo "4️⃣  Nettoyage des 500 tâches de benchmark..."
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
const res = db.tasks.deleteMany({ tags: '$BENCH_TAG' });
print('   🧹 ' + res.deletedCount + ' documents de benchmark supprimés.');
"

echo ""
echo "========================================================================"
echo "✅ BENCHMARK TERMINÉ — Résultats prêts pour l'analyse de la Partie II !"
echo "========================================================================"
