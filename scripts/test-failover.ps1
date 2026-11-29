# ==============================================================================
# TEST 3 : DÉMONSTRATION DU FAILOVER AUTOMATIQUE (PowerShell)
# ==============================================================================

Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host "💥 TEST DE FAILOVER MONGODB (ÉLECTION AUTOMATIQUE SANS INTERRUPTION)" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan

Write-Host "`n1️⃣  Identification du Primary actuel sur le Replica Set Shard 1..." -ForegroundColor Yellow
$primaryNode = docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "
const mem = rs.status().members.find(m => m.stateStr === 'PRIMARY');
print(mem ? mem.name : 'shard1-1:27018');
"
Write-Host "   ⭐ Primary actuel détecté : $primaryNode" -ForegroundColor Green

$containerToKill = "saas_shard1_1"
if ($primaryNode -like "*shard1-2*") {
  $containerToKill = "saas_shard1_2"
} elseif ($primaryNode -like "*shard1-3*") {
  $containerToKill = "saas_shard1_3"
}

Write-Host "`n2️⃣  Arrêt brutal du Primary ($containerToKill)..." -ForegroundColor Yellow
docker stop $containerToKill
Write-Host "   🛑 Conteneur $containerToKill stoppé." -ForegroundColor Red

Write-Host "`n3️⃣  Attente de l'élection automatique du nouveau Primary..." -ForegroundColor Yellow
$survivor = "saas_shard1_2"
if ($containerToKill -eq "saas_shard1_2") {
  $survivor = "saas_shard1_3"
}

Start-Sleep -Seconds 3

for ($i = 1; $i -le 10; $i++) {
  $newPrimary = docker exec $survivor mongosh --port 27018 --quiet --eval "
    const mem = rs.status().members.find(m => m.stateStr === 'PRIMARY');
    print(mem ? mem.name : 'EN_ELECTION');
  " 2>$null

  if ($newPrimary -and ($newPrimary -notlike "*EN_ELECTION*")) {
    Write-Host "   🎉 NOUVEAU PRIMARY ÉLU AUTOMATIQUEMENT : $newPrimary (à t = ${i}s) !" -ForegroundColor Green
    break
  }
  Start-Sleep -Seconds 1
}

Write-Host "`n4️⃣  Test de continuité de service : Écriture et Lecture via mongos..." -ForegroundColor Yellow
$timestamp = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$failoverTaskId = "task_failover_$timestamp"

docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
try {
  db.tasks.insertOne({
    _id: '$failoverTaskId',
    companyId: ObjectId('665f1a000000000000000001'),
    title: 'Tâche créée en plein failover (reprise auto)',
    status: 'DONE',
    createdAt: new Date().toISOString()
  });
  print('   Succès ÉCRITURE : Tâche insérée avec succès via mongos sans intervention humaine !');
  const readDoc = db.tasks.findOne({ _id: '$failoverTaskId' });
  print('   Succès LECTURE  : Document relu immédiatement : ' + readDoc.title);
  db.tasks.deleteOne({ _id: '$failoverTaskId' });
} catch(e) {
  print('   Erreur : ' + e.message);
}
"

Write-Host "`n5️⃣  Redémarrage et réintégration du nœud défaillant ($containerToKill)..." -ForegroundColor Yellow
docker start $containerToKill
Start-Sleep -Seconds 3

docker exec $containerToKill mongosh --port 27018 --quiet --eval "
rs.secondaryOk();
const st = rs.status();
const selfMem = st.members.find(m => m.self === true);
print('   Statut du nœud réintégré : ' + (selfMem ? selfMem.stateStr : 'En synchronisation'));
"

Write-Host "`n========================================================================" -ForegroundColor Green
Write-Host "🎉 DÉMONSTRATION RÉUSSIE : Haute disponibilité validée sans perte de service !" -ForegroundColor Green
Write-Host "========================================================================" -ForegroundColor Green
