# ==============================================================================
# AUDIT & SANTÉ DU CLUSTER MONGODB DISTRIBUÉ (PowerShell)
# ==============================================================================

Write-Host "========================================================================" -ForegroundColor Cyan
Write-Host "🩺 RAPPORT DE SANTÉ COMPLET DU CLUSTER MONGODB DISTRIBUÉ" -ForegroundColor Cyan
Write-Host "========================================================================" -ForegroundColor Cyan

Write-Host "`n1. ÉTAT DES CONTENEURS DOCKER" -ForegroundColor Yellow
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" | Select-String "saas_"

Write-Host "`n2. CONFIG REPLICA SET (configrs) :" -ForegroundColor Yellow
docker exec saas_configsvr1 mongosh --port 27019 --quiet --eval "
rs.secondaryOk();
rs.status().members.forEach(m => print('   • ' + m.name + ' -> ' + m.stateStr + ' (Santé: ' + m.health + ')'));
"

Write-Host "`n3. SHARD 1 REPLICA SET (shard1rs) :" -ForegroundColor Yellow
docker exec saas_shard1_1 mongosh --port 27018 --quiet --eval "
rs.secondaryOk();
rs.status().members.forEach(m => print('   • ' + m.name + ' -> ' + m.stateStr + ' (Santé: ' + m.health + ')'));
"

Write-Host "`n4. SHARD 2 REPLICA SET (shard2rs) :" -ForegroundColor Yellow
docker exec saas_shard2_1 mongosh --port 27018 --quiet --eval "
rs.secondaryOk();
rs.status().members.forEach(m => print('   • ' + m.name + ' -> ' + m.stateStr + ' (Santé: ' + m.health + ')'));
"

Write-Host "`n5. ROUTEUR MONGOS & SHARDING :" -ForegroundColor Yellow
docker exec saas_mongos mongosh "mongodb://mongos:27017/saas_project_db" --quiet --eval "
print('   Shards connectés :');
db.adminCommand({ listShards: 1 }).shards.forEach(s => print('     • ' + s._id + ' [' + s.host + ']'));

print('\n   Répartition des tâches entre les shards :');
const s1 = new Mongo('shard1-1:27018').getDB('saas_project_db').tasks.countDocuments();
const s2 = new Mongo('shard2-1:27018').getDB('saas_project_db').tasks.countDocuments();
const total = db.tasks.countDocuments();
print('     • Shard 1 : ' + s1 + ' tâches');
print('     • Shard 2 : ' + s2 + ' tâches');
print('     • Total   : ' + total + ' tâches');
"

Write-Host "`n========================================================================" -ForegroundColor Green
Write-Host "✅ Audit terminé avec succès !" -ForegroundColor Green
Write-Host "========================================================================" -ForegroundColor Green
