# Operations

## Starting the application

To start the application and database, first create the .env file: cp .env.example .env

Then run: docker compose up -d

The application is available at http://localhost:8080.

## Stopping the application

To stop and remove the containers: docker compose down

The database data is preserved because it is stored in a named volume.

To also delete the database data: docker compose down -v


## Checking containers and logs

To check the status of the containers: docker compose ps -a

To view application or database logs:

docker compose logs app and
docker compose logs db


## Restarting services

To restart a specific service: docker compose restart app


The same command can be used with db to restart the database.
