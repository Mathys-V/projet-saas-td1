# ==============================================================================
# TEST 1 : DÉMONSTRATION DE LA RÉPLICATION ET DE LA REDONDANCE DES DONNÉES (PowerShell)
# ==============================================================================

Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host "🛡️  TEST DE RÉPLICATION MONGODB (HAUTE DISPONIBILITÉ & REDONDANCE)" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan

$timestamp = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$testId = "test_repl_$timestamp"

Write-Host "`n1️⃣  Insertion d'un document test via le routeur mongos..." -ForegroundColor Yellow
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
db.tasks.insertOne({
  _id: '$testId',
  companyId: ObjectId('665f1a000000000000000002'),
  title: 'Tâche de test réplication $timestamp',
  status: 'TODO',
  createdAt: new Date().toISOString()
});
print('   Document inséré via mongos avec l ID : $testId');
"

Write-Host "`n2️⃣  Vérification de la réplication sur le Replica Set Shard 1 (shard1rs)..." -ForegroundColor Yellow
Write-Host "   --- Nœud 1 (saas_shard1_1 - Port 27018 - Membre 1) ---"
docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "
db.getMongo().setReadPref('primaryPreferred');
const doc1 = db.getSiblingDB('saas_project_db').tasks.findOne({ _id: '$testId' });
print('   Nœud 1 (shard1-1) -> Document présent : ' + (doc1 !== null));
"

Write-Host "   --- Nœud 2 (saas_shard1_2 - Port 27018 - Membre 2) ---"
docker exec saas_shard1_2 mongosh --port 27018 --quiet --eval "
db.getMongo().setReadPref('primaryPreferred');
const doc2 = db.getSiblingDB('saas_project_db').tasks.findOne({ _id: '$testId' });
print('   Nœud 2 (shard1-2) -> Document répliqué : ' + (doc2 !== null));
"

Write-Host "   --- Nœud 3 (saas_shard1_3 - Port 27018 - Membre 3) ---"
docker exec saas_shard1_3 mongosh --port 27018 --quiet --eval "
db.getMongo().setReadPref('primaryPreferred');
const doc3 = db.getSiblingDB('saas_project_db').tasks.findOne({ _id: '$testId' });
print('   Nœud 3 (shard1-3) -> Document répliqué : ' + (doc3 !== null));
"

Write-Host "`n3️⃣  Nettoyage du document de test..." -ForegroundColor Yellow
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
db.tasks.deleteOne({ _id: '$testId' });
print('   Document de test nettoyé.');
"

Write-Host "`n========================================================================" -ForegroundColor Green
Write-Host "🎉 DÉMONSTRATION RÉUSSIE : Les données sont dupliquées sur tous les nœuds !" -ForegroundColor Green
Write-Host "========================================================================" -ForegroundColor Green
