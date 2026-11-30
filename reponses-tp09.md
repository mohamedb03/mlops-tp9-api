# TP09 - Réponses aux questions

> Mesures relevées sur ce poste (macOS, 8 cœurs). Modèle de substitution : Mme Benali → 0,7685
> (0,8899 avec le vrai modèle du TP02). Les sorties brutes sont dans `captures/`.

## Question 1 : 500 ou 422
C'est **FastAPI (422)** qui aide le développeur du client. Un 500 dit « le serveur a planté » :
le client ne sait pas si c'est sa faute, ni quoi corriger, et il reçoit une page HTML illisible
par un programme. Un 422 dit « vos données sont invalides » (erreur 4xx, donc côté client), en
JSON, et indique le champ fautif (`loc: ["body","montant"]`), le type d'erreur (`float_parsing`)
et la valeur reçue (`"abc"`). Le développeur corrige directement ; il sait aussi qu'il est inutile
de renvoyer la même requête.

## Question 2 : 404, 405 et 422
- **404 Not Found** : l'adresse n'existe pas (`POST /predict` : l'ancienne route, remplacée par `/v1/predict`).
- **405 Method Not Allowed** : l'adresse existe, mais pas avec cette méthode (`GET /v1/predict`
  alors que seule `POST` est prévue).
- **422 Unprocessable Content** : bonne adresse, bonne méthode, mais le corps ne respecte pas le
  schéma `Transaction` (`montant=-5` hors bornes, `pays=MA` champ interdit).

Les trois sont des erreurs du client (4xx), de la plus grossière (adresse) à la plus fine (contenu).

## Question 3 : Chargement unique
Médianes : **29,2 ms** (modèle chargé une fois) contre **69,0 ms** (rechargé à chaque appel), soit
un rapport de **×2,4** (débit 34 contre 13 req/s ; p95 31,2 contre 126,1 ms).
Les cinq tests passent quand même avec `main_lent.py` car ce sont des **tests fonctionnels** : ils
ne vérifient que les codes HTTP et la valeur renvoyée, qui sont identiques ; aucun ne mesure le
temps. Il aurait fallu un **test de performance / de charge** (ou un test de non-régression de
latence) : par exemple envoyer N requêtes et vérifier que la médiane ou le p95 reste sous un
seuil (« p95 < 50 ms »), ou vérifier que `joblib.load` n'est appelé qu'une fois.

## Question 4 : Plusieurs processus
Débits avec 20 clients : **34 req/s** (1 processus) et **97 req/s** (2 processus), médiane
478,6 → 206,7 ms. Avec `--workers 2`, la limite de 60 requêtes/minute **n'est plus respectée
exactement** : le dictionnaire `appels` est en mémoire, **propre à chaque processus**. Chaque
processus compte de son côté ; selon la répartition des connexions, une même clé peut obtenir
jusqu'à 2 × 60 = 120 requêtes par minute. Il faut un compteur partagé (Redis) ou une passerelle
(Nginx, API gateway) qui applique la limite devant tous les processus.

## Question 5 : HTTPS et clé
Non. En HTTP, l'en-tête `X-API-Key` circule en clair : l'espion aurait lu la clé de 43 caractères
aussi facilement que `admin`, et l'aurait réutilisée telle quelle. La longueur protège contre la
devinette, pas contre l'écoute. Il faut **toujours combiner** une clé forte (aléatoire, gardée
secrète) **et HTTPS** (qui la chiffre en transit).

## Question 6 : Deviner la clé
`verifier_cle` est appelée avant `limiter_debit`, et le compteur est indexé par clé : une clé
fausse n'est jamais comptée. Protections possibles :
- limiter aussi **par adresse IP** (ou par client) **les échecs d'authentification** : par exemple
  au-delà de 10 réponses 401 par minute, répondre 429 ou bloquer l'IP temporairement, avec un
  délai croissant (backoff) ;
- placer cette limite dans une passerelle / un pare-feu applicatif (fail2ban, WAF) ;
- alerter sur un pic de 401 dans le journal (pratique 8) ;
- garder des clés longues et aléatoires (43 caractères = 256 bits : l'espace est de toute façon
  impossible à parcourir), avec rotation régulière.

## Question 7 : Le fichier .env
- `.gitignore` : pour que la clé n'entre **jamais dans le dépôt Git** (et son historique, publié sur GitHub).
- `.dockerignore` : pour que `COPY` ne la copie **pas dans l'image**, que tout possesseur de
  l'image pourrait lire. Les deux sont des canaux de diffusion distincts ; il faut fermer les deux.

En production, la clé vient d'un **gestionnaire de secrets** (HashiCorp Vault, AWS Secrets
Manager, Azure Key Vault, GCP Secret Manager, secrets Kubernetes) ou des variables d'environnement
injectées par la plateforme au lancement, jamais du code ni de l'image.

## Question 8 : nuit = 7
Une erreur 500 se voit : le client sait que quelque chose a échoué, et elle apparaît dans le
journal. Une probabilité renvoyée pour `nuit = 7` (ou pour un montant négatif) est une **erreur
silencieuse** : la réponse a l'air valide (200, `fraude: true`), elle est utilisée pour bloquer ou
accepter une transaction réelle, alors que le modèle n'a jamais vu de telles valeurs et que son
résultat n'a aucun sens. Personne n'est alerté, et un attaquant peut exploiter ces entrées hors
domaine pour manipuler la décision (par exemple un montant négatif qui fait tomber la probabilité
à 0,30 et passer la fraude).

## Question 9 : Code ou déploiement
| Pratique | Assurée par |
|---|---|
| 2 Clé d'API (`APIKeyHeader`, `compare_digest`) | code |
| 4 Validation (schéma `Transaction`) | code |
| 6 Erreurs discrètes (`debug=False`, réponses 422) | code |
| 8 Journal sans données personnelles | code |
| 5 Limite de débit | code ici (`limiter_debit`) ; en production plutôt le déploiement (passerelle, Redis) |
| 1 HTTPS | déploiement (certificat sur uvicorn, ou Nginx / passerelle devant l'API) |
| 3 Secrets | déploiement (`.env` au lancement, coffre à secrets ; le code se contente de lire `os.environ`) |
| 7 Sans privilèges | déploiement (`USER app` dans le Dockerfile, conteneur) |

Le code et le déploiement sont complémentaires : une API bien écrite reste vulnérable si elle est
servie en HTTP, en root, avec une clé dans l'image.
