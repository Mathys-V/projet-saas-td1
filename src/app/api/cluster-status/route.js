import { NextResponse } from 'next/server';
import { getDatabase } from '@/lib/mongodb';

export const dynamic = 'force-dynamic';

export async function GET() {
  try {
    const { client, db } = await getDatabase();
    const adminDb = client.db('admin');

    let shardsList = [];
    let isSharded = false;

    try {
      const listShardsResult = await adminDb.command({ listShards: 1 });
      if (listShardsResult?.shards) {
        shardsList = listShardsResult.shards;
        isSharded = true;
      }
    } catch {
      // Si la commande listShards échoue (cluster non sharded ou droits restreints)
      isSharded = false;
    }

    // Répartition de la collection tasks
    const tasksCount = await db.collection('tasks').countDocuments();
    const companiesCount = await db.collection('companies').countDocuments();
    const projectsCount = await db.collection('projects').countDocuments();

    return NextResponse.json({
      success: true,
      cluster: {
        isSharded,
        router: 'mongos (Port 27017)',
        totalShards: shardsList.length,
        shards: shardsList.map((s) => ({
          id: s._id,
          host: s.host,
          state: s.state,
        })),
        highAvailability: {
          replicaSets: ['configrs (3 nœuds)', 'shard1rs (3 nœuds)', 'shard2rs (3 nœuds)'],
          automaticFailover: true,
          retryWrites: true,
          retryReads: true,
        },
        collections: {
          tasks: {
            count: tasksCount,
            shardKey: '{ companyId: "hashed" }',
          },
          companies: { count: companiesCount },
          projects: { count: projectsCount },
        },
      },
    });
  } catch (error) {
    console.error('Erreur API /api/cluster-status:', error);
    return NextResponse.json(
      {
        success: false,
        error: error.message,
      },
      { status: 500 }
    );
  }
}
