# Automatisation · Leo DOBOS

## 1. Conteneurs

Le modèle fourni par IUT-Metz-Kevin contient le code NestJS. package.json déclare les scripts et les plages de versions. package-lock.json fixe les versions résolues, ce qui permet à npm ci de reproduire l’installation.

Le réseau utilisateur Docker résout le nom db. Dans le conteneur de l’API, localhost désigne l’API elle-même. La commande du fichier 2.2.md désactive le DNS avec une option incompatible avec docker network create. J’utilise un réseau bridge avec un alias db et sans exposition du port SQL à l’hôte.

Le Dockerfile copie les manifestes avant les sources. Modifier uniquement un contrôleur permet de réutiliser la couche npm ci. Le second étage contient le code compilé et les dépendances de production. L’utilisateur node limite les privilèges du processus.

### Mesures à effectuer avec Docker

Depuis la racine, dans Bash, avec jq et curl installés, exécuter les commandes suivantes. Le premier build conserve les dépendances de développement pour la comparaison.

```bash
sed '/^FROM node:24-alpine$/,$d;s/ && npm prune --omit=dev//' Dockerfile | docker build -f - -t excuses:avant .
docker build -t excuses:ci .
docker image inspect excuses:avant excuses:ci --format '{{.RepoTags}} {{.Size}} octets'
bash scripts/smoke.sh
```

Le script vérifie SELECT 1 depuis un client distinct, l’utilisateur et les routes, puis détruit uniquement ses conteneurs et son réseau. Tailles et cache non mesurés ici.

### Première publication manuelle

Avec un jeton classique limité à write:packages, depuis Bash, sans écrire le jeton dans un fichier du dépôt, exécuter les commandes suivantes.

```bash
read -rsp 'Jeton GHCR ' PAT
printf '%s' "$PAT" | docker login ghcr.io -u Cridox57 --password-stdin
unset PAT
sha=$(git rev-parse HEAD)
image=ghcr.io/cridox57/excuses-as-a-service:$sha
docker build --build-arg GIT_SHA="$sha" --build-arg BUILD_DATE="$(date -u +%FT%TZ)" -t "$image" .
docker push "$image"
docker logout ghcr.io
```

Le chemin du paquet doit être en minuscules. Le label source relie le paquet au dépôt dès la construction. Rendre le paquet public, puis créer un service Render Existing Image avec cette image et DATABASE_URL de Neon incluant sslmode=require. Conserver cette URL uniquement côté service.

## 2. Pipeline

Sur une PR, test et security travaillent en parallèle. Le runner contacte le port publié de PostgreSQL sur localhost. Sur main, la publication attend les deux contrôles, Trivy et un essai du conteneur. Le tag sha- suivi du SHA complet identifie la version à déployer.

Configurer les secrets Actions RENDER_DEPLOY_HOOK et DISCORD_WEBHOOK_URL puis la variable APP_URL sans slash final. Sans APP_URL le déploiement est ignoré. Sans webhook Discord aucun message ne part. Exiger test et security avant fusion dans les règles de main.

Sur des branches temporaires séparées, une mauvaise indentation doit empêcher le chargement du workflow et une URL SQL erronée doit bloquer les tests de bout en bout. Corriger chaque branche puis comparer les runs. Un YAML invalide ne peut pas envoyer sa propre notification.

Pour revenir à une version publiée par la CI, exporter APP_URL et RENDER_DEPLOY_HOOK dans le shell puis lancer la commande suivante avec un SHA complet déjà validé. Le script contrôle /version puis /health.

```bash
IMAGE="ghcr.io/cridox57/excuses-as-a-service:sha-${ANCIEN_SHA:?}" bash scripts/deploy.sh
```

## 3. Inspection et sabotage

Les quatre fichiers .patch sont absents de l’archive. Les résultats ci-dessous sont des prévisions.

| Patch | Premier contrôle attendu | Explication |
| --- | --- | --- |
| 01-test-casse | test | La valeur du compteur après le vote diverge de l’assertion unitaire. |
| 02-dependance | image sur main | Trivy bloque une vulnérabilité HIGH ou CRITICAL si la dépendance reste dans l’image finale. |
| 03-secret | security | Gitleaks reconnaît un motif de jeton dans les fichiers suivis. |
| 04-piege-qui-passe | image après ajout du smoke test | Les tests initiaux ne font pas exécuter la requête aléatoire sur PostgreSQL. |

Pour chaque fichier, partir d’une branche propre, exécuter git apply --check puis git apply, relever le premier message d’erreur du run, annuler avec git apply -R et vérifier le retour au vert. Le job image est limité aux push sur main. Une PR verte ne prouve donc pas que Trivy a analysé le paquet.

### Fiche d’incident prévisionnelle du patch 4

- Symptôme attendu sur /excuses/random, HTTP 500. Comparer /health et /excuses. Aucun journal Render recueilli.
- Avant le smoke test, aucun échec attendu si la compilation passe. Ensuite le job image doit échouer avant la publication.
- Point à examiner dans le modèle, src/excuses/excuses.service.ts ligne 21. La requête utilise RANDOM() avec PostgreSQL. Le diff manque pour identifier la modification exacte.
- Couverture manquante, /health ne lance aucune requête SQL et /excuses utilise findAll au lieu de findRandom.
- Rétablissement, redéployer le dernier SHA sain puis annuler le changement fautif.
- Prévention, curl -f sur la route réelle et validation du champ text avant le push.

## Vérifications locales

Node 24.24.0 et PostgreSQL 16.16. npm ci, lint et build réussis. Quatre tests unitaires et cinq tests de bout en bout réussis. Réponses obtenues sur /health (ok), /version (local), /excuses et /excuses/random. Les exécutions Docker, Actions, Render et Discord restent à vérifier.
