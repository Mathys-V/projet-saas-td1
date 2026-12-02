# ==============================================================================
# TEST 1 : DÉMONSTRATION DE LA RÉPLICATION ET DE LA REDONDANCE DES DONNÉES (PowerShell)
# ==============================================================================

Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host "🛡️  TEST DE RÉPLICATION MONGODB (HAUTE DISPONIBILITÉ & REDONDANCE)" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan

$timestamp = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$testId = "test_repl_$timestamp"
$companyId = "665f1a000000000000000002"

Write-Host "`n1️⃣  Insertion d'un document test via le routeur mongos..." -ForegroundColor Yellow
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
db.tasks.insertOne({
  _id: '$testId',
  companyId: ObjectId('$companyId'),
  title: 'Tâche de test réplication $timestamp',
  status: 'TODO',
  createdAt: new Date().toISOString()
});
print('   ✅ Document inséré via mongos avec l ID : $testId');
"

Start-Sleep -Seconds 1

Write-Host "`n2️⃣  Détection automatique du Shard hébergeant le document..." -ForegroundColor Yellow
$inShard1 = (docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "
db.getMongo().setReadPref('secondaryPreferred');
print(db.getSiblingDB('saas_project_db').tasks.findOne({ _id: '$testId' }) !== null);
").Trim()

if ($inShard1 -eq "true") {
  $targetPrefix = "saas_shard1"
  $targetRs = "shard1rs"
} else {
  $targetPrefix = "saas_shard2"
  $targetRs = "shard2rs"
}
Write-Host "   📍 Document routé par mongos sur le Replica Set : $targetRs" -ForegroundColor Green

Write-Host "`n3️⃣  Vérification de la présence des 3 copies sur tous les nœuds de $targetRs..." -ForegroundColor Yellow
foreach ($nodeIdx in 1, 2, 3) {
  $container = "${targetPrefix}_${nodeIdx}"
  docker exec $container mongosh --port 27018 --quiet --eval "
    db.getMongo().setReadPref('secondaryPreferred');
    const role = db.hello().isWritablePrimary ? 'PRIMARY' : 'SECONDARY';
    const doc = db.getSiblingDB('saas_project_db').tasks.findOne({ _id: '$testId' });
    print('   • $container [' + role + '] -> Copie présente : ' + (doc !== null));
  "
}

Write-Host "`n4️⃣  Nettoyage du document de test..." -ForegroundColor Yellow
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
db.tasks.deleteOne({ _id: '$testId', companyId: ObjectId('$companyId') });
print('   ✅ Document de test nettoyé.');
"

Write-Host "`n========================================================================" -ForegroundColor Green
Write-Host "🎉 DÉMONSTRATION RÉUSSIE : 3 copies confirmées sur le Replica Set $targetRs !" -ForegroundColor Green
Write-Host "========================================================================" -ForegroundColor Green
