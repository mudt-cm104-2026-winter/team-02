# Architecture 

## Architecture of our stack

## Overview
- Our stack consists of two different things run in containers: app, our web application, and db, a Postgres database. Both are defined in compose.ymal,so the whole stack starts with one command: docker compose up -d. The only thing needed on the laptop is Docker. Python and everything else is run inside the containers.

- app runs our application. It is build from Dockerfile, and the same image is set on Docker Hub as judyahmad/team-02:v1. This means the stack can either build the image locally or pull the image from Docker Hub.

- db runs Postgres from the official image postgres:17-alpine. We put the version instead of using :latest, so that every person in the team gets the same database.

## Connection between app and database

- Compose puts both containers into one network and gives each container a name, which is the name of its service. The app therefore connects to the database at db:5432. It cannot use localhost, because inside the app container localhost means the app container itself, not the database.

## Environment file (.env)
- The .env file contains username and password that are needed by our containers. Docker Compose reads these values and passes them to the appropriate services. This keeps configuration separate from the application code and avoids hardcoding passwords in our files. The .env file is not committed to GitHub. Instead, we provide an .env.example file with placeholder values.

## Named volume
- The named volume is used to store the database data outside the database container. PostgreSQL stores its data in /var/lib/postgresql/data, which is connected to this volume. This means that database entries are not lost when we stop or remove the containers. The data remains available when we start the stack again with Docker Compose. 

## Browser 
- The browser is where the user accesses our web application. The user opens http://localhost:8080 in the browser. The browser does not run inside Docker. It communicates with the app container through the port that we expose on the Docker host.

# The map
![Architecture of our stack](architecture.jpeg)
