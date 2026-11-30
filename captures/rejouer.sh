#!/bin/bash
# Rejoue une capture du TP09 dans un seul terminal : bash captures/rejouer.sh 1|2|3|4
# A lancer depuis tp9-api. Les serveurs sont demarres puis arretes automatiquement.
cd "$(dirname "$0")/.." || exit 1
source ../.venv/bin/activate
CLE=$(cut -d= -f2 .env)
attendre() { for i in $(seq 40); do curl -sk "$1" >/dev/null && return; sleep 1; done; }
arreter() { pkill -f "uvicorn api\." ; pkill -f "flask --app"; pkill -f espion.py; } 2>/dev/null
trap arreter EXIT
clear

case "$1" in
1)  flask --app flask_app run --port 5001 >/dev/null 2>&1 &
    uvicorn fastapi_app:app --port 8010 >/dev/null 2>&1 &
    attendre http://localhost:5001/health; attendre http://localhost:8010/health
    echo "=== Capture 1 : Flask (5001) puis FastAPI (8010), montant=abc ==="
    echo "\$ python appel.py POST http://localhost:5001/predict montant=abc"
    python appel.py POST http://localhost:5001/predict montant=abc
    echo; echo "\$ python appel.py POST http://localhost:8010/predict montant=abc"
    python appel.py POST http://localhost:8010/predict montant=abc ;;
2)  uvicorn api.brouillon:app --port 8001 >/dev/null 2>&1 &
    uvicorn api.main_securisee:app --port 8443 --env-file .env \
        --ssl-certfile certs/server.pem --ssl-keyfile certs/server.key >/dev/null 2>&1 &
    attendre http://localhost:8001/docs; attendre https://localhost:8443/health
    echo "=== Capture 2a : espion devant le brouillon (HTTP) ==="
    python -u attaques/espion.py 9001 8001 & sleep 1
    python appel.py POST http://localhost:9001/v1/predict --cle admin >/dev/null; sleep 1
    pkill -f espion.py; sleep 1
    echo; echo "=== Capture 2b : espion devant la version securisee (HTTPS) ==="
    python -u attaques/espion.py 9443 8443 & sleep 1
    python appel.py POST https://localhost:9443/v1/predict --cle "$CLE"; sleep 1 ;;
3)  uvicorn api.brouillon:app --port 8001 >/dev/null 2>&1 &
    uvicorn api.main_securisee:app --port 8443 --env-file .env \
        --ssl-certfile certs/server.pem --ssl-keyfile certs/server.key >/dev/null 2>&1 &
    attendre http://localhost:8001/docs; attendre https://localhost:8443/health
    echo "=== Capture 3 : dictionnaire sur le brouillon puis sur la version securisee ==="
    python attaques/deviner_cle.py http://localhost:8001/v1/predict
    echo; python attaques/deviner_cle.py https://localhost:8443/v1/predict ;;
4)  echo "=== Capture 4 : whoami et touch dans les deux conteneurs ==="
    docker build -q -f Dockerfile.mauvais -t fraude-api:mauvais . >/dev/null
    docker rm -f mauvais securisee >/dev/null 2>&1
    docker run -d --name mauvais -p 8081:8000 fraude-api:mauvais >/dev/null
    docker run -d --name securisee -p 8082:8000 --env-file .env fraude-api:securisee >/dev/null
    for c in mauvais securisee; do
        echo "\$ docker exec $c whoami"; docker exec $c whoami
        echo "\$ docker exec $c touch models/modele_pirate.pkl"; docker exec $c touch models/modele_pirate.pkl
        echo "\$ docker exec $c ls -l models"; docker exec $c ls -l models; echo
    done
    echo "(nettoyage apres la capture : docker rm -f mauvais securisee && docker rmi fraude-api:mauvais)" ;;
*)  echo "usage : bash captures/rejouer.sh 1|2|3|4" ;;
esac
