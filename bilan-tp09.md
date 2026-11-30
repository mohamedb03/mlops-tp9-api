# TP09 - Bilan

> Poste : macOS (Apple Silicon, 8 coeurs), Python 3.13, scikit-learn 1.9.1.
> **Modele** : le TP02 etant absent de ce poste, `models/model.pkl` est un modele de
> substitution (foret 300 arbres / profondeur 12, memes 4 variables, donnees synthetiques,
> voir `../tp2-substitut/generer_modele.py`). Mme Benali -> **0,7685** au lieu de 0,8899 ;
> tous les codes HTTP et comportements sont identiques a ceux attendus.
> **Port** : 8000 etant occupe par un conteneur Airbyte, l'API de la partie B a ecoute sur 8010.

## Mesures (etapes 6 et 7)
| Mesure                          | req/s | mediane  | p95       |
|---------------------------------|-------|----------|-----------|
| Modele charge une seule fois    | 34    | 29.2 ms  | 31.2 ms   |
| Modele recharge a chaque appel  | 13    | 69.0 ms  | 126.1 ms  |
| 1 processus, 20 clients         | 34    | 478.6 ms | 1290.1 ms |
| 2 processus, 20 clients         | 97    | 206.7 ms | 310.0 ms  |

Rapport des medianes lent / rapide : 69.0 / 29.2 = **x2,4**. Gain 1 -> 2 processus : **x2,9** en debit.

## Securite (etapes 9 a 16)
| Pratique             | Attaque            | Brouillon                                   | Version securisee                              |
|----------------------|--------------------|---------------------------------------------|------------------------------------------------|
| 1 HTTPS              | espion             | cle `admin` et dossier lus en clair         | octets chiffres (TLS), 200 OK pour le client   |
| 2 Cle d'API          | dictionnaire       | cle trouvee en 11 essais (`admin`)          | 14 essais, 14 x 401 : echec                    |
| 3 Secrets            | docker history     | cle visible (`docker history`, `printenv`)  | aucune ligne, aucune cle dans l'image          |
| 4 Validation         | entrees piegees    | 3 x 200 absurdes + 3 x 500                  | 6 x 422, champ fautif indique                  |
| 5 Limite de debit    | 100 requetes       | 100 x 200                                   | 58 x 200 + 42 x 429, puis 429 a l'appel suivant |
| 6 Erreurs discretes  | montant = abc      | 500, 6069 caracteres (chemin, ligne, libs)  | 422, 151 caracteres ; brouillon corrige : 21 caracteres |
| 7 Sans privileges    | touch dans models/ | root, `modele_pirate.pkl` cree              | app, Permission denied                         |
| 8 Journal            | lecture des logs   | `cle=admin donnees={...}` en clair          | id, version, proba, duree ; 401/422/429 visibles, 0 ligne avec la cle |
