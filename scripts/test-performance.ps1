# ==============================================================================
# TEST 4 : BENCHMARK DE PERFORMANCE, SHARDING & DISPONIBILITÉ (PowerShell)
# ==============================================================================
# Mesure des temps de réponse, débit d'écriture/lecture, répartition sharding
# et taux de disponibilité HTTP lors de l'extinction d'un nœud Primary.
# ==============================================================================

Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host "📊 BENCHMARK PERFORMANCE & DISPONIBILITÉ — CLUSTER MONGODB SHARDÉ" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan

$benchTag = "perf_bench_$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())"

# ------------------------------------------------------------------------------
# 1. TEST D'ÉCRITURE EN MASSE (500 TÂCHES SUR 4 TENANTS) & RÉPARTITION SHARDS
# ------------------------------------------------------------------------------
Write-Host "`n1️⃣  Test A — Insertion en masse de 500 tâches réparties sur 4 entreprises..." -ForegroundColor Yellow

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
    tags: ['$benchTag'],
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
const s1 = c1.getDB('saas_project_db').tasks.countDocuments({ tags: '$benchTag' });
const s2 = c2.getDB('saas_project_db').tasks.countDocuments({ tags: '$benchTag' });
print('   📦 Répartition du batch : Shard 1 = ' + s1 + ' docs (' + Math.round(s1/5) + '%) | Shard 2 = ' + s2 + ' docs (' + Math.round(s2/5) + '%)');
"

# ------------------------------------------------------------------------------
# 2. TEST DE LATENCE HTTP (LECTURE CIBLÉE & AGRÉGATION DASHBOARD $facet)
# ------------------------------------------------------------------------------
Write-Host "`n2️⃣  Test B — Latence applicative (20 requêtes /api/tasks + 10 /api/analytics)..." -ForegroundColor Yellow

$taskLatencies = @()
for ($i = 1; $i -le 20; $i++) {
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  try {
    $r = Invoke-WebRequest -Uri "http://localhost:3000/api/tasks?companyId=665f1a000000000000000001" -UseBasicParsing -TimeoutSec 15
    $sw.Stop()
    if ($r.StatusCode -eq 200) { $taskLatencies += $sw.ElapsedMilliseconds }
  } catch { $sw.Stop() }
}

if ($taskLatencies.Count -gt 0) {
  $avgT = [Math]::Round(($taskLatencies | Measure-Object -Average).Average, 1)
  $minT = ($taskLatencies | Measure-Object -Minimum).Minimum
  $maxT = ($taskLatencies | Measure-Object -Maximum).Maximum
  Write-Host "   ⚡ /api/tasks (Targeted Query)   : Moy = ${avgT}ms | Min = ${minT}ms | Max = ${maxT}ms ($($taskLatencies.Count)/20 OK)" -ForegroundColor Green
}

$aggLatencies = @()
for ($i = 1; $i -le 10; $i++) {
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  try {
    $r = Invoke-WebRequest -Uri "http://localhost:3000/api/analytics?companyId=665f1a000000000000000001" -UseBasicParsing -TimeoutSec 15
    $sw.Stop()
    if ($r.StatusCode -eq 200) { $aggLatencies += $sw.ElapsedMilliseconds }
  } catch { $sw.Stop() }
}

if ($aggLatencies.Count -gt 0) {
  $avgA = [Math]::Round(($aggLatencies | Measure-Object -Average).Average, 1)
  $minA = ($aggLatencies | Measure-Object -Minimum).Minimum
  $maxA = ($aggLatencies | Measure-Object -Maximum).Maximum
  Write-Host "   📈 /api/analytics (Pipeline \$facet) : Moy = ${avgA}ms | Min = ${minA}ms | Max = ${maxA}ms ($($aggLatencies.Count)/10 OK)" -ForegroundColor Green
}

# ------------------------------------------------------------------------------
# 3. TEST DE DISPONIBILITÉ PENDANT PANNE D'UN PRIMARY (CHAOS TEST)
# ------------------------------------------------------------------------------
Write-Host "`n3️⃣  Test C — Disponibilité HTTP pendant l'extinction brutale du Primary (shard1rs)..." -ForegroundColor Yellow

$primaryNode = (docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "
db.getMongo().setReadPref('secondaryPreferred');
const mem = rs.status().members.find(m => m.stateStr === 'PRIMARY');
print(mem ? mem.name : 'shard1-1:27018');
").Trim()

$containerToKill = "saas_shard1_1"
if ($primaryNode -like "*shard1-2*") { $containerToKill = "saas_shard1_2" }
elseif ($primaryNode -like "*shard1-3*") { $containerToKill = "saas_shard1_3" }

Write-Host "   🛑 Arrêt de $containerToKill et envoi de 15 requêtes HTTP successives..." -ForegroundColor Red
docker stop $containerToKill | Out-Null

$okCount = 0
$failCount = 0
$failoverLatencies = @()

for ($i = 1; $i -le 15; $i++) {
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  try {
    $res = Invoke-WebRequest -Uri "http://localhost:3000/api/tasks?companyId=665f1a000000000000000001" -UseBasicParsing -TimeoutSec 20
    $sw.Stop()
    if ($res.StatusCode -eq 200) {
      $okCount++
      $failoverLatencies += $sw.ElapsedMilliseconds
    } else {
      $failCount++
    }
  } catch {
    $sw.Stop()
    $failCount++
  }
  Start-Sleep -Milliseconds 500
}

$availPct = [Math]::Round(($okCount / 15) * 100, 1)
$maxFailLat = if ($failoverLatencies.Count -gt 0) { ($failoverLatencies | Measure-Object -Maximum).Maximum } else { 0 }
Write-Host "   🛡️  Disponibilité pendant failover : $okCount/15 requêtes HTTP 200 (${availPct}%) | Pic de latence : ${maxFailLat}ms" -ForegroundColor Green

Write-Host "   🔄 Redémarrage de $containerToKill..." -ForegroundColor Yellow
docker start $containerToKill | Out-Null
Start-Sleep -Seconds 3

# ------------------------------------------------------------------------------
# 4. NETTOYAGE DES DONNÉES DE BENCHMARK
# ------------------------------------------------------------------------------
Write-Host "`n4️⃣  Nettoyage des 500 tâches de benchmark..." -ForegroundColor Yellow
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
const res = db.tasks.deleteMany({ tags: '$benchTag' });
print('   🧹 ' + res.deletedCount + ' documents de benchmark supprimés.');
"

Write-Host "`n========================================================================" -ForegroundColor Green
Write-Host "✅ BENCHMARK TERMINÉ — Résultats prêts pour l'analyse de la Partie II !" -ForegroundColor Green
Write-Host "========================================================================" -ForegroundColor Green
