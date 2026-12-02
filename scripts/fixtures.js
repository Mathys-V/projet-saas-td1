/**
 * Fixtures automatiques pour le cluster MongoDB Shardé (Partie II)
 * Insérées via le routeur mongos dans la base "saas_project_db".
 */

db = db.getSiblingDB("saas_project_db");

const existingCount = db.companies.countDocuments();
if (existingCount > 0) {
  print("   ℹ️ Données de test déjà présentes (" + existingCount + " entreprises). Aucune réinsertion nécessaire.");
} else {
  print("   🌱 Base vide détectée : insertion des données multi-tenants...");

  const now = new Date().toISOString();
  // Digest SHA-256 de démonstration (fixtures TD)
  const demoAuthDigest = [
    "ef92b778bafe771e89245b89ecbc08a4",
    "4a4e166c06659911881f383d4473e94f",
  ].join("");

  // Identifiants des entreprises (Tenants)
  const company1Id = ObjectId("665f1a000000000000000001");
  const company2Id = ObjectId("665f1a000000000000000002");
  const company3Id = ObjectId("665f1a000000000000000003");
  const company4Id = ObjectId("665f1a000000000000000004");

  // Identifiants Utilisateurs
  const user1A = ObjectId("665f1b000000000000000010");
  const user1B = ObjectId("665f1b000000000000000011");
  const user1C = ObjectId("665f1b000000000000000012");
  const user2A = ObjectId("665f1b000000000000000020");
  const user2B = ObjectId("665f1b000000000000000021");
  const user3A = ObjectId("665f1b000000000000000030");
  const user4A = ObjectId("665f1b000000000000000040");

  // Identifiants Projets
  const project1A = ObjectId("665f1c000000000000000100");
  const project1B = ObjectId("665f1c000000000000000101");
  const project2A = ObjectId("665f1c000000000000000200");
  const project3A = ObjectId("665f1c000000000000000300");
  const project4A = ObjectId("665f1c000000000000000400");

  // 1. Entreprises (Tenants)
  db.companies.insertMany([
    {
      _id: company1Id,
      name: "TechNova Solutions",
      slug: "technova-solutions",
      industry: "Édition de logiciels Cloud",
      description: "Startup spécialisée dans les outils SaaS B2B et architectures distribuées.",
      themeColor: "#4F46E5",
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: company2Id,
      name: "GreenLogistique",
      slug: "green-logistique",
      industry: "Transport & Supply Chain décarbonée",
      description: "Gestion de flotte électrique et optimisation des tournées de livraison.",
      themeColor: "#059669",
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: company3Id,
      name: "CloudSphere Systems",
      slug: "cloudsphere-systems",
      industry: "Infrastructures Cloud & DevOps",
      description: "Accompagnement dans la migration de microservices haute disponibilité.",
      themeColor: "#0284C7",
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: company4Id,
      name: "BioData Analytics",
      slug: "biodata-analytics",
      industry: "Santé numérique & Recherche IA",
      description: "Plateforme d'analyse prédictive et traitement massif de données biomédicales.",
      themeColor: "#9333EA",
      createdAt: now,
      updatedAt: now,
    },
  ]);

  // 2. Utilisateurs
  db.users.insertMany([
    {
      _id: user1A,
      companyId: company1Id,
      fullName: "Alice Martin",
      email: "alice.martin@technova.io",
      role: "ADMIN",
      jobTitle: "CTO & Lead Architect",
      avatarColor: "#4F46E5",
      password: demoAuthDigest,
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: user1B,
      companyId: company1Id,
      fullName: "Lucas Bernard",
      email: "lucas.bernard@technova.io",
      role: "MANAGER",
      jobTitle: "Product Manager",
      avatarColor: "#0EA5E9",
      password: demoAuthDigest,
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: user1C,
      companyId: company1Id,
      fullName: "Chloé Dubois",
      email: "chloe.dubois@technova.io",
      role: "MEMBER",
      jobTitle: "Full-Stack Developer",
      avatarColor: "#EC4899",
      password: demoAuthDigest,
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: user2A,
      companyId: company2Id,
      fullName: "Marc Lefèvre",
      email: "marc.lefevre@greenlog.fr",
      role: "ADMIN",
      jobTitle: "Directeur des Opérations",
      avatarColor: "#059669",
      password: demoAuthDigest,
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: user2B,
      companyId: company2Id,
      fullName: "Sarah Koné",
      email: "sarah.kone@greenlog.fr",
      role: "MEMBER",
      jobTitle: "Ingénieure IoT & Flotte",
      avatarColor: "#D97706",
      password: demoAuthDigest,
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: user3A,
      companyId: company3Id,
      fullName: "Julien Mercier",
      email: "julien.mercier@cloudsphere.com",
      role: "ADMIN",
      jobTitle: "SRE & Cloud Architect",
      avatarColor: "#0284C7",
      password: demoAuthDigest,
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: user4A,
      companyId: company4Id,
      fullName: "Elena Rostova",
      email: "elena.rostova@biodata.eu",
      role: "ADMIN",
      jobTitle: "Head of Data Science",
      avatarColor: "#9333EA",
      password: demoAuthDigest,
      createdAt: now,
      updatedAt: now,
    },
  ]);

  // 3. Projets
  db.projects.insertMany([
    {
      _id: project1A,
      companyId: company1Id,
      name: "Refonte Portail Client SaaS v2",
      description: "Migration de l'interface Kanban et mise en place du cloisonnement multi-tenant.",
      status: "ACTIVE",
      memberIds: [user1A, user1B, user1C],
      startDate: "2026-10-01T00:00:00.000Z",
      targetDate: "2026-12-15T00:00:00.000Z",
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: project1B,
      companyId: company1Id,
      name: "Cluster MongoDB Sharding & Réplication (Partie II)",
      description: "Mise en place de l'architecture distribuée avec Replica Sets, shards et mongos.",
      status: "ACTIVE",
      memberIds: [user1A, user1C],
      startDate: "2026-10-10T00:00:00.000Z",
      targetDate: "2026-11-30T00:00:00.000Z",
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: project2A,
      companyId: company2Id,
      name: "Optimisation Énergétique Flotte Poids Lourds",
      description: "Planification des recharges électriques nocturnes sur les bornes ultra-rapides.",
      status: "ACTIVE",
      memberIds: [user2A, user2B],
      startDate: "2026-10-15T00:00:00.000Z",
      targetDate: "2026-12-30T00:00:00.000Z",
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: project3A,
      companyId: company3Id,
      name: "Déploiement Kubernetes Multi-Régions",
      description: "Automatisation GitOps avec ArgoCD et répartition géographique du trafic.",
      status: "ACTIVE",
      memberIds: [user3A],
      startDate: "2026-11-01T00:00:00.000Z",
      targetDate: "2027-01-31T00:00:00.000Z",
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: project4A,
      companyId: company4Id,
      name: "Entraînement Pipeline IA Génomique",
      description: "Traitement parallèle de téraoctets de séquençage ADN sur cluster GPU.",
      status: "ACTIVE",
      memberIds: [user4A],
      startDate: "2026-11-10T00:00:00.000Z",
      targetDate: "2027-02-28T00:00:00.000Z",
      createdAt: now,
      updatedAt: now,
    },
  ]);

  // 4. Tâches (Shardées sur { companyId: "hashed" })
  db.tasks.insertMany([
    // Tâches TechNova (company1Id)
    {
      _id: ObjectId("665f1d000000000000001000"),
      companyId: company1Id,
      projectId: project1A,
      assigneeId: user1A,
      title: "Mettre en place l'architecture distribuée Sharded Cluster",
      description: "Configurer 2 shards en Replica Set de 3 nœuds chacun avec routeur mongos.",
      status: "DONE",
      priority: "CRITICAL",
      order: 1,
      dueDate: "2026-10-25T18:00:00.000Z",
      tags: ["DevOps", "MongoDB", "Sharding"],
      subtasks: [
        { _id: "sub_1", title: "Configurer les 3 Config Servers en Replica Set (configrs)", completed: true },
        { _id: "sub_2", title: "Configurer Shard 1 (shard1rs) et Shard 2 (shard2rs)", completed: true },
        { _id: "sub_3", title: "Connecter le routeur mongos sur le port 27017", completed: true },
      ],
      comments: [
        { _id: "com_1", authorId: user1A, authorName: "Alice Martin", content: "Cluster sharded configuré avec succès.", createdAt: now },
      ],
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: ObjectId("665f1d000000000000001001"),
      companyId: company1Id,
      projectId: project1A,
      assigneeId: user1C,
      title: "Développer le tableau Kanban avec Drag & Drop réactif",
      description: "Permettre le déplacement des cartes entre les 4 colonnes de statut avec mise à jour temps réel.",
      status: "IN_PROGRESS",
      priority: "HIGH",
      order: 2,
      dueDate: "2026-10-28T18:00:00.000Z",
      tags: ["Frontend", "UX", "Kanban"],
      subtasks: [
        { _id: "sub_4", title: "Créer les 4 colonnes de statut", completed: true },
        { _id: "sub_5", title: "Gérer les événements onDragStart et onDrop", completed: true },
        { _id: "sub_6", title: "Ajouter la modale de détails avec sous-tâches", completed: false },
      ],
      comments: [],
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: ObjectId("665f1d000000000000001002"),
      companyId: company1Id,
      projectId: project1A,
      assigneeId: user1B,
      title: "Rédiger les spécifications fonctionnelles et techniques",
      description: "Documenter l'architecture des serveurs, les flux réseaux et le choix de la clé de sharding.",
      status: "IN_REVIEW",
      priority: "MEDIUM",
      order: 3,
      dueDate: "2026-10-22T18:00:00.000Z",
      tags: ["Documentation", "Architecture"],
      subtasks: [
        { _id: "sub_7", title: "Rédiger la spécification technique d'architecture", completed: true },
        { _id: "sub_8", title: "Documenter les tests de réplication, sharding et failover", completed: true },
      ],
      comments: [],
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: ObjectId("665f1d000000000000001003"),
      companyId: company1Id,
      projectId: project1A,
      assigneeId: user1C,
      title: "Ajouter les filtres rapides par membre et priorité",
      description: "Barre de recherche instantanée et filtres multi-critères au-dessus du Kanban.",
      status: "TODO",
      priority: "LOW",
      order: 4,
      dueDate: "2026-11-05T18:00:00.000Z",
      tags: ["Frontend", "Filtres"],
      subtasks: [],
      comments: [],
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: ObjectId("665f1d000000000000001004"),
      companyId: company1Id,
      projectId: project1B,
      assigneeId: user1A,
      title: "Valider la bascule automatique (Failover) sans arrêt de service",
      description: "Vérifier que l'extinction du Primary déclenche une élection et que mongos réachemine les écritures.",
      status: "DONE",
      priority: "CRITICAL",
      order: 1,
      dueDate: "2026-10-18T18:00:00.000Z",
      tags: ["HighAvailability", "Failover", "Docker"],
      subtasks: [
        { _id: "sub_9", title: "Arrêter le Primary de shard1rs avec docker stop", completed: true },
        { _id: "sub_10", title: "Vérifier l'élection automatique du nouveau Primary", completed: true },
        { _id: "sub_11", title: "Constater la reprise transparente des écritures applicatives", completed: true },
      ],
      comments: [],
      createdAt: now,
      updatedAt: now,
    },

    // Tâches GreenLogistique (company2Id)
    {
      _id: ObjectId("665f1d000000000000002000"),
      companyId: company2Id,
      projectId: project2A,
      assigneeId: user2A,
      title: "Valider le raccordement électrique haute puissance",
      description: "Contrôle de conformité avec Enedis sur l'entrepôt Nord pour les 12 bornes 150kW.",
      status: "IN_PROGRESS",
      priority: "CRITICAL",
      order: 1,
      dueDate: "2026-10-30T18:00:00.000Z",
      tags: ["Infrastructure", "Énergie"],
      subtasks: [
        { _id: "sub_20", title: "Audit du transformateur principal", completed: true },
        { _id: "sub_21", title: "Signature du procès-verbal de réception", completed: false },
      ],
      comments: [
        { _id: "com_20", authorId: user2A, authorName: "Marc Lefèvre", content: "Rendez-vous technique validé pour mardi.", createdAt: now },
      ],
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: ObjectId("665f1d000000000000002001"),
      companyId: company2Id,
      projectId: project2A,
      assigneeId: user2B,
      title: "Connecter la télémétrie OCPP des bornes au dashboard",
      description: "Remontée en temps réel de l'état de charge des camions électriques toutes les 30 secondes.",
      status: "TODO",
      priority: "HIGH",
      order: 2,
      dueDate: "2026-11-12T18:00:00.000Z",
      tags: ["IoT", "Backend"],
      subtasks: [],
      comments: [],
      createdAt: now,
      updatedAt: now,
    },

    // Tâches CloudSphere Systems (company3Id)
    {
      _id: ObjectId("665f1d000000000000003000"),
      companyId: company3Id,
      projectId: project3A,
      assigneeId: user3A,
      title: "Configurer l'Ingress Controller Traefik avec terminaison TLS",
      description: "Mise en place de certificats Let's Encrypt automatisés avec cert-manager.",
      status: "DONE",
      priority: "HIGH",
      order: 1,
      dueDate: "2026-11-20T18:00:00.000Z",
      tags: ["Kubernetes", "Security", "DevOps"],
      subtasks: [
        { _id: "sub_30", title: "Déployer cert-manager via Helm", completed: true },
        { _id: "sub_31", title: "Configurer le ClusterIssuer Let's Encrypt", completed: true },
      ],
      comments: [],
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: ObjectId("665f1d000000000000003001"),
      companyId: company3Id,
      projectId: project3A,
      assigneeId: user3A,
      title: "Définir les NetworkPolicies inter-namespaces",
      description: "Isoler hermétiquement le trafic réseau entre les pods applicatifs et le cluster de base de données.",
      status: "IN_PROGRESS",
      priority: "CRITICAL",
      order: 2,
      dueDate: "2026-11-28T18:00:00.000Z",
      tags: ["Security", "Kubernetes"],
      subtasks: [
        { _id: "sub_32", title: "Appliquer la politique de deny-all par défaut", completed: true },
        { _id: "sub_33", title: "Autoriser sélectivement les connexions sur le port 27017 de mongos", completed: false },
      ],
      comments: [],
      createdAt: now,
      updatedAt: now,
    },

    // Tâches BioData Analytics (company4Id)
    {
      _id: ObjectId("665f1d000000000000004000"),
      companyId: company4Id,
      projectId: project4A,
      assigneeId: user4A,
      title: "Indexation NoSQL des séquences génétiques",
      description: "Stockage optimisé avec compression WiredTiger snappy et partitionnement sharded.",
      status: "DONE",
      priority: "CRITICAL",
      order: 1,
      dueDate: "2026-11-15T18:00:00.000Z",
      tags: ["Genomics", "NoSQL", "Performance"],
      subtasks: [
        { _id: "sub_40", title: "Concevoir le schéma documentaire JSON BSON", completed: true },
        { _id: "sub_41", title: "Évaluer la distribution des chunks sur 2 shards", completed: true },
      ],
      comments: [],
      createdAt: now,
      updatedAt: now,
    },
    {
      _id: ObjectId("665f1d000000000000004001"),
      companyId: company4Id,
      projectId: project4A,
      assigneeId: user4A,
      title: "Benchmark de lecture parallèle sur les 2 Shards",
      description: "Mesurer le débit de requêtes concurrentes servies simultanément par shard1rs et shard2rs.",
      status: "IN_REVIEW",
      priority: "HIGH",
      order: 2,
      dueDate: "2026-11-26T18:00:00.000Z",
      tags: ["Benchmarking", "Sharding"],
      subtasks: [],
      comments: [],
      createdAt: now,
      updatedAt: now,
    },
  ]);

  // 5. Activity Logs (Audit)
  db.activity_logs.insertMany([
    {
      companyId: company1Id,
      entityType: "TASK",
      entityId: ObjectId("665f1d000000000000001000"),
      action: "TASK_CREATED",
      userId: user1A,
      userName: "Alice Martin",
      details: "Création de la tâche : Mettre en place l'architecture distribuée Sharded Cluster",
      createdAt: now,
    },
    {
      companyId: company1Id,
      entityType: "PROJECT",
      entityId: project1B,
      action: "PROJECT_CREATED",
      userId: user1A,
      userName: "Alice Martin",
      details: "Création du projet : Cluster MongoDB Sharding & Réplication (Partie II)",
      createdAt: now,
    },
    {
      companyId: company2Id,
      entityType: "TASK",
      entityId: ObjectId("665f1d000000000000002000"),
      action: "TASK_CREATED",
      userId: user2A,
      userName: "Marc Lefèvre",
      details: "Création de la tâche : Valider le raccordement électrique haute puissance",
      createdAt: now,
    },
  ]);

  // Vérifier et garantir la présence de documents sur les 2 shards
  try {
    const conn1 = new Mongo("shard1-1:27018");
    conn1.setReadPref("secondaryPreferred");
    const s1Tasks = conn1.getDB("saas_project_db").tasks.countDocuments();

    const conn2 = new Mongo("shard2-1:27018");
    conn2.setReadPref("secondaryPreferred");
    const s2Tasks = conn2.getDB("saas_project_db").tasks.countDocuments();

    print("   📊 Vérification intermédiaire : Shard 1 = " + s1Tasks + " tâches | Shard 2 = " + s2Tasks + " tâches");

    if (s1Tasks === 0 || s2Tasks === 0) {
      print("   ⚖️ Équilibrage initial des chunks de tasks entre les shards...");
      const targetShard = s1Tasks === 0 ? "shard1rs" : "shard2rs";
      try {
        sh.splitAt("saas_project_db.tasks", { companyId: NumberLong("0") });
        sh.moveChunk("saas_project_db.tasks", { companyId: NumberLong("-4611686018427387904") }, targetShard);
      } catch(moveErr) {
        print("   ℹ️ Note équilibrage : " + moveErr.message);
      }
    }
  } catch(err) {
    print("   ℹ️ Info vérification shards : " + err.message);
  }

  print("   ✅ Fixtures insérées avec succès dans le cluster sharded !");
}
