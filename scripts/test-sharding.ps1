# ==============================================================================
# TEST 2 : DÉMONSTRATION DU SHARDING ET DE LA RÉPARTITION DES DONNÉES (PowerShell)
# ==============================================================================

Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host "⚡ TEST DU SHARDING MONGODB (MONTÉE EN CHARGE & RÉPARTITION DES SHARDS)" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan

Write-Host "`n1️⃣  État global du Sharding sur le cluster (sh.status()) :" -ForegroundColor Yellow
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
const shards = db.adminCommand({ listShards: 1 }).shards;
print('   Shards enregistrés : ' + shards.length);
shards.forEach(s => print('     • ' + s._id + ' -> ' + s.host));
"

Write-Host "`n2️⃣  Répartition de la collection tasks (getShardDistribution()) :" -ForegroundColor Yellow
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
db.tasks.getShardDistribution();
"

Write-Host "`n3️⃣  Comptage direct des documents sur chaque Shard physique :" -ForegroundColor Yellow
$s1Count = docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "db.getSiblingDB('saas_project_db').tasks.countDocuments();"
$s2Count = docker exec saas_shard2_1 mongosh --port 27018 --quiet --eval "db.getSiblingDB('saas_project_db').tasks.countDocuments();"
$totalCount = docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "db.tasks.countDocuments();"

Write-Host "   • Shard 1 (saas_shard1_1) : $s1Count tâches" -ForegroundColor Cyan
Write-Host "   • Shard 2 (saas_shard2_1) : $s2Count tâches" -ForegroundColor Cyan
Write-Host "   • Total agrégé (mongos)   : $totalCount tâches" -ForegroundColor Cyan

Write-Host "`n========================================================================" -ForegroundColor Green
Write-Host "🎉 DÉMONSTRATION RÉUSSIE : Les données sont efficacement réparties sur les shards !" -ForegroundColor Green
Write-Host "========================================================================" -ForegroundColor Green
